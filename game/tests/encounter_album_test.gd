extends SceneTree

# A real framebuffer plus a unique temporary save. No live profile or tray.
var errors:=0
var checks:=0

func _init():
	var args:=OS.get_cmdline_user_args()
	if "--verify" not in args or "--test-profile" in args or DisplayServer.get_name()=="headless":
		quit(2)
		return
	_run.call_deferred()

func check(value:bool,why:String):
	checks+=1
	if not value:
		errors+=1
		printerr("Encounter album failed: ",why)

func _frames(count:int):
	for i in count:
		await process_frame
		await RenderingServer.frame_post_draw

func _fetch_photos(game):
	var s=game.stage
	var coins:int=game.d.coins
	var n:int=game.cfg.album.size()
	for roll in [.1,.85,.99,.85]:
		s.reset_session()
		s.social.enabled=true
		s.configure(1152,280,"zh",false,false,0,.2,false)
		s.sync_cast([5,6],[])
		var cast:Array=s._buddies.duplicate()
		for i in 2:
			cast[i].x=170.+i*335.
			cast[i].target=cast[i].x
			s._pose(cast[i])
		s.social._scan=100.
		check(s.social.begin(s,"fetch",cast,true),"fetch staged")
		var e:Dictionary=s.social.events[0]
		e.home=Vector2(170.,s._ground)
		e.roll=roll
		for i in 200:
			s._clock+=1./30.
			s._simulate(1./30.,1./30.)
			if e.snapped:break
		check(e.snapped and e.has("returned")==(roll>=.95),"fetch shutter timing")
		await _frames(2)
	check(game.cfg.album.size()==n+3 and game.d.coins==coins+game.model.ENCOUNTER_COINS,"three photos but one reward")
	var entries:Dictionary=game.model._read(game.model._path).ui
	for i in 3:
		var key:String=["crash","reverse","return"][i]
		check(entries.album[i].get("ending")==key and entries.get("fetch_"+key,false),"saved "+key)
		var folder:=OS.get_environment("MILKYFROG_VERIFY")
		if not folder.is_empty():
			var src:String=game.profile_dir.path_join("album").path_join(entries.album[i].file)
			check(DirAccess.copy_absolute(src,folder.path_join("Milkyfrog-Dog-"+key+".png"))==OK,"save ending preview")

func _closeup(game,kind:String,ids:Array,roam:bool):
	var s=game.stage
	s.reset_session()
	s.social.enabled=true
	s._rng.seed=24680
	s.configure(3840 if roam else 864,2160 if roam else 200,"zh",false,false,0,.2,roam)
	# Two nonparticipants of the exact same species, far from the real pair.
	s.sync_cast(ids+ids,[8])
	var cast:Array=s._buddies.slice(ids.size())
	for i in s._buddies.size():
		var b=s._buddies[i]
		var guest:bool=i<ids.size()
		b.x=80.+125.*i if guest else s._right-75.+105.*(i+1-ids.size()*2)
		if roam:
			b.floor_y=1900. if guest else 141.
			b.goal_y=b.floor_y
		b.target=b.x
		b.previous_x=b.x
		b.wait=60.
		b.next_idle=60.
		s._pose(b)
	if kind=="purify":
		cast[1].mood.set_mode("angry",20.)
	s.social._scan=100.
	check(s.social.begin(s,kind,cast,true),"staged "+kind)
	if s.social.events.is_empty():return
	var event:Dictionary=s.social.events[0]
	for i in 170:
		s._clock+=1./30.
		s._update_moods(1./30.)
		s._simulate(1./30.,1./30.)
		if kind=="purify":event.heal=true
		if event.snapped:break
	check(event.snapped,"shutter fired "+kind)
	await _frames(3)
	check(game.cfg.album[0].get("encounter","")==kind,"photo saved "+kind)
	var pic:=Image.load_from_file(game._photo_path())
	if not pic:
		check(false,"missing PNG")
		return
	var bounds:=pic.get_used_rect()
	check(bounds.size.y>260 and bounds.size.x<1050,"close-up includes the participants without distant doubles "+kind)
	check(Rect2i(Vector2i.ZERO,pic.get_size()).encloses(bounds.grow(5)),"clear margin around the action "+kind)
	if kind=="purify":
		check(cast[0].message=="消消气" and bounds.size.y>450,"bubble above screen edge retained")
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if not folder.is_empty():
		var file:="Milkyfrog-Album-%s.png"%{"purify":"God","slap":"Cat","stack":"Stack","fountain":"Fountain"}[kind]
		check(pic.save_png(folder.path_join(file))==OK,"write preview")
		print(file," ",pic.get_size())

