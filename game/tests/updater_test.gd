extends SceneTree
## Offline. With -- --verify --probe-updater, also unpack and launch a copy
## of the local export under --verify. Never use the real installation.

const Updater=preload("res://scripts/updater.gd")
var failures:=0
var checks:=0

class OfflineRelease extends Updater:
	var response:Array=[]
	var checks_made:=0
	var downloads:Array=[]

	func _supported() -> bool:
		return true

	func _fetch(_node:Node,url:String,out:String="") -> Array:
		if url!=API or not out.is_empty():return []
		checks_made+=1
		return response

	func _run(_node:Node,_exe:String,_tray_pid:int,asset:Dictionary) -> String:
		downloads.append(asset)
		return "network"

func _init():
	_run.call_deferred()

func check(ok:bool,why:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",why)

func _metadata():
	var base:="https://github.com/"+Updater.REPO+"/releases/download/"
	var tag:="v1.10.0"
	var url:=base+tag+"/"+Updater.PACKAGE
	var sha:="fab01234".repeat(8)
	var asset:={"name":Updater.PACKAGE,"browser_download_url":url,"id":125,"url":Updater.ASSETS+"125","size":12345,"digest":"sha256:"+sha,"state":"uploaded"}
	var info:={"tag_name":tag,"draft":false,"prerelease":false,"assets":[asset]}
	check(Updater._asset(JSON.parse_string(JSON.stringify(info)),"1.9.9").get("sha")==sha,"numeric version and GitHub payload")
	check(Updater._asset(info,"1.9.9").get("public_url")==url,"mirror receives the exact public download URL")
	for body in [null,10,"","   \n"]:
		info.body=body
		check(Updater._asset(info,"1.9.9").get("notes")=="","allow empty release notes")
	info.body="## 更新内容\r\n\r\n- **游乐场**\r\n* 试试 `Esc` 返回\n---\n[详情](https://example.invalid/)"
	check(Updater._asset(info,"1.9.9").notes=="更新内容\n• 游乐场\n• 试试 Esc 返回\n详情","release notes as plain text")
	check(Updater._notes("x".repeat(10000)).length()<=8192,"bound release note size")
	for version in ["1.10.0","v1.11.2","2.0.0"]:
		check(Updater._asset(info,version).get("latest",false),"skip duplicate or older "+version)
	for key in ["draft","prerelease"]:
		info[key]=true
		check(Updater._asset(info,"1.9.0").is_empty(),key)
		info[key]=false
	for bad in ["1.10.0-rc.1","1.10","v1.2.3/../","v1.9.1+1","2.01.3","v-1.9.1","1.9.x"]:
		check(Updater._version(bad)<0,"invalid version "+bad)
	for pair in [["digest",null],["digest","sha256:"+"z".repeat(64)],["digest","md5:"+sha],["url","https://example.invalid/"],["id",124],
			["name","extra.zip"],["size",Updater.MAX_ZIP+1],["size",0],["state","new"],
			["browser_download_url",url.replace("https:","http:")],["browser_download_url",url.replace(Updater.REPO,"owner/other")]]:
		var value=asset[pair[0]]
		asset[pair[0]]=pair[1]
		check(Updater._asset(info,"1.9.9").is_empty(),"reject "+str(pair))
		asset[pair[0]]=value
	info.assets.append(asset)
	check(Updater._asset(info,"1.9.9").is_empty(),"duplicated asset")
	for bad in ["http://release-assets.githubusercontent.com/path","https://release-assets.githubusercontent.com.evil.invalid/a","https://elsewhere.invalid/path"]:
		check(Updater._redirect(PackedStringArray(["Location: "+bad])).is_empty(),"wrong redirect "+bad)
	var cdn:="https://release-assets.githubusercontent.com/token"
	check(Updater._redirect(PackedStringArray(["LoCaTiOn: "+cdn]))==cdn,"trusted redirect")

func _confirmation():
	var view:=Node2D.new()
	root.add_child(view)
	var updater:=OfflineRelease.new()
	var tag:="v99999.0.0"
	var url:="https://github.com/"+Updater.REPO+"/releases/download/"+tag+"/"+Updater.PACKAGE
	var asset:={"name":Updater.PACKAGE,"browser_download_url":url,"id":17,"url":Updater.ASSETS+"17","size":456,"digest":"sha256:"+"f".repeat(64),"state":"uploaded"}
	var info:={"tag_name":tag,"draft":false,"prerelease":false,"assets":[asset],"body":"## 这次更新"}
	var response:=[HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify(info).to_utf8_buffer()]
	updater.response=response
	check(await updater.accept_release(view,0)=="invalid","refuse confirmation without a check")
	updater._state="check"
	check(await updater.check_release(view)=="busy" and await updater.accept_release(view,0)=="busy","no overlapping check or acceptance")
	updater._state=""
	check(await updater.check_release(view)=="available" and updater._state=="","available check ends before consent")
	check(updater.offer.get("tag")==tag and updater.offer.get("bytes")==456 and updater.offer.get("notes")=="这次更新","show checked version, size and notes")
	check(updater.downloads.is_empty() and updater.checks_made==1,"check performs no download")
	updater.response=[]
	check(await updater.check_release(view)=="network" and updater.offer.is_empty(),"clear stale offer after a failed recheck")
	check(await updater.accept_release(view,0)=="invalid","no stale confirmation")
	updater.response=response
	check(await updater.check_release(view)=="available","recheck after a failure")
	updater.offer.url="https://example.invalid/"
	check(await updater.accept_release(view,0)=="invalid" and updater.downloads.is_empty(),"reject changed metadata")
	check(await updater.check_release(view)=="available","refresh for explicit confirmation")
	check(await updater.accept_release(view,0)=="network" and updater._state=="","return download status")
	check(updater.checks_made==4 and updater.downloads.size()==1 and updater.downloads[0].url==asset.url,"download only the package shown")
	check(await updater.accept_release(view,0)=="invalid","single-use confirmation")
	info.tag_name="v0.0.0"
	updater.response=[HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify(info).to_utf8_buffer()]
	check(await updater.check_release(view)=="latest" and updater.offer.is_empty(),"no offer on current version")
	info.draft=true
	updater.response=[HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify(info).to_utf8_buffer()]
	check(await updater.check_release(view)=="invalid" and updater.offer.is_empty(),"no offer for invalid release")
	if OS.has_feature("editor"):
		var guarded:=Updater.new()
		check(await guarded.check_release(view)=="unsupported" and await guarded.accept_release(view,0)=="unsupported","editor never checks or installs")
	view.queue_free()

func _ranges(folder:String):
	var content:="test archive"
	var sha:=content.sha256_text()
	var transfer:=Updater.Transfer.new()
	var cache:=transfer._prepare(folder,sha)
	var asset:={"tag":"v8.9.10","sha":sha,"bytes":content.length(),"url":"gh","public_url":"download","gitee":"gt"}
	var jobs:=transfer._routes(asset,cache)
	check(jobs.size()==3 and jobs[0].path!=jobs[1].path and jobs[1].path==jobs[2].path,"isolate sources with different range support")
	var path:String=jobs[0].path
	var part:=FileAccess.open(path,FileAccess.WRITE)
	part.store_string("test ")
	part.close()
	check(transfer._prepare(folder,sha)==cache and transfer._length(path)==5,"partial data survives retry")
	check(not transfer._valid(path,asset),"incomplete package")
	var partial:=FileAccess.open(jobs[1].path,FileAccess.WRITE)
	partial.store_string("test 2")
	partial.close()
	check(transfer._routes(asset,cache)[0].name=="GitHub","resume longest partial first")
	part=FileAccess.open(path,FileAccess.READ_WRITE)
	part.seek_end()
	part.store_string("archive")
	part.close()
	check(transfer._valid(path,asset),"complete data")
	check(transfer._prepare(folder,"f".repeat(64))==cache and not FileAccess.file_exists(path),"different release clears partial data")
	DirAccess.remove_absolute(cache.path_join("hash"))
	DirAccess.remove_absolute(cache)
	var tag:String=asset.tag
	var url:=Updater.GITEE_HOME+"/releases/download/"+tag+"/"+Updater.PACKAGE
	var attachment:={"name":Updater.PACKAGE,"browser_download_url":url}
	var data:={"tag_name":tag,"prerelease":false,"body":"## 公告\nMilkyfrog-ZIP 12 "+sha,"assets":[attachment]}
	var gt:=Updater._gitee_asset(data,"1.9.6")
	check(gt.get("gitee")==url and gt.get("sha")==sha and gt.get("notes")=="公告","Gitee integrity and clean notes")
	check(Updater._choose({},gt)==gt and Updater._choose({"latest":true},gt)==gt,"Gitee works when GitHub is down or stale")
	var gh:={"tag":tag,"bytes":12,"sha":sha,"url":"api"}
	check(Updater._choose(gh,gt).has("gitee") and not gh.has("gitee"),"only same hash merges")
	gt.sha="a".repeat(64)
	check(not Updater._choose(gh,gt).has("gitee"),"different zip rejected")
	gt.tag="v8.10.0"
	check(Updater._choose(gh,gt)==gt,"latest semantic version")
	data.assets.append(attachment)
	check(Updater._gitee_asset(data,"1.0.0").is_empty(),"duplicate asset")
	data.assets.pop_back()
	attachment.browser_download_url="https://example.org/game.zip"
	check(Updater._gitee_asset(data,"1.0.0").is_empty(),"untrusted download host")
	attachment.browser_download_url=url
	for line in ["no checksum","Milkyfrog-ZIP 0 "+sha,"Milkyfrog-ZIP 600000000 "+sha,"Milkyfrog-ZIP 33 ab","Milkyfrog-ZIP 12 "+"z".repeat(64)]:
		data.body=line
		check(Updater._gitee_asset(data,"1.0.0").is_empty(),"Gitee rejects bad trailer")

func _archive(folder:String,names:Array,dist:="") -> bool:
	var parser:=ZIPPacker.new()
	if parser.open(folder.path_join(Updater.PACKAGE))!=OK:return false
	for key in names:
		var bytes:PackedByteArray=("MZ test "+key).to_utf8_buffer() if dist.is_empty() else FileAccess.get_file_as_bytes(dist.path_join(key))
		if bytes.is_empty() or parser.start_file(key)!=OK or parser.write_file(bytes)!=OK or parser.close_file()!=OK:return false
	return parser.close()==OK

func _old(base:String):
	for file in Updater.FILES:
		check(FileAccess.get_file_as_string(base.path_join(file))=="old "+file,"restored "+file)

func _fixture(base:String,folder:String):
	var entries:=Updater.FILES.duplicate()
	entries[2]="../README.txt"
	check(_archive(folder,entries) and Updater._unpack(folder)=="invalid","path traversal")
	check(not FileAccess.file_exists(base.path_join("README.txt")),"no parent write")
	check(_archive(folder,Updater.FILES),"create fixture")
	check(Updater._signed_tag(folder.path_join(Updater.PACKAGE))=="","unsigned ZIP rejected")
	var archive:=folder.path_join(Updater.PACKAGE)
	var length:=FileAccess.get_file_as_bytes(archive).size()
	var sha:=FileAccess.get_sha256(archive)
	check(Updater._verified(archive,length,sha),"known digest")
	check(not Updater._verified(archive,length-1,sha),"truncated file")
	check(not Updater._verified(archive,length,"e".repeat(64)),"wrong digest")
	check(Updater._unpack(folder)=="ok","allow five known files including UTF-8")
	var installed:=[]
	var moved:=[]
	for file in Updater.FILES:check(Updater._mark(base,file,"old "+file),"make old "+file)
	# Simulate failure after a partial install and recovery. No real locks,
	# process termination or elevation needed.
	var missing:=folder.path_join("new-"+Updater.FILES.back())
	check(DirAccess.rename_absolute(missing,missing+".off")==OK,"interrupt fixture")
	check(not Updater._swap(base,folder,moved,installed) and installed.size()==4,"incomplete swap rejected")
	check(Updater._restore(base,folder,moved,installed),"rolled back")
	_old(base)
	check(DirAccess.rename_absolute(missing+".off",missing)==OK,"complete fixture")
	installed.clear()
	moved.clear()
	check(Updater._released(base),"unlocked executables ready")
	check(Updater._swap(base,folder,moved,installed),"complete swap")
	for file in Updater.FILES:
		check(FileAccess.get_file_as_string(base.path_join(file))=="MZ test "+file,"installed "+file)
	check(Updater._restore(base,folder,moved,installed),"rollback after launch failure")
	_old(base)

func _export_probe(base:String,folder:String):
	var dist:=ProjectSettings.globalize_path("res://../dist").simplify_path()
	check(_archive(folder,Updater.FILES,dist),"pack exported build")
	check(Updater._unpack(folder)=="ok","unpack exported build")
	var moved:=[]
	var installed:=[]
	check(Updater._swap(base,folder,moved,installed),"apply export in scratch folder")
	for file in Updater.FILES:
		check(FileAccess.get_sha256(base.path_join(file))==FileAccess.get_sha256(dist.path_join(file)),"exact contents "+file)
	if failures==0:
		var log_file:=base.path_join("update-probe.log")
		var pid:=OS.create_process(base.path_join("Milkyfrog.exe"),["--headless","--log-file",log_file,"--quit-after","260","--","--verify"])
		if OS.get_name()=="Windows":check(not Updater._released(base),"running game blocks update")
		var limit:=Time.get_ticks_msec()+35000
		while pid>0 and OS.is_process_running(pid) and Time.get_ticks_msec()<limit:
			OS.delay_msec(100)
		var log_text:=FileAccess.get_file_as_string(log_file) if FileAccess.file_exists(log_file) else ""
		check(pid>0 and "PROBE COMPLETE" in log_text and not "ERROR" in log_text,"installed build startup probe")
		if FileAccess.file_exists(log_file):DirAccess.remove_absolute(log_file)
	check(Updater._restore(base,folder,moved,installed),"restore temporary export")
	_old(base)

func _run():
	_metadata()
	await _confirmation()
	var temp:=OS.get_environment("MILKYFROG_VERIFY").replace("\\","/")
	if temp.is_empty():temp=ProjectSettings.globalize_path("res://tests")
	var base:=temp.path_join("更新 测试 %d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var folder:=base.path_join(Updater.STAGE)
	if not OS.has_feature("editor") or DirAccess.make_dir_absolute(base)!=OK or DirAccess.make_dir_absolute(folder)!=OK:
		quit(2)
		return
	check(Updater._mark(folder,"owner","Milkyfrog 1"),"claim fixture")
	_ranges(folder)
	_fixture(base,folder)
	if failures==0 and "--verify" in OS.get_cmdline_user_args() and "--probe-updater" in OS.get_cmdline_user_args():
		_export_probe(base,folder)
	Updater._clean(folder)
	for file in Updater.FILES:DirAccess.remove_absolute(base.path_join(file))
	check(DirAccess.remove_absolute(base)==OK,"scratch directory removed")
	print("UPDATER TEST: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
