extends "res://tests/history_test.gd"

func _card_shot(name:String):
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if folder.is_empty():return
	game.queue_redraw()
	await _settle()
	var rect:Rect2=game._card_rect()
	_check(rect.has_area() and Rect2(Vector2.ZERO,Vector2(root.content_scale_size)).encloses(rect),"card fits "+name)
	var shot:=root.get_texture().get_image().get_region(Rect2i(rect.grow(4)))
	shot.save_png(folder.path_join(name+".png"))

func _run():
	root.always_on_top=false
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.set_process(false)
	game.cfg.windows={"size":[1120,656],"panel":[.5,.5]}
	var d:Dictionary=game.d
	game.cfg.mute=true
	game.note_time=0.
	d.focus_owned=true
	d.focus_min=30
	d.short_min=7
	d.auto_print=false
	game._goto(1)
	await _snap("Study")
	game._fold()
	await _settle()
	await _click("nursery",MOUSE_BUTTON_RIGHT)
	_check(game.quick.opened,"quick open")
	await _click("quick_start")
	_check(d.phase=="focus" and not game.show_panel,"quick start")
	game.model.tick(1980.)
	await _card_shot("Overtime")
	_check(d.phase=="extra" and d.study.total==1980. and d.remaining==180.,"extra time")
	await _click("quick_break")
	_check(d.phase=="short" and d.remaining==420.,"custom break time")
	await _click("watch")
	await _card_shot("Resting")
	_check(game.timer_tint()!=Color.WHITE,"green break icon")
	await _click("quick_toggle")
	game.model.tick(15.)
	_check(d.paused and d.remaining==420. and game.quick.opened,"pause break")
	await _card_shot("RestPaused")
	await _click("quick_toggle")
	_check(not d.paused,"resume break")
	game.model.tick(540.)
	await _card_shot("Rested")
	_check(d.phase=="ready" and d.study.total==1980.,"wait after break")
	await _click("quick_start")
	game.model.tick(1800.)
	await _settle()
	await _click("quick_start")
	game.model.tick(300.)
	await _click("watch_toggle")
	game.model.tick(200.)
	await _click("watch_toggle")
	game.model.tick(420.)
	await _click("watch")
	await _click("quick_end")
	await _card_shot("Summary")
	_check(d.studies.size()==1 and d.studies[0].total==4500. and d.studies[0].coins==30,"75 minutes, 30 coins")
	_check(d.studies[0].parts[0].rest==540. and d.studies[0].parts[2].pause==200.,"pauses excluded")
	await _click("quick_undo")
	_check(d.studies.is_empty() and d.study.total==4500. and d.remaining==1080.,"undo")
	await _click("watch")
	await _click("quick_end")
	await _click("quick_details")
	# Simulated ticks above run in a single second. Give the preview a
	# matching wall clock without altering the measured work/rest durations.
	var session:Dictionary=d.studies.back()
	var anchor:=Time.get_unix_time_from_datetime_string("2026-12-31 14:00:00")
	session.start=anchor
	session.end=anchor+5240
	for i in 3:session.parts[i].at=anchor+[0,2520,4320][i]
	await _snap("RunHistory")
	_check(game.history.by_run and game.hits.has("history_pick_0"),"history")
	var saved=game.model.get_script().new()
	saved._restore(JSON.parse_string(JSON.stringify(d)))
	_check(saved.data.studies.size()==1 and saved.data.studies.front().total==4500.,"reload history")
	await _click("history_back")
	await _click("pace1")
	await _click("start")
	game.model.tick(2220.)
	await _settle()
	_check(d.phase=="focus" and d.study.parts.size()==2,"auto cycle")
	await _click("quick_close")
	await _click("stop")
	await _click("quick_close")
	await _click("pace2")
	await _click("start")
	game.model.tick(1801.)
	_check(d.phase=="idle" and d.studies.back().total==1800.,"countdown")
	await _settle()
	await _click("quick_close")
	await _click("pace0")
	game.cfg.cast=[0,0,9,2]
	game.cfg.limit=3
	d.counts[0]=2
	game._sync_cast()
	game._count_company(5.,false)
	game._count_company(5.,true)
	game._away=true
	game._count_company(4.,false)
	game._away=false
	_check(d.companions=={"0":5.,"9":5.},"unique visible time")
	saved=game.model.get_script().new()
	saved._restore(JSON.parse_string(JSON.stringify(d)))
	_check(saved.data.companions==d.companions,"companions reload")
	game.selected=2
	for id in game.model.ACTIVE:d.counts[id]=2
	d.companions["2"]=18236.
	d.seen[2]="2026-12-26"
	d.touches[2]=162
	game._goto(2)
	await _snap("Company")
	game.cfg.windows={"size":[864,506],"panel":[.5,.5]}
	game._goto(2)
	await _snap("CompanySmall")
	print("Study UI ",checks," checks, failures ",errors)
	quit(1 if errors else 0)