func _playback(game):
	# Use the same metadata after a JSON round-trip. Current desktop actors
	# and the original furniture may no longer match the saved close-up.
	game._goto(4)
	game.cfg.album=JSON.parse_string(JSON.stringify(game.cfg.album))
	game.note_time=0.
	game.album_index=0
	game._load_photo()
	await _frames(2)
	var photo=game.album_texture
	var live:Array=game.stage._buddies.duplicate()
	var before:int=game.d.coins
	var n:int=game.cfg.album.size()
	check(game.hits.has("replay") and game.cfg.album[0].encounter=="fetch","replay offered for saved encounter")
	check(not game.hits.has("story"),"only the recorded performance is offered")
	game._activate("replay")
	var player=game.album_replay
	check(player!=null,"create embedded player")
	if player==null:return
	player.set_process(false)
	for i in 240:
		player._process(1./30.)
		if game.album_replay==null:break
		if player.s.social.events[0].has("returned"):
			for k in 5:player._process(1./30.)
			break
	await _frames(3)
	check(game.album_replay==player and player.s.social.events[0].roll>=.95,"original fetch ending")
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if not folder.is_empty():
		check(root.get_texture().get_image().save_png(folder.path_join("Milkyfrog-Replay.png"))==OK,"save replay preview")
	for i in 80:
		if game.album_replay==null:break
		player._process(1./30.)
	check(game.album_replay==null and game.album_texture==photo,"finish restores photo")
	check(game.stage._buddies==live and game.cfg.album.size()==n and game.d.coins==before,"playback leaves real game alone")
	game._activate("replay")
	game._activate("replay")
	check(game.album_replay==null,"stop button")
	game._activate("replay")
	game._activate("photo_1")
	check(game.album_replay==null and game.album_index==1,"direct selection cancels playback")
	game._activate("replay")
	game._fold()
	check(game.album_replay==null,"fold cancels playback")
	game._goto(4)
	game._activate("replay")
	game._goto(2)
	check(game.album_replay==null,"navigation cancels playback")
	game._goto(4)
	game.album_index=0
	game._load_photo()

func _classic(game):
	# Older automatic photos may predate close-ups, and contain JSON floats.
	var item:Dictionary=game.cfg.album[game.album_index]
	var original:Dictionary=item.duplicate(true)
	var photo=game.album_texture
	var scene:int=game.stage._scene
	var cast:Array=game.stage._buddies.duplicate()
	item.erase("closeup")
	item.title="工间广播体操"
	item.actors=[3.,11.,14.]
	item.story=2.
	game.note_time=0.
	game._activate("replay")
	var player=game.album_replay
	check(player!=null,"classic plays inside the album")
	if player!=null:
		player.set_process(false)
		for frame in 65:player._process(1./30.)
		await _frames(3)
		var actors:Array=player.s._actors
		check(actors.size()==3 and actors[0].id==3 and actors[1].id==11 and actors[2].id==14,"classic keeps the recorded cast")
		check(actors.size()==3 and actors[0].message=="左，右，左","aerobics cue")
		check(game.stage._scene==scene and game.stage._buddies==cast,"classic doesn't take over the desktop")
		check(game.hits.has("replay") and not game.hits.has("story"),"only Stop offered during playback")
		var folder:=OS.get_environment("MILKYFROG_VERIFY")
		if not folder.is_empty():
			check(root.get_texture().get_image().save_png(folder.path_join("Milkyfrog-Classic.png"))==OK,"save classic preview")
		game._activate("replay")
		check(game.album_replay==null and game.album_texture==photo,"stop restores classic photo")
	item.erase("story")
	check(game._album_story()==2,"title-only skit in Chinese")
	item.title="Desk aerobics"
	check(game._album_story()==2,"title-only skit in English")
	item.title="Desk snapshot"
	item.actors=[]
	game.queue_redraw()
	await _frames(2)
	check(game._album_story()==-1 and not game.hits.has("replay"),"manual snapshots stay static")
	item.encounter="ear"
	item.title="左耳进，右耳出"
	item.story=-1
	item.actors=[13.,6.]
	game._load_photo()
	await _frames(2)
	check(game.album_texture!=null and not game.hits.has("replay") and game.hits.has("copy"),"retired encounters keep the original still")
	game.cfg.album[game.album_index]=original
	game.queue_redraw()

