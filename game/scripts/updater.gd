extends RefCounted
## Startup and manual checks only read the latest release metadata. Confirmation
## downloads the exact package whose notes the player saw.

const REPO := "JiahuiWangEve/DoNotPhotocopyTheNaiwa"
const API := "https://api.github.com/repos/"+REPO+"/releases/latest"
const GITEE_REPO := "JiaHuiWangEve/DoNotPhotocopyTheNaiwa"
const GITEE_HOME := "https://gitee.com/"+GITEE_REPO
const GITEE_API := "https://gitee.com/api/v5/repos/"+GITEE_REPO+"/releases/latest"
const ASSETS := "https://api.github.com/repos/"+REPO+"/releases/assets/"
const PACKAGE := "Milkyfrog-Windows-x64.zip"
const FILES := ["Milkyfrog.exe","MilkyDesk.exe","README.txt","玩法说明.txt","Godot-LICENSES.txt"]
const STAGE := ".milkyfrog-update"
const WORKER := "MilkyfrogUpdate.exe"
const ARG := "--install-milkyfrog"
const MAX_ZIP := 256*1024*1024
const MAX_CONTENT := 448*1024*1024
const Transfer=preload("res://scripts/transfer.gd")
var _transfer:=Transfer.new()
var _state := ""
var _request:HTTPRequest
var _size := 0
var offer:Dictionary={}
var _checked:Dictionary={}

func label_text(en:bool) -> String:
	match _state:
		"check":return "Checking…" if en else "检查中…"
		"get":
			var received:=_request.get_downloaded_bytes() if is_instance_valid(_request) else _transfer.received
			var pct:=clampi(int(received*100./_size),0,100) if _size>0 else 0
			return ("%s %d%%"%[_transfer.source,pct]) if not _transfer.source.is_empty() else (("Getting %d%%" if en else "下载 %d%%")%pct)
		"install":return "Verifying…" if en else "校验中…"
	return "Update game" if en else "一键更新"

func message(result:String,en:bool) -> String:
	match result:
		"latest":return "You have the latest version." if en else "当前已是最新版本。"
		"unsupported":return "Update from the Windows release." if en else "请在解压后的 Windows 正式版中更新。"
		"network":return "Both version services failed." if en else "没能从 GitHub 或 Gitee 获取版本。"
		"timeout":return "Version check timed out." if en else "版本检查超时，请稍后重试。"
		"limit":return "Version check was rate limited." if en else "版本接口限制了请求，请稍后再试。"
		"download":return "Download interrupted. Retry or import a ZIP." if en else "下载中断，可以重试或导入本地更新包。"
		"signature":return "Invalid or missing package signature." if en else "更新包签名无效，请使用官方签名的 ZIP。"
		"old":return "Select a newer version." if en else "请选择比当前版本更新的安装包。"
		"slow":return "Download too slow. Retry in Settings." if en else "下载速度过慢，可以在设置中重试。"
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

static func _notes(body:Variant) -> String:
	if not body is String:return ""
	# Draw only plain text. Keep link captions without fetching external content.
	var text:String=body.left(8192).replace("\r\n","\n").replace("\r","\n").replace("\t"," ")
	var links:=RegEx.create_from_string(r"!?\[([^\]\n]*)\]\([^\)\n]*\)")
	text=links.sub(text,"$1",true).replace("**","").replace("`","")
	var lines:=PackedStringArray()
	for raw in text.split("\n"):
		var line:=raw.strip_edges()
		if line in ["","---","***","___"] or line.begins_with("Milkyfrog-ZIP "):continue
		if line.begins_with("#"):line=line.lstrip("#").strip_edges()
		if line.left(2) in ["- ","* ","+ "]:line="• "+line.substr(2).strip_edges()
		if not line.is_empty():lines.append(line)
	return "\n".join(lines)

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
		good={"tag":tag,"sha":sha,"url":binary,"public_url":url,"bytes":int(bytes),"notes":_notes(info.get("body"))}
	return good

