extends SceneTree
## Synthetic data written by each release's own Model. Never use the live profile.
const Model=preload("res://scripts/model.gd")
var failures:=0

func check(ok:bool,context:String):
	if not ok:
		printerr("Migration failed ",context)
		failures+=1

func _init():
	var fixtures:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy.json"))
	check(fixtures.size()==16,"1.9.3 through 1.12.2")
	var dir:=ProjectSettings.globalize_path("user://legacy-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(dir)!=OK:quit(2);return
	for tag in fixtures:
		var path:=dir.path_join(str(tag)+".json")
		var raw:Dictionary=fixtures[tag]
		var f:=FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify(raw))
		f.close()
		for pass_id in 2:
			var m:=Model.new()
			m.setup(path)
			var d:Dictionary=m.data
			check(d.coins==743 and d.total==42 and d.progress==11.,tag+" economy")
			check(d.counts[0]==4 and d.touches[0]==117 and d.seen[0]=="2026-01-10",tag+" family")
			check(d.ui.cast==[0,9,0] and d.ui.cast_traits==[1,0,0],tag+" roster")
			check(d.ui.limit==7 and is_equal_approx(d.ui.furniture_positions["8"],.38),tag+" layout")
			check(d.focus_owned and d.album_owned and d.focus_min==38,tag+" timer")
			if raw.version<7:check(d.spaces.size()==3,tag+" old spaces")
			if raw.has("playground_owned"):check(d.playground_owned and d.ui.play_limit==23,tag+" playground")
			if raw.version>=8:check(d.patient_jobs==12,tag+" snail")
			if raw.version>=9:check(d.companions["0"]==450.,tag+" time")
			check(m.save(),tag+" save")
		for suffix in ["",".bak",".new"]:
			if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)
	DirAccess.remove_absolute(dir)
	print("Migration ",fixtures.size()," releases, failures ",failures)
	quit(1 if failures else 0)
