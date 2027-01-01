extends RefCounted
## Read, recover and replace files without interpreting the save schema.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed := JSON.new()
	if parsed.parse(FileAccess.get_file_as_string(path)) != OK or not parsed.data is Dictionary:
		return {}
	var saved: Dictionary = parsed.data
	if not saved.get("counts") is Array or saved.counts.is_empty():
		return {}
	return saved

static func write(_path:String,data:Dictionary,recovering:bool)->bool:
	var path := ProjectSettings.globalize_path(_path)
	var staging := path + ".new"
	var file := FileAccess.open(staging, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		return false
	if not recovering and FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			return false
	if DirAccess.rename_absolute(staging, path) != OK:
		return false
	return true
