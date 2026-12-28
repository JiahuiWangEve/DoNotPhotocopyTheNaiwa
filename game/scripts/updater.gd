extends RefCounted
## Nothing connects at startup. The settings button is the only network entry
## point. A temporary copy of this build can replace the two locked Windows
## binaries after the original game and its tray helper have exited.

const REPO := "JiahuiWangEve/DoNotPhotocopyTheNaiwa"
const API := "https://api.github.com/repos/"+REPO+"/releases/latest"
const ASSETS := "https://api.github.com/repos/"+REPO+"/releases/assets/"
const PACKAGE := "Milkyfrog-Windows-x64.zip"
const FILES := ["Milkyfrog.exe","MilkyDesk.exe","README.txt","玩法说明.txt","Godot-LICENSES.txt"]
const STAGE := ".milkyfrog-update"
const WORKER := "MilkyfrogUpdate.exe"
const ARG := "--install-milkyfrog"
const MAX_ZIP := 256*1024*1024
const MAX_CONTENT := 448*1024*1024
var _state := ""
var _request:HTTPRequest
var _size := 0
var _download_path:=""

func label_text(en:bool) -> String:
	match _state:
		"check":return "Checking…" if en else "检查中…"
		"get":
			var received:=_request.get_downloaded_bytes() if is_instance_valid(_request) else 0
			if not _download_path.is_empty() and FileAccess.file_exists(_download_path):
				var partial:=FileAccess.open(_download_path,FileAccess.READ)
				if partial:received=partial.get_length()
			var pct:=clampi(int(received*100./_size),0,100) if _size>0 else 0
			return ("Getting %d%%" if en else "下载 %d%%")%pct
		"install":return "Verifying…" if en else "校验中…"
	return "Update game" if en else "一键更新"

func message(result:String,en:bool) -> String:
	match result:
		"latest":return "You have the latest version." if en else "当前已是最新版本。"
		"unsupported":return "Update from the Windows release." if en else "请在解压后的 Windows 正式版中更新。"
		"network":return "Couldn't reach GitHub. Try again later." if en else "未能连接 GitHub，请稍后重试。"
		"save":return "Could not save. Update cancelled." if en else "存档写入失败，已取消更新。"
		"invalid":return "Package verification failed. Nothing changed." if en else "新版未通过校验，已保留当前版本。"
		"disk":return "Check free space and write access to the game folder." if en else "请检查游戏目录的写入权限和磁盘空间。"
		"busy":return "An update is in progress." if en else "正在更新中。"
		"restart":return "Restarting…" if en else "正在重启…"
	return ""

static func _version(tag:String) -> int:
	var parts:=tag.trim_prefix("v").split(".")
	if parts.size()!=3:return -1
	var n:=0
	for part in parts:
		if part.length()>5 or not part.is_valid_int() or int(part)<0 or str(int(part))!=part:return -1
		n=n*100000+int(part)
	return n

static func _asset(info:Variant,current:String) -> Dictionary:
	if not info is Dictionary or info.get("draft")!=false or info.get("prerelease")!=false:return {}
	if not info.get("tag_name") is String or not info.get("assets") is Array:return {}
	var tag:String=info.tag_name
	if _version(tag)<0 or _version(current)<0:return {}
	if _version(tag)<=_version(current):return {"latest":true}
	var url:="https://github.com/"+REPO+"/releases/download/"+tag+"/"+PACKAGE
	var good:={}
	for a in info.assets:
		if not a is Dictionary or a.get("name")!=PACKAGE:continue
		if not good.is_empty() or a.get("state")!="uploaded" or a.get("browser_download_url")!=url:return {}
		var bytes:Variant=a.get("size")
		if typeof(bytes) not in [TYPE_INT,TYPE_FLOAT] or bytes<1 or bytes>MAX_ZIP or int(bytes)!=bytes:return {}
		if not a.get("digest") is String or not a.digest.begins_with("sha256:"):return {}
		var sha:String=a.digest.substr(7).to_lower()
		if sha.length()!=64 or not ("0x"+sha).is_valid_hex_number(true):return {}
		# The official binary endpoint redirects directly to the asset CDN.
		if typeof(a.get("id")) not in [TYPE_INT,TYPE_FLOAT] or a.id<1 or a.id!=int(a.id):return {}
		var binary:=ASSETS+str(int(a.id))
		if a.get("url")!=binary:return {}
		good={"tag":tag,"sha":sha,"url":binary,"bytes":int(bytes)}
	return good