# Gitee's public API provides a name and URL, but no size or checksum.
# The build command prints the Milkyfrog-ZIP line for the release body.
static func _gitee_asset(info:Variant,current:String)->Dictionary:
	if not info is Dictionary or info.get("prerelease")!=false or info.get("draft",false)!=false:return {}
	if not info.get("tag_name") is String or not info.get("assets") is Array or not info.get("body") is String:return {}
	var tag:String=info.tag_name
	if not tag.begins_with("v") or _version(tag)<0 or _version(current)<0:return {}
	if _version(tag)<=_version(current):return {"latest":true}
	var url:=GITEE_HOME+"/releases/download/"+tag+"/"+PACKAGE
	var hits:=0
	for item in info.assets:
		if not item is Dictionary or item.get("name")!=PACKAGE:continue
		if not item.get("browser_download_url") is String or item.browser_download_url.to_lower()!=url.to_lower():return {}
		hits+=1
	if hits!=1:return {}
	var found:={}
	for raw in info.body.split("\n"):
		var line:String=raw.strip_edges()
		if not line.begins_with("Milkyfrog-ZIP "):continue
		var fields:=line.split(" ")
		if not found.is_empty() or fields.size()!=3 or not fields[1].is_valid_int():return {}
		var size:=int(fields[1])
		if size<=0 or size>MAX_ZIP or fields[2].length()!=64 or not ("0x"+fields[2]).is_valid_hex_number(true):return {}
		found={"tag":tag,"sha":fields[2].to_lower(),"bytes":size,"gitee":url,"notes":_notes(info.body)}
	return found

static func _choose(gh:Dictionary,gt:Dictionary)->Dictionary:
	if not gh.has("tag"):return gt if gt.has("tag") or gh.is_empty() else gh
	if not gt.has("tag"):return gh
	if _version(gt.tag)>_version(gh.tag):return gt
	if gh.tag==gt.tag and gh.sha==gt.sha and gh.bytes==gt.bytes:
		gh=gh.duplicate()
		gh.gitee=gt.gitee
	return gh

func _query(owner_node:Node,url:String,current:String,results:Dictionary):
	var response:Array=await _fetch(owner_node,url)
	var value:={}
	var error:="network"
	if not response.is_empty() and response[0]==HTTPRequest.RESULT_SUCCESS:
		if response[1]==200:
			var raw:=JSON.new()
			if raw.parse(response[3].get_string_from_utf8())==OK:
				value=_asset(raw.data,current) if url==API else _gitee_asset(raw.data,current)
			error="invalid"
		elif response[1] in [403,429]:error="limit"
	elif not response.is_empty() and response[0]==HTTPRequest.RESULT_TIMEOUT:error="timeout"
	results[url]={"value":value,"error":error}

func _lookup(owner_node:Node,current:String)->Dictionary:
	var results:={}
	_query(owner_node,API,current,results)
	_query(owner_node,GITEE_API,current,results)
	while results.size()<2:
		await owner_node.get_tree().process_frame
	var gh:Dictionary=results[API]
	var gt:Dictionary=results[GITEE_API]
	var chosen:=_choose(gh.value,gt.value)
	if chosen.is_empty():
		for error in ["invalid","limit","timeout"]:
			if error in [gh.error,gt.error]:return {"error":error}
		return {"error":"network"}
	return chosen

func _fetch(owner_node:Node,url:String,out:String="") -> Array:
	var request:=HTTPRequest.new()
	if not out.is_empty():_request=request
	request.max_redirects=0
	request.timeout=8. if out.is_empty() else 300.
	request.use_threads=true
	request.download_chunk_size=32*1024
	request.accept_gzip=out.is_empty()
	request.body_size_limit=1024*1024 if out.is_empty() else _size
	if not out.is_empty():request.download_file=out
	owner_node.add_child(request)
	var headers:=PackedStringArray(["User-Agent: Milkyfrog","Accept: application/vnd.github+json" if out.is_empty() else "Accept: application/octet-stream"])
	var reply: Array=[]
	if url==GITEE_API:headers[1]="Accept: application/json"
	if request.request(url,headers)==OK:
		reply=await request.request_completed
	request.queue_free()
	if not out.is_empty():_request=null
	return reply

static func _redirect(headers:PackedStringArray) -> String:
	for line in headers:
		if not line.to_lower().begins_with("location:"):continue
		var url:=line.substr(9).strip_edges()
		if url.begins_with("https://release-assets.githubusercontent.com/") or url.begins_with("https://objects.githubusercontent.com/"):
			return url
	return ""

func _supported() -> bool:
	var exe:=OS.get_executable_path()
	if OS.get_name()!="Windows" or OS.has_feature("editor") or DisplayServer.get_name()=="headless" or exe.get_file()!=FILES[0]:return false
	var args:=OS.get_cmdline_user_args()
	return "--verify" not in args and "--test-profile" not in args

func check_release(owner_node:Node) -> String:
	if _state!="":return "busy"
	offer={}
	_checked={}
	if not _supported():return "unsupported"
	_state="check"
	owner_node.queue_redraw()
	var asset:=await _lookup(owner_node,ProjectSettings.get_setting("application/config/version",""))
	_state=""
	owner_node.queue_redraw()
	if asset.has("error"):return asset.error
	if asset.has("latest"):return "latest"
	_checked=asset
	offer=asset.duplicate()
	return "available"