func _run():
	var path:=ProjectSettings.globalize_path("res://tests/encounter-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var album:=path.path_join("album")
	var save:=path.path_join("milkyfrog.json")
	if DirAccess.dir_exists_absolute(path) or DirAccess.make_dir_recursive_absolute(album)!=OK:
		quit(2)
		return
	var game=load("res://main.tscn").instantiate()
	game.profile=path+"/"
	game.set_meta("external_test",true)
	root.add_child(game)
	game.set_process(false)
	game.stage.set_process(false)
	game.chimes.volume_db=-80.
	game.cfg.mute=true
	game._fold()
	await _frames(2)
	# Only enable disk writes after startup, for this private profile.
	game.model._path=save
	game.testing=false
	game.stage.encounter.emit("unknown",[0,1])
	check(game.d.coins==35 and game.d.encounters.is_empty(),"ignore unregistered events")
	game.stage.encounter.emit("snack",[5,7])
	game.stage.encounter.emit("snack",[5,7])
	check(game.d.coins==45 and game.cfg.album.is_empty() and not game.taking_shot,"reward before purchase, no camera")
	check(game.model.unlock("album"),"buy album")
	game.stage.sync_cast([0,9,5,7,17],[])
	var actors:Array=game.stage._buddies
	game.stage.report_encounter("snack",[actors[2],actors[3]])
	game.stage.report_encounter("gold",[actors[2],actors[4]])
	game.stage.report_encounter("gold",[actors[2],actors[4]])
	game.stage.last_story=2
	game.stage._actors.assign(actors.slice(0,2))
	game._story("skit",[0,9])
	game.stage._actors.clear()
	await _frames(12)
	check(game.chimes.stream==null,"mute suppresses the gold bite")
	check(game.d.coins==15 and game.d.encounters=={"snack":true,"gold":true},"pay each kind once and mark only saved photos")
	check(game.cfg.album.size()==3 and game.cfg.stories==[2],"two unique encounters plus the simultaneous skit")
	check(game.model._read(save).encounters==game.d.encounters,"history committed with photos")
	var names:={}
	check(game.album_texture==null,"closed album keeps no photo texture")
	game._goto(4)
	check(game.album_texture!=null,"opening album loads current photo")
	game._fold()
	check(game.album_texture==null,"fold releases photo")
	game._goto(4)
	for i in game.cfg.album.size():
		game.album_index=i
		game._load_photo()
		await _frames(2)
		var item:Dictionary=game.cfg.album[i]
		check(not names.has(item.file) and FileAccess.file_exists(game._photo_path()),"unique PNG on disk")
		names[item.file]=true
		if item.has("encounter"):
			check(item.story==-1 and game._album_story()==-1 and game.hits.has("replay"),"encounter replay independent of skits")
			check(item.actors==([5,17] if item.encounter=="gold" else [5,7]),"cast metadata retained")
		else:
			check(game._album_story()==2 and game.hits.has("replay"),"old skit replay still available")
			await _classic(game)
	game.cfg.mute=false
	game.d.phase="focus"
	game.stage.encounter.emit("gold",[5,17])
	check(game.chimes.stream==null,"focus suppresses the gold bite")
	game.d.phase="idle"
	game.stage.encounter.emit("gold",[5,17])
	check(game.chimes.stream==game.chimes._buffers.gold and game.chimes.stream!=null,"metal cue on repeated bite")
	check(not game.taking_shot and game.d.coins==15,"repeated encounter has no additional photo or coins")
	# A pre-closeup album gets one extra shot of the same event, on its
	# next live performance. Its records, original PNGs and rewards survive.
	for item in game.cfg.album:
		check(item.get("closeup",false),"automatic shot marked as a close-up")
		item.erase("closeup")
	game.stage._actors.assign(actors.slice(0,2))
	for cycle in 2:
		game.stage.report_encounter("snack",[actors[2],actors[3]])
		game._story("skit",[0,9])
		await _frames(3)
		check(game.cfg.album.size()==5 and game.cfg.stories==[2] and game.d.coins==15,"one close-up per legacy picture without extra rewards")
	game.stage._actors.clear()
	for file in names:check(FileAccess.file_exists(album.path_join(file)),"original photo still on disk")
	game._fold()
	await _closeup(game,"stack",[7,17,7],true)
	await _closeup(game,"fountain",[18,1],true)
	await _closeup(game,"slap",[11,5],false)
	await _closeup(game,"purify",[14,0],true)
	check(game.cfg.album[0].get("ending")=="healed","healing outcome recorded")
	await _fetch_photos(game)
	await _playback(game)
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if not folder.is_empty():
		game._goto(4)
		await _frames(4)
		check(root.get_texture().get_image().save_png(folder.path_join("Milkyfrog-Album-Page.png"))==OK,"album page preview")
	game.model.debug_enabled=true
	game._reset_save()
	check(game.cfg.album.is_empty() and game.d.encounters.is_empty() and DirAccess.get_files_at(album).is_empty(),"reset removes previously saved encounter photos")
	game.testing=true
	game.queue_free()
	await process_frame
	for suffix in ["",".new",".bak"]:
		if FileAccess.file_exists(save+suffix):DirAccess.remove_absolute(save+suffix)
	DirAccess.remove_absolute(album)
	DirAccess.remove_absolute(path)
	print("Encounter album checks: ",checks,", failures: ",errors)
	quit(errors)
