extends RefCounted
## Normalisation only. No files, offline rewards or global profile state.
static func fields(data:Dictionary,saved:Dictionary,active:Array,suggest:Callable)->void:
	# JSON decodes numbers as floats. Restore scalar and indexed ids as ints.
	for key in data:
		if not saved.has(key):
			continue
		var v: Variant = saved[key]
		if typeof(data[key]) == TYPE_INT and typeof(v) in [TYPE_FLOAT, TYPE_INT]:
			data[key] = maxi(0, int(v))
		elif typeof(data[key]) == TYPE_FLOAT and typeof(v) in [TYPE_FLOAT, TYPE_INT]:
			data[key] = maxf(0.0, float(v))
		elif typeof(v) == typeof(data[key]) and key not in ["counts", "seen", "touches", "recipes"]:
			data[key] = v
	for key in ["counts", "seen", "touches", "recipes"]:
		if not saved.get(key) is Array:
			continue
		for i in active:
			if i >= saved[key].size(): continue
			var value: Variant = saved[key][i]
			if key == "seen" and value is String:
				data.seen[i] = value
			elif key == "recipes" and value is Array and value.size() == 2:
				if typeof(value[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(value[1]) in [TYPE_INT, TYPE_FLOAT]:
					if int(saved.get("version",1))>=2:
						var a:=int(value[0])
						var b:=int(value[1])
						if a in active and b in active and suggest.call(a,b)==i:
							data.recipes[i]=[a,b]
			elif key in ["counts", "touches"] and typeof(value) in [TYPE_INT, TYPE_FLOAT]:
				data[key][i] = maxi(0, int(value))

static func restore_history(data:Dictionary) -> void:
	for date in data.days.keys():
		var seconds:Variant = data.days[date]
		if typeof(seconds) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(seconds) or seconds <= 0 or not _valid_day(date):
			data.days.erase(date)
	for date in data.focus_sessions.keys():
		var rows:Variant = data.focus_sessions[date]
		if rows is Array and data.days.has(date):
			var clean := []
			for row in rows:
				if not row is Array or row.size()!=2:continue
				if typeof(row[0]) not in [TYPE_INT, TYPE_FLOAT] or typeof(row[1]) not in [TYPE_INT, TYPE_FLOAT]:continue
				if row[0]>=0 and row[0]<86400 and is_finite(row[1]) and row[1]>0:clean.append([int(row[0]),float(row[1])])
			if not clean.is_empty():
				data.focus_sessions[date]=clean
				continue
		data.focus_sessions.erase(date)
	if data.phase not in ["focus","extra"] or not data.focus_sessions.has(data.focus_day):
		data.focus_day=""


static func _valid_day(date:String)->bool:
	if date.length()!=10:return false
	var y:=int(date.left(4))
	var m:=int(date.substr(5,2))
	var day:=int(date.right(2))
	if y<1 or m<1 or m>12 or day<1 or day>31:return false
	var first:=Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":1})
	return Time.get_date_string_from_unix_time(first+(day-1)*86400)==date
