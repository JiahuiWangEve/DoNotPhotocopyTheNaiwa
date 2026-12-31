extends RefCounted
## Download one route at a time. Each official source writes a separate
## resumable file. Never join two replies if a server ignored the Range header.
const COUNT:=4 # older staging directories held four fragments
const MIN_RATE:=200*1024
const CACHE:="milkyfrog-download"
var source:=""
var received:=0
var _active:Dictionary={}

func cancel():
	for pid in _active:
		if OS.is_process_running(pid):OS.kill(pid)
	_active.clear()

static func _length(path:String)->int:
	if not FileAccess.file_exists(path):return 0
	var f:=FileAccess.open(path,FileAccess.READ)
	return f.get_length() if f else 0

static func _prepare(base:String,sha:String)->String:
	if sha.length()!=64 or not ("0x"+sha).is_valid_hex_number(true):return ""
	var parent:=DirAccess.open(base)
	if not parent or parent.is_link(CACHE):return ""
	if not parent.dir_exists(CACHE) and parent.make_dir(CACHE)!=OK:return ""
	var path:=base.path_join(CACHE)
	var folder:=DirAccess.open(path)
	if not folder:return ""
	for name in ["hash","GitHub.part","Gitee.part"]:
		if folder.is_link(name) or folder.dir_exists(name):return ""
	var marker:=path.path_join("hash")
	if not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker)!=sha:
		for name in ["GitHub.part","Gitee.part"]:
			if folder.file_exists(name) and folder.remove(name)!=OK:return ""
		var f:=FileAccess.open(marker,FileAccess.WRITE)
		if not f:return ""
		f.store_string(sha)
		f.close()
		if FileAccess.get_file_as_string(marker)!=sha:return ""
	return path

static func _routes(asset:Dictionary,folder:String)->Array:
	var routes:=[]
	if asset.has("gitee"):routes.append(["Gitee",asset.gitee])
	if asset.has("url"):
		routes.append(["GitHub",asset.url])
		routes.append(["GitHub",asset.public_url])
	var jobs:=[]
	for r in routes:
		jobs.append({"name":r[0],"url":r[1],"path":folder.path_join(r[0]+".part"),"fresh":false})
	# Keep the two GitHub routes in their original order and try the most
	# advanced partial first. Identical sizes retain the Gitee preference.
	if jobs.size()>1 and jobs[0].name=="Gitee":
		var gt:=_length(jobs[0].path)
		var gh:=_length(jobs[1].path)
		if gh>gt and gh<=asset.bytes:jobs.push_front(jobs.pop_at(1))
	return jobs

func _start(curl:String,job:Dictionary,size:int)->bool:
	var was:=_length(job.path)
	if was>size or job.fresh:
		if FileAccess.file_exists(job.path) and DirAccess.remove_absolute(job.path)!=OK:return false
		was=0
	job.initial=was
	var args:=PackedStringArray(["--disable","--silent","--fail","--globoff","--proto","=https",
		"--proto-redir","=https","--location","--max-redirs","4","--user-agent","Milkyfrog",
		"--header","Accept: application/octet-stream","--connect-timeout","7","--max-time","360",
		"--speed-limit",str(MIN_RATE),"--speed-time","9","--max-filesize",str(size)])
	if was>0:args.append_array(["--continue-at","-"])
	args.append_array(["--output",job.path,"--url",job.url])
	var pid:=OS.create_process(curl,args,false)
	if pid<=0:return false
	_active[pid]=job
	return true

static func _valid(path:String,asset:Dictionary)->bool:
	return _length(path)==asset.bytes and FileAccess.get_sha256(path)==asset.sha

func _take(job:Dictionary,path:String,jobs:Array)->String:
	cancel()
	source=job.name
	received=_length(job.path)
	if DirAccess.copy_absolute(job.path,path)!=OK:return "disk"
	for route in jobs:
		if FileAccess.file_exists(route.path):DirAccess.remove_absolute(route.path)
	return "ok"

func run(owner_node:Node,asset:Dictionary,path:String)->String:
	source=""
	received=0
	var curl:=OS.get_environment("SystemRoot").replace("\\","/").path_join("System32/curl.exe")
	if OS.get_name()!="Windows" or not curl.is_absolute_path() or not FileAccess.file_exists(curl):return "unsupported"
	var folder:=_prepare(OS.get_user_data_dir(),asset.sha)
	if folder.is_empty():return "disk"
	var jobs:=_routes(asset,folder)
	var pending:=jobs.duplicate()
	var status:="network"
	for job in jobs:
		if _valid(job.path,asset):return _take(job,path,jobs)
		if _length(job.path)>=asset.bytes:job.fresh=true
	while not pending.is_empty():
		var job:Dictionary=pending.pop_front()
		if job.fresh and job.has("initial") and _length(job.path)>job.initial:continue
		if not _start(curl,job,asset.bytes):
			status="disk"
			continue
		source=job.name
		received=job.initial
		var pid:int=_active.keys()[0]
		while OS.is_process_running(pid):
			await owner_node.get_tree().create_timer(.2).timeout
			if not _active.has(pid):return "network"
			received=_length(job.path)
		_active.erase(pid)
		if _valid(job.path,asset):return _take(job,path,jobs)
		var size:=_length(job.path)
		if size>=asset.bytes:
			DirAccess.remove_absolute(job.path)
			status="invalid"
		elif size>job.initial and status=="network":status="slow"
		# A server refusing Range may need a single fresh attempt. Do not
		# discard further progress made by another URL for the same file.
		if job.initial>0 and not job.fresh and (size==job.initial or size>=asset.bytes):
			job.fresh=true
			pending.append(job)
	return status