func _fetch(owner_node:Node,url:String,out:String="") -> Array:
	_request=HTTPRequest.new()
	_request.max_redirects=0
	_request.timeout=45. if out.is_empty() else 3600.
	_request.use_threads=true
	_request.download_chunk_size=32*1024
	_request.accept_gzip=false
	_request.body_size_limit=1024*1024 if out.is_empty() else _size
	if not out.is_empty():_request.download_file=out
	owner_node.add_child(_request)
	var headers:=PackedStringArray(["User-Agent: Milkyfrog","Accept: application/vnd.github+json" if out.is_empty() else "Accept: application/octet-stream"])
	var reply: Array=[]
	if _request.request(url,headers)==OK:
		reply=await _request.request_completed
	_request.queue_free()
	_request=null
	return reply

static func _redirect(headers:PackedStringArray) -> String:
	for line in headers:
		if not line.to_lower().begins_with("location:"):continue
		var url:=line.substr(9).strip_edges()
		if url.begins_with("https://release-assets.githubusercontent.com/") or url.begins_with("https://objects.githubusercontent.com/"):
			return url
	return ""

func click(owner_node:Node,tray_pid:int) -> String:
	if _state!="":return "busy"
	var exe:=OS.get_executable_path()
	if OS.get_name()!="Windows" or OS.has_feature("editor") or DisplayServer.get_name()=="headless" or exe.get_file()!=FILES[0]:return "unsupported"
	var args:=OS.get_cmdline_user_args()
	if "--verify" in args or "--test-profile" in args:return "unsupported"
	_state="check"
	owner_node.queue_redraw()
	var result:String=await _run(owner_node,exe,tray_pid)
	if result!="restart":_state=""
	owner_node.queue_redraw()
	return result

func _run(owner_node:Node,exe:String,tray_pid:int) -> String:
	var response:Array=await _fetch(owner_node,API)
	if response.is_empty() or response[0]!=HTTPRequest.RESULT_SUCCESS or response[1]!=200:return "network"
	var asset:=_asset(JSON.parse_string(response[3].get_string_from_utf8()),ProjectSettings.get_setting("application/config/version",""))
	if asset.is_empty():return "invalid"
	if asset.has("latest"):return "latest"
	var root:=exe.get_base_dir()
	var dir:=DirAccess.open(root)
	if not dir or dir.is_link(STAGE) or dir.make_dir(STAGE)!=OK:return "disk"
	var stage:=root.path_join(STAGE)
	if not _mark(stage,"owner","Milkyfrog 1"):
		DirAccess.remove_absolute(stage)
		return "disk"
	_size=asset.bytes
	_state="get"
	var result:String=await _download(owner_node,exe,tray_pid,stage,asset)
	if result!="restart":_clean(stage)
	return result

