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
	game.stage.encounter.emit("snack",[5,7])
	game.stage.encounter.emit("gold",[5,17])
	game.stage.encounter.emit("gold",[5,17])
	game.stage.last_story=2
	game._story("skit",[0,9])
	await _frames(12)
	check(game.chimes.stream==null,"mute suppresses the gold bite")
	check(game.d.coins==15 and game.d.encounters=={"snack":true,"gold":true},"pay each kind once and mark only saved photos")
	check(game.cfg.album.size()==3 and game.cfg.stories==[2],"two unique encounters plus the simultaneous skit")
	check(game.model._read(save).encounters==game.d.encounters,"history committed with photos")
	var names:={}
	game._goto(4)
	for i in game.cfg.album.size():
		game.album_index=i
		game._load_photo()
		await _frames(2)
		var item:Dictionary=game.cfg.album[i]
		check(not names.has(item.file) and FileAccess.file_exists(game._photo_path()),"unique PNG on disk")
		names[item.file]=true
		if item.has("encounter"):
			check(item.story==-1 and game._album_story()==-1 and not game.hits.has("replay"),"social photos cannot replay a random skit")
			check(item.actors==([5,17] if item.encounter=="gold" else [5,7]),"cast metadata retained")
		else:
			check(game._album_story()==2 and game.hits.has("replay"),"old skit replay still available")
	game.cfg.mute=false
	game.d.phase="focus"
	game.stage.encounter.emit("gold",[5,17])
	check(game.chimes.stream==null,"focus suppresses the gold bite")
	game.d.phase="idle"
	game.stage.encounter.emit("gold",[5,17])
	check(game.chimes.stream==game.chimes._buffers.gold and game.chimes.stream!=null,"metal cue on repeated bite")
	check(not game.taking_shot and game.d.coins==15,"repeated encounter has no additional photo or coins")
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