func accept_release(owner_node:Node,tray_pid:int) -> String:
	if _state!="":return "busy"
	if not _supported():return "unsupported"
	if _checked.is_empty() or offer!=_checked:return "invalid"
	var asset:=_checked
	_checked={}
	offer={}
	_state="get"
	_size=asset.bytes
	owner_node.queue_redraw()
	var result:=await _run(owner_node,OS.get_executable_path(),tray_pid,asset)
	if result!="restart":_state=""
	owner_node.queue_redraw()
	return result

func _run(owner_node:Node,exe:String,tray_pid:int,asset:Dictionary) -> String:
	var root:=exe.get_base_dir()
	var dir:=DirAccess.open(root)
	if not dir or dir.is_link(STAGE) or dir.make_dir(STAGE)!=OK:return "disk"
	var stage:=root.path_join(STAGE)
	if not _mark(stage,"owner","Milkyfrog 1"):
		DirAccess.remove_absolute(stage)
		return "disk"
	var result:String=await _download(owner_node,exe,tray_pid,stage,asset)
	if result!="restart":_clean(stage)
	return result

func _get_archive(owner_node:Node,asset:Dictionary,path:String) -> String:
	if asset.has("local"):
		return "ok" if DirAccess.copy_absolute(asset.local,path)==OK else "disk"
	var result:=await _transfer.run(owner_node,asset,path)
	if result!="unsupported":return result
	# Older Windows versions without system curl can still fetch from GitHub.
	var reply:Array=await _fetch(owner_node,asset.get("url",asset.get("gitee","")),path)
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
	if transfer!="ok":return "download" if transfer=="network" else transfer
	_state="install"
	owner_node.queue_redraw()
	await owner_node.get_tree().process_frame
	if not _verified(path,asset.bytes,asset.sha):return "invalid"
	if _signed_tag(path)!=asset.tag:return "signature"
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
# The signature travels inside README.txt so the five-file package still
# works with legacy players. Verify the actual bytes of all five entries.
static func _signed_tag(path:String)->String:
	if not _directory(path):return ""
	var zip:=ZIPReader.new()
	if zip.open(path)!=OK:return ""
	var names:=zip.get_files()
	if names.size()!=FILES.size():return ""
	for key in FILES:
		if key not in names:return ""
	var readme:=zip.read_file("README.txt")
	var last:=readme.rfind(10)
	if last<1 or readme.size()-last>1024:return ""
	var footer:=readme.slice(last+1).get_string_from_ascii().split(" ")
	if footer.size()!=3 or footer[0]!="Milkyfrog-Signature" or not footer[1].begins_with("v") or _version(footer[1])<0:return ""
	var message:="Milkyfrog "+footer[1]
	for key in FILES:
		var bytes:=readme.slice(0,last) if key=="README.txt" else zip.read_file(key)
		if bytes.is_empty():return ""
		var h:=HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(bytes)
		message+="\n"+h.finish().hex_encode()
	zip.close()
	var public_key:=CryptoKey.new()
	if public_key.load_from_string(preload("res://scripts/package_key.gd").PUBLIC,true)!=OK:return ""
	var signature:=Marshalls.base64_to_raw(footer[2])
	if signature.size()!=384:return ""
	return footer[1] if Crypto.new().verify(HashingContext.HASH_SHA256,message.sha256_buffer(),signature,public_key) else ""

func import_zip(owner_node:Node,path:String)->String:
	if _state!="":return "busy"
	if not _supported():return "unsupported"
	offer={}
	_checked={}
	_state="install"
	owner_node.queue_redraw()
	await owner_node.get_tree().process_frame
	var size:=Transfer._length(path)
	var tag:="" if size<=0 or size>MAX_ZIP or path.get_extension().to_lower()!="zip" else _signed_tag(path)
	_state=""
	if tag.is_empty():return "signature"
	if _version(tag)<=_version(ProjectSettings.get_setting("application/config/version","")):return "old"
	_checked={"tag":tag,"local":path,"sha":FileAccess.get_sha256(path),"bytes":size}
	offer=_checked.duplicate()
	return "available"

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
	for i in Transfer.COUNT:
		files.append(PACKAGE+".part"+str(i))
		files.append(PACKAGE+".tmp"+str(i))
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
	if _signed_tag(stage.path_join(PACKAGE))!=args[3]:return 1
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