func _get_archive(owner_node:Node,asset:Dictionary,path:String) -> String:
	# Only the fixed public API asset endpoint is passed to the system client.
	# No curlrc, shell, PATH lookup or user-supplied URL. GitHub returns one
	# HTTPS redirect with a signed query. Let curl handle that query verbatim.
	var curl:=OS.get_environment("SystemRoot").replace("\\","/").path_join("System32/curl.exe")
	if OS.get_name()=="Windows" and curl.is_absolute_path() and FileAccess.file_exists(curl):
		var args:=PackedStringArray(["--disable","--silent","--fail","--globoff","--proto","=https","--proto-redir","=https","--location","--max-redirs","1","--header","Accept: application/octet-stream","--connect-timeout","45","--max-time","3600","--speed-limit","128","--speed-time","120","--max-filesize",str(asset.bytes),"--output",path,"--url",asset.url])
		# Each retry asks GitHub for a fresh CDN URL and resumes at the last
		# byte on disk. Only the verified full archive may start the installer.
		args.append_array(PackedStringArray(["--continue-at","-"]))
		for attempt in 5:
			if attempt>0:await owner_node.get_tree().create_timer(minf(5.,attempt*1.5)).timeout
			var pid:=OS.create_process(curl,args,false)
			if pid<=0:break
			_download_path=path
			while OS.is_process_running(pid):await owner_node.get_tree().create_timer(.25).timeout
			_download_path=""
			if _verified(path,asset.bytes,asset.sha):return "ok"
			if FileAccess.file_exists(path):
				var partial:=FileAccess.open(path,FileAccess.READ)
				if partial and partial.get_length()>=asset.bytes:return "invalid"
				if partial and partial.get_length()>0:continue
			break
	var reply:Array=await _fetch(owner_node,asset.url,path)
	if not reply.is_empty() and reply[1] in [301,302,303,307,308]:
		var cdn:=_redirect(reply[2])
		if cdn.is_empty():return "invalid"
		reply=await _fetch(owner_node,cdn,path)
	if reply.is_empty() or reply[0]!=HTTPRequest.RESULT_SUCCESS or reply[1]!=200:
		if not reply.is_empty() and reply[0] in [HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN,HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR]:return "disk"
		return "network"
	return "ok"

func _download(owner_node:Node,exe:String,tray_pid:int,stage:String,asset:Dictionary) -> String:
	var path:=stage.path_join(PACKAGE)
	var transfer:=await _get_archive(owner_node,asset,path)
	if transfer!="ok":return transfer
	_state="install"
	owner_node.queue_redraw()
	await owner_node.get_tree().process_frame
	if not _verified(path,asset.bytes,asset.sha):return "invalid"
	var worker:=stage.path_join(WORKER)
	if DirAccess.copy_absolute(exe,worker)!=OK or FileAccess.get_sha256(exe)!=FileAccess.get_sha256(worker):return "disk"
	var args:=PackedStringArray(["--headless","--log-file",stage.path_join("worker.log"),"--",ARG,str(OS.get_process_id()),str(tray_pid),asset.tag,str(asset.bytes),asset.sha])
	var pid:=OS.create_process(worker,args)
	if pid<=0:return "disk"
	# The original game remains playable while the helper validates and
	# extracts the package. It quits only after the helper signals readiness.
	var limit:=Time.get_ticks_msec()+90000
	while OS.is_process_running(pid) and Time.get_ticks_msec()<limit:
		if FileAccess.file_exists(stage.path_join("ready")):
			var saved:bool=not owner_node.shutting_down and owner_node.model.save()
			if saved and _mark(stage,"commit","%d-%d"%[OS.get_process_id(),tray_pid]):return "restart"
			_mark(stage,"abort","yes")
			for i in 20:
				if not OS.is_process_running(pid):break
				await owner_node.get_tree().create_timer(.1).timeout
			return "disk" if saved else "save"
		await owner_node.get_tree().create_timer(.15).timeout
	return "invalid" if FileAccess.file_exists(stage.path_join("bad")) else "disk"

static func _verified(path:String,size:int,sha:String) -> bool:
	if size<1 or size>MAX_ZIP or sha.length()!=64:return false
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()!=size:return false
	f.close()
	return FileAccess.get_sha256(path)==sha

static func _mark(stage:String,key:String,value:String) -> bool:
	var f:=FileAccess.open(stage.path_join(key),FileAccess.WRITE)
	if not f:return false
	f.store_string(value)
	f.close()
	return FileAccess.get_file_as_string(stage.path_join(key))==value

