extends RefCounted
## Download only public release bytes. The caller checks the assembled file
## against GitHub's authoritative size and SHA-256 before it can be unpacked.
const COUNT:=4
const MIRRORS:=["https://gh-proxy.org/","https://ghproxy.net/"]
var received:=0
var _active:Dictionary={}

func cancel() -> void:
	# Do not leave our own background clients writing to the staging directory.
	for pid in _active:
		if OS.is_process_running(pid):OS.kill(pid)
	_active.clear()

static func _length(path:String) -> int:
	if not FileAccess.file_exists(path):return 0
	var f:=FileAccess.open(path,FileAccess.READ)
	return f.get_length() if f else 0

static func _append(out:FileAccess,source:String) -> bool:
	var f:=FileAccess.open(source,FileAccess.READ)
	if not f:return false
	var remaining:=f.get_length()
	while remaining>0:
		var amount:=mini(remaining,1024*1024)
		var block:=f.get_buffer(amount)
		if block.size()!=amount or not out.store_buffer(block):return false
		remaining-=amount
	return true

static func _parts(path:String,size:int) -> Array:
	var parts:=[]
	var count:=mini(size,COUNT)
	for i in count:
		@warning_ignore("integer_division")
		var start:int=size*i/count
		@warning_ignore("integer_division")
		var end:int=size*(i+1)/count
		parts.append({"start":start,"end":end,"path":path+".part"+str(i),"tmp":path+".tmp"+str(i)})
	return parts

static func _keep(part:Dictionary) -> String:
	var length:=_length(part.tmp)
	if length==0:return "network"
	if length+_length(part.path)>part.end-part.start:return "invalid"
	var file:=FileAccess.open(part.path,FileAccess.READ_WRITE if FileAccess.file_exists(part.path) else FileAccess.WRITE)
	if not file:return "disk"
	file.seek_end()
	if not _append(file,part.tmp):return "disk"
	file.close()
	if DirAccess.remove_absolute(part.tmp)!=OK:return "disk"
	return "ok"

static func _join(path:String,parts:Array) -> String:
	var dest:=FileAccess.open(path,FileAccess.WRITE)
	if not dest:return "disk"
	for part in parts:
		if _length(part.path)!=part.end-part.start:return "invalid"
		if not _append(dest,part.path):return "disk"
	dest.close()
	return "ok"

func _round(owner_node:Node,parts:Array,curl:String,url:String,official:bool) -> String:
	# Byte ranges are [start,end) locally and inclusive on the wire. Save
	# interrupted ranges, so a different route only needs to supply the tail.
	var total:=0
	var result:="ok"
	for part in parts:
		var got:=_length(part.path)
		if got>part.end-part.start:return "invalid"
		total+=got
		if got==part.end-part.start:continue
		var first:int=part.start+got
		var args:=PackedStringArray(["--disable","--silent","--fail","--globoff","--proto","=https",
			"--header","Accept: application/octet-stream","--connect-timeout","8","--max-time","180",
			"--speed-limit","65536","--speed-time","10","--range","%d-%d"%[first,part.end-1],
			"--max-filesize",str(part.end-first),"--output",part.tmp,"--url",url])
		if official:args.append_array(["--proto-redir","=https","--location","--max-redirs","1"])
		var pid:=OS.create_process(curl,args,false)
		if pid>0:_active[pid]=part
		else:result="network"
	if _active.is_empty():return "ok" if result=="ok" else "unsupported"
	while not _active.is_empty():
		await owner_node.get_tree().create_timer(.2).timeout
		received=total
		for pid in _active.keys():
			var part:Dictionary=_active[pid]
			var progress:=_length(part.tmp)
			received+=progress
			if OS.is_process_running(pid):continue
			_active.erase(pid)
			var kept:=_keep(part)
			if kept in ["disk","invalid"]:
				cancel()
				return kept
			total+=progress
			if _length(part.path)<part.end-part.start:
				if kept=="ok":result="slow"
				elif result=="ok":result="network"
	received=total
	return result

func run(owner_node:Node,asset:Dictionary,path:String) -> String:
	received=0
	var curl:=OS.get_environment("SystemRoot").replace("\\","/").path_join("System32/curl.exe")
	if OS.get_name()!="Windows" or not curl.is_absolute_path() or not FileAccess.file_exists(curl):return "unsupported"
	var parts:=_parts(path,asset.bytes)
	var slow:=false
	# Never pass an API token, signed CDN address or local data to a mirror.
	var sources:=[asset.url,MIRRORS[0]+asset.public_url,MIRRORS[1]+asset.public_url,asset.url]
	for url in sources:
		var status:=await _round(owner_node,parts,curl,url,url==asset.url)
		if status=="ok":return _join(path,parts)
		if status=="slow":slow=true
		elif status!="network":return status
	return "slow" if slow else "network"
