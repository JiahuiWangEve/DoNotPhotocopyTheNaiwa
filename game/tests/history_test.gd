extends "res://tests/menu_test.gd"

func _key(code:Key):
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event,true)
	await _settle()

func _snap(name:String):
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if folder.is_empty():return
	game.hover=""
	game.queue_redraw()
	await _settle()
	var shot:=root.get_texture().get_image().get_region(Rect2i(game.windows.panel))
	_check(shot.save_png(folder.path_join("Milkyfrog-"+name+".png"))==OK,"capture "+name)

func _run():
	root.always_on_top=false
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.set_process(false)
	game.cfg.windows={"size":[1120,656],"panel":[.5,.5]}
	game.cfg.mute=true
	game.note_time=0.
	game.d.album_owned=true
	game.d.focus_owned=true
	game._goto(1)
	await _settle()
	await _click("history_open")
	_check(game.history.date==game.history.today and not game.hits.has("history_prev"),"empty history")
	await _click("history_back")
	var day:="2024-02-29"
	var sessions:=[]
	for i in 8:sessions.append([32400+i*2400,1500.])
	game.d.days={"2021-04-15":5200.,day:12000.}
	game.d.focus_sessions={day:sessions}
	game.d.rounds=8
	for i in [2,3,6,8,10,11,12,14,17,18,19,23,25,28]:
		game.d.days["2024-02-%02d"%i]=1800.
	await _click("start")
	await _click("history_open")
	_check(game.history.date==day and game.hits.has("history_day_29") and not game.hits.has("history_day_30"),"leap month")
	await _snap("History")
	await _click("history_earlier")
	_check(game.history.row_page==1 and not game.hits.has("history_earlier"),"short final session page")
	await _click("history_later")
	await _click("history_day_6")
	_check(game.history.date=="2024-02-06" and not game.hits.has("history_earlier"),"legacy total only")
	await _key(KEY_LEFT)
	_check(game.history.date=="2021-04-15" and not game.hits.has("history_prev"),"oldest month")
	await _click("history_next")
	await _click("lang")
	await _snap("History-EN")
	await _click("lang")
	await _click("history_today")
	_check(game.history.date==game.history.today,"today")
	await _key(KEY_ESCAPE)
	_check(game.hits.has("pause") and game.d.phase=="focus","browsing keeps the timer active")
	await _click("stop")
	await _click("pg4")
	_check(not game.hits.has("prev") and not game.hits.has("next"),"no empty pages")
	var photo:={"title":"工间广播体操","story":0,"actors":[0,9],"file":"1000.png","date":"2026-12-29 17:40:17"}
	for i in 60:game.cfg.album.append(photo.duplicate(true))
	game.d.encounters={"snack":true}
	for wide in [true,false]:
		game.windows.area=Vector2(2200,1400) if wide else Vector2(1366,768)
		game._metrics()
		game.album_index=0
		game.queue_redraw()
		await _settle()
		var n:int=game.Wide.album_rows(game)
		_check(n==(7 if wide else 5) and game.hits.has("photo_%d"%(n-1)) and not game.hits.has("photo_%d"%n),"page length")
		await _click("photo_2")
		await _click("replay")
		_check(game.album_replay!=null,"replay active")
		await _click("next")
		_check(game.album_replay==null and game.album_index==n,"turn page from middle and cancel replay")
		await _key(KEY_RIGHT)
		_check(game.album_index==2*n and game.hits.has("photo_%d"%(2*n)),"keyboard turns full pages")
		await _click("prev")
		await _key(KEY_PAGEUP)
		await _click("prev")
		_check(game.album_index==floori(59./n)*n and game.hits.has("photo_59"),"last page includes last photo")
		await _click("photo_59")
		await _click("next")
		_check(game.album_index==0 and game.hits.has("photo_0"),"wrap to first")
	game.d.encounters.clear()
	game.queue_redraw()
	await _settle()
	var rows:int=game.Wide.album_rows(game)
	await _click("next")
	_check(game.album_index==rows and game.hits.has("photo_%d"%rows),"hinted list uses its own row count")
	print("History and album checks ",checks," failures ",errors)
	quit(errors)