## Bound the uncompressed sizes before ZIPReader allocates its output arrays.
## Our Windows packages are single-disk, non-Zip64 archives without comments.
static func _directory(path:String) -> bool:
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()<22:return false
	f.seek_end(-22)
	if f.get_32()!=0x06054b50 or f.get_32()!=0 or f.get_16()!=FILES.size() or f.get_16()!=FILES.size():return false
	var length:=f.get_32()
	var offset:=f.get_32()
	if f.get_16()!=0 or offset+length+22!=f.get_length():return false
	f.seek(offset)
	var total:=0
	for i in FILES.size():
		var start:=f.get_position()
		if start+46>offset+length or f.get_32()!=0x02014b50:return false
		f.seek(start+24)
		total+=f.get_32()
		if total>MAX_CONTENT:return false
		var skip:=f.get_16()+f.get_16()+f.get_16()
		f.seek(start+46+skip)
	return f.get_position()==offset+length

static func _unpack(stage:String) -> String:
	var path:=stage.path_join(PACKAGE)
	var zip:=ZIPReader.new()
	if not _directory(path) or zip.open(path)!=OK:return "invalid"
	var names:=zip.get_files()
	if names.size()!=FILES.size():return "invalid"
	for file in FILES:
		if file not in names:return "invalid"
	# Never use a path supplied by the archive, even for the temporary files.
	for file in FILES:
		var content:=zip.read_file(file)
		if content.is_empty() or (file.ends_with(".exe") and (content.size()<2 or content[0]!=77 or content[1]!=90)):return "invalid"
		var tmp:=stage.path_join("new-"+file)
		var f:=FileAccess.open(tmp,FileAccess.WRITE)
		if not f:return "disk"
		f.store_buffer(content)
		f.close()
		var written:=FileAccess.open(tmp,FileAccess.READ)
		if not written or written.get_length()!=content.size():return "disk"
	zip.close()
	return "ok"

static func _swap(root:String,stage:String,moved:Array,installed:Array) -> bool:
	var folder:=DirAccess.open(root)
	for file in FILES:
		var target:=root.path_join(file)
		if folder.is_link(file) or folder.dir_exists(file):return false
		if FileAccess.file_exists(target):
			if DirAccess.rename_absolute(target,stage.path_join("old-"+file))!=OK:return false
			moved.append(file)
	for file in FILES:
		if DirAccess.rename_absolute(stage.path_join("new-"+file),root.path_join(file))!=OK:return false
		installed.append(file)
	return true

static func _restore(root:String,stage:String,moved:Array,installed:Array) -> bool:
	var restored:=true
	for file in installed:
		if DirAccess.rename_absolute(root.path_join(file),stage.path_join("new-"+file))!=OK:restored=false
	for file in moved:
		if FileAccess.file_exists(root.path_join(file)) or DirAccess.rename_absolute(stage.path_join("old-"+file),root.path_join(file))!=OK:restored=false
	return restored

static func _clean(stage:String) -> void:
	var parent:=DirAccess.open(stage.get_base_dir())
	if not parent or stage.get_file()!=STAGE or parent.is_link(STAGE):return
	if FileAccess.get_file_as_string(stage.path_join("owner"))!="Milkyfrog 1":return
	var files:=[WORKER,PACKAGE,"worker.log","ready","commit","abort","bad","boot","done"]
	for file in FILES:
		files.append("new-"+file)
		files.append("old-"+file)
	for file in files:
		var path:=stage.path_join(file)
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK:return
	DirAccess.remove_absolute(stage.path_join("owner"))
	DirAccess.remove_absolute(stage)

