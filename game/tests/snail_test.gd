extends "res://tests/social_test.gd"

const Model=preload("res://scripts/model.gd")
const SHOWS:=[
	["race",19,13],
	["waitup",19,16],
	["belt",19],
	["tenant",19,3],
	["knock",19,11],
	["stolen",19,5],
	["kin",19,7],
	["villa",19,17],
	["wrongegg",19,9],
	["peek",19,0],
	["ping",19,18],
	["lightspeed",19,14],
	["parcel",19,1],
	["castle",19,15,1,6],
	["rearend",19,19]
]
var frames:=[]
var folder:=""

func _time_reward():
	var m:=Model.new()
	m.setup("")
	m.tick(60.)
	_check(m.data.patient_jobs==0,"intro job")
	m.set_job(0,9,0)
	m.data.coins=500
	m.rush()
	m.tick(2700.)
	_check(m.data.patient_jobs==0,"paid job")
	m.debug_enabled=true
	m.tick(1.)
	m.debug_enabled=false
	m.tick(3480.)
	_check(m.data.patient_jobs==0,"partly boosted job")
	m.tick(3600.*17.)
	m._advance(7200.,true,Time.get_unix_time_from_system())
	_check(m.data.patient_jobs==19 and m.data.counts[19]==0,"offline progress")
	var fresh:=Model.new()
	fresh._restore(JSON.parse_string(JSON.stringify(m.data)))
	fresh.data.focus_owned=true
	fresh.start_focus()
	fresh.tick(3300.)
	_check(fresh.snail_pending and fresh.data.counts[19]==1 and fresh.data.counts[18]==0,"focus counts independent of whale")
	_check(not fresh.set_pair(19,0) and fresh.set_job(19,9,0),"clone only")
	fresh.tick(3600.)
	_check(fresh.data.counts[19]==2 and fresh.data.patient_jobs==20,"copies")
	var loaded:=Model.new()
	loaded._restore(JSON.parse_string(JSON.stringify(fresh.data)))
	_check(loaded.data.source==19 and loaded.data.counts[19]==2 and not loaded.snail_pending,"load copies once")

func _run():
	if not "--verify" in OS.get_cmdline_user_args():
		quit(2)
		return
	_time_reward()
	root.always_on_top=false
	var game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.set_process(false)
	s=game.stage
	s.set_process(false)
	s.silent=true
	game.cfg.mute=true
	game.note_time=0.
	s.encounter.connect(_on_encounter)
	var graphics:=DisplayServer.get_name()!="headless"
	if graphics:
		folder=OS.get_environment("MILKYFROG_VERIFY")
		game.cfg.windows={"size":[1210,709],"panel":[.5,.5]}
		game.selected=19
		for id in game.model.ACTIVE:game.d.counts[id]=1
		game._goto(2)
		await process_frame
		await RenderingServer.frame_post_draw
		_check(game.hits.has("pet19") and game.hits.has("clone_reward"),"new card")
		if folder:
			var shot:=root.get_texture().get_image()
			shot.get_region(Rect2i(game.windows.panel)).save_png(folder.path_join("Family16.png"))
		game._activate("clone_reward")
		_check(game.d.source==19 and game.d.mode==0,"clone from family")
		game._fold()
	for row in SHOWS:
		var kind:String=row[0]
		for roam in [false,true]:
			var actors:=_arrange(row.slice(1),roam,[2] if kind=="belt" else [])
			s.social._scan=INF
			if kind=="belt":
				s._visit_prop(0,actors[0])
				for n in 350:
					_step()
					if not s.social.events.is_empty():break
			else:
				_check(s.social.start(s,actors[1] if roam else actors[0],actors[0] if roam else actors[1]),kind+" trigger")
			if not roam and folder and not s.social.events.is_empty():
				var ev:Dictionary=s.social.events[0]
				while ev.age<ev.shot and s.social.events.has(ev):_step()
				s._photo_cast=actors
				var view=s.photo_frame(kind)
				s._photo_cast=[]
				root.add_child(view)
				await process_frame
				await RenderingServer.frame_post_draw
				var image:Image=view.get_texture().get_image()
				var frame:=image.get_region(image.get_used_rect())
				frames.append(ImageTexture.create_from_image(frame))
				view.queue_free()
			_check_event(kind,actors)
	var actors:=_arrange([19,2],true)
	s._contact_moods(actors[0],actors[1],{})
	actors[0].mood.set_mode("calm")
	for i in 7:_step()
	_check(actors[0].frame in [s._poses.snail[14],s._poses.snail[15]],"tuck after touch")
	s.set_mood(0,"angry")
	for i in 7:_step()
	_check(actors[0].frame==s._poses.snail[20] and absf(actors[0].vx)>100.,"angry shell dash")
	if frames.size()==15:
		var view:=SubViewport.new()
		view.size=Vector2i(1440,660)
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var board:=Node2D.new()
		view.add_child(board)
		board.draw.connect(func():
			board.draw_rect(Rect2(0,0,1440,660),Color("f3e7d1"))
			for i in 15:
				var xy:=Vector2(288*(i%5),220*(i/5))
				board.draw_rect(Rect2(xy+Vector2(5,5),Vector2(278,210)),Color("fffaf0"))
				board.draw_string(game.bold,xy+Vector2(8,33),s.social.TITLES[SHOWS[i][0]][0],HORIZONTAL_ALIGNMENT_CENTER,272,18,Color("45391e"))
				var dims:Vector2=frames[i].get_size()
				dims*=minf(250./dims.x,155./dims.y)
				board.draw_texture_rect(frames[i],Rect2(xy+Vector2(144,122)-dims*.5,dims),false))
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(folder.path_join("Snail15.png"))
		view.queue_free()
	print("SNAIL 15 x 2 failures ",failures)
	quit(int(failures>0))
