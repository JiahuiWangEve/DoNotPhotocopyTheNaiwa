extends RefCounted
# Study totals are credited from exactly the same intervals as the daily log.
# All timestamps are local wall-clock seconds for display, never for totals.
var undo:Dictionary={}

static func begin(d,stamp:float):
	if d.study.is_empty():
		d.study={"start":stamp,"total":0.,"rounds":0,"coins":0,"parts":[]}
	d.study.parts.append({"at":stamp,"goal":d.focus_min*60,"work":0.,"pause":0.,"rest":0.})

static func add(d,field:String,seconds:float):
	if d.study.is_empty() or seconds<=0.:return
	var part:Dictionary=d.study.parts.back()
	part[field]+=seconds
	if field=="work":d.study.total+=seconds

func finish(d,stamp:float,manual:bool):
	undo.clear()
	if d.study.is_empty():return
	if d.study.total>0.:
		d.study.end=stamp
		d.studies.append(d.study)
		if manual:
			for key in ["phase","paused","remaining","focus_day","phase_duration"]:undo[key]=d[key]
	d.study={}

func resume(d):
	if undo.is_empty() or d.studies.is_empty() or d.phase!="idle":return
	d.study=d.studies.pop_back()
	d.study.erase("end")
	for key in undo:d[key]=undo[key]
	undo.clear()

static func _valid(entry,closed:bool)->bool:
	if not entry is Dictionary or not entry.get("parts") is Array or entry.parts.is_empty():return false
	for key in ["start","total","rounds","coins","end"] if closed else ["start","total","rounds","coins"]:
		if typeof(entry.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(entry[key]) or entry[key]<0.:return false
	for part in entry.parts:
		if not part is Dictionary:return false
		for key in ["at","goal","work","pause","rest"]:
			if typeof(part.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(part[key]) or part[key]<0.:return false
	return true

func restore(d,stamp:float):
	undo.clear()
	d.studies=d.studies.filter(func(entry):return _valid(entry,true))
	if not _valid(d.study,false) or d.phase=="idle":d.study={}
	if d.phase in ["focus","extra"] and d.study.is_empty():
		# Keep only the identifiable current segment on pre-session saves.
		var prior:=0.
		if d.focus_sessions.has(d.focus_day):
			prior=float(d.focus_sessions[d.focus_day].back()[1])
		begin(d,maxf(0.,stamp-prior))
		add(d,"work",prior)
		if d.phase=="extra":d.study.rounds=1

static func clock(seconds:float)->String:
	var n:=floori(seconds+.0001)
	return "%d:%02d:%02d"%[n/3600,n/60%60,n%60] if n>=3600 else "%02d:%02d"%[n/60,n%60]

static func stamp_text(value:float,full:=false)->String:
	var iso:=Time.get_datetime_string_from_unix_time(int(value),true)
	return iso.substr(5,11) if full else iso.substr(11,5)