func cleanup() -> void:
	if OS.has_feature("editor") or OS.get_name()!="Windows":return
	var stage:=OS.get_executable_path().get_base_dir().path_join(STAGE)
	if not FileAccess.file_exists(stage.path_join("owner")) or DirAccess.open(stage.get_base_dir()).is_link(STAGE):return
	if FileAccess.get_file_as_string(stage.path_join("owner"))!="Milkyfrog 1":return
	if "--milkyfrog-updated" in OS.get_cmdline_user_args() and FileAccess.file_exists(stage.path_join("commit")):
		_mark(stage,"boot",str(OS.get_process_id()))
	# Abandon a download interrupted by the user exiting before the handoff.
	# Never discard a backup if a worker was interrupted mid-transaction.
	for i in 60:
		if FileAccess.file_exists(stage.path_join("done")) or not FileAccess.file_exists(stage.path_join("commit")):
			_clean(stage)
			if not FileAccess.file_exists(stage.path_join("owner")):return
		await Engine.get_main_loop().create_timer(.25).timeout

func install_requested() -> bool:
	return ARG in OS.get_cmdline_user_args()

# Godot on Windows can only poll a PID which it launched itself. The helper
# didn't launch the game or tray. Wait for Windows to unmap both executables.
# READ_WRITE opens an existing file without truncating it or writing any data.
static func _released(root:String) -> bool:
	var folder:=DirAccess.open(root)
	for name in [FILES[0],FILES[1]]:
		if folder.is_link(name):return false
		var path:=root.path_join(name)
		if name==FILES[1] and not FileAccess.file_exists(path):continue
		var handle:=FileAccess.open(path,FileAccess.READ_WRITE)
		if not handle:return false
		handle.close()
	return true

func install() -> int:
	var args:=OS.get_cmdline_user_args()
	var exe:=OS.get_executable_path()
	var stage:=exe.get_base_dir()
	var root:=stage.get_base_dir()
	if OS.has_feature("editor") or OS.get_name()!="Windows" or DisplayServer.get_name()!="headless" or args.size()!=6 or args[0]!=ARG:return 1
	if exe.get_file()!=WORKER or stage.get_file()!=STAGE or DirAccess.open(root).is_link(STAGE):return 1
	if FileAccess.get_file_as_string(stage.path_join("owner"))!="Milkyfrog 1":return 1
	var game:=root.path_join(FILES[0])
	var parent:=int(args[1])
	var tray:=int(args[2])
	if parent<=0 or FileAccess.get_sha256(game)!=FileAccess.get_sha256(exe):return 1
	if _version(args[3])<=_version(ProjectSettings.get_setting("application/config/version","")):return 1
	if not _verified(stage.path_join(PACKAGE),int(args[4]),args[5]):return 1
	var unpacked:=_unpack(stage)
	if unpacked=="invalid":_mark(stage,"bad","yes")
	if unpacked!="ok" or not _mark(stage,"ready","yes"):return 1
	var commit:=stage.path_join("commit")
	var limit:=Time.get_ticks_msec()+30000
	while not FileAccess.file_exists(commit) or FileAccess.get_file_as_string(commit)!="%d-%d"%[parent,tray]:
		if Time.get_ticks_msec()>=limit or FileAccess.file_exists(stage.path_join("abort")):return 1
		OS.delay_msec(100)
	OS.delay_msec(500)
	limit=Time.get_ticks_msec()+30000
	while not _released(root) and Time.get_ticks_msec()<limit:OS.delay_msec(125)
	var moved: Array=[]
	var installed: Array=[]
	if _released(root) and _swap(root,stage,moved,installed):
		var pid:=OS.create_process(game,["--","--milkyfrog-updated"])
		if pid>0:
			var boot:=stage.path_join("boot")
			limit=Time.get_ticks_msec()+30000
			while OS.is_process_running(pid) and Time.get_ticks_msec()<limit:
				if FileAccess.file_exists(boot) and FileAccess.get_file_as_string(boot)==str(pid):
					_mark(stage,"done","yes")
					return 0
				OS.delay_msec(100)
			# A future version may not implement our handshake. Never try to
			# replace a running application or discard its rollback files.
			if OS.is_process_running(pid):
				return 1
	# If restoration itself is blocked, never delete the saved binaries.
	if _restore(root,stage,moved,installed):
		_mark(stage,"done","yes")
		OS.create_process(game,["--","--milkyfrog-update-failed"])
	return 1
