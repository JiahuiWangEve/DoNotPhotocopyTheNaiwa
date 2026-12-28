extends SceneTree
## Offline. With -- --verify --probe-updater, also unpack and launch a copy
## of the local export under --verify. Never use the real installation.

const Updater=preload("res://scripts/updater.gd")
var failures:=0
var checks:=0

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

func _ranges(folder:String):
	var path:=folder.path_join(Updater.PACKAGE)
	var content:="0123456789abcde"
	var parts:=Updater.Transfer._parts(path,content.length())
	check(parts.size()==4 and parts[0].start==0 and parts.back().end==content.length(),"four ranges, uneven length")
	for part in parts:
		var piece:=content.substr(part.start,part.end-part.start)
		var prefix:=FileAccess.open(part.path,FileAccess.WRITE)
		prefix.store_string(piece.left(1))
		prefix.close()
		check(Updater.Transfer._keep(part)=="network","missing response keeps previous bytes")
		var tail:=FileAccess.open(part.tmp,FileAccess.WRITE)
		tail.store_string(piece.substr(1))
		tail.close()
		check(Updater.Transfer._keep(part)=="ok","resume after switching source")
	check(Updater.Transfer._join(path,parts)=="ok" and FileAccess.get_file_as_string(path)==content,"reassembled in original order")
	var extra:=FileAccess.open(parts[0].tmp,FileAccess.WRITE)
	extra.store_string("error")
	extra.close()
	check(Updater.Transfer._keep(parts[0])=="invalid","oversized range rejected")
	check(not Updater._verified(path,content.length(),"0".repeat(64)),"wrong mirror data cannot enter installer")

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
