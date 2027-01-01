extends SceneTree

# Windows-only opt-in check. No real profile, updater, tray, or desktop hooks.
var game
var failures:=0

func _init():
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless" or not "--verify" in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,why:String):
	if not ok:
		failures+=1
		printerr("FAIL ",why)

func wait_ms(ms:int):
	var end:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end:await process_frame

func run():
	var path:=ProjectSettings.globalize_path("user://min-test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.dir_exists_absolute(path) or DirAccess.make_dir_absolute(path)!=OK:
		quit(2)
		return
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	game.profile=path+"/"
	root.add_child(game)
	game.cfg.space=3
	game.cfg.limit=game.model.MAX_ROAM_CAST
	game.cfg.mute=true
	game.cfg.cast=[]
	for i in game.cfg.limit:
		var id:int=game.model.ACTIVE[i%game.model.ACTIVE.size()]
		game.d.counts[id]=game.cfg.limit
		game.cfg.cast.append(id)
	game._fold()
	game._sync_cast()
	game.stage.social.enabled=true
	game.stage._rng.seed=45
	game.stage._next_story=8.
	var save:=path.path_join("milkyfrog.json")
	game.model._path=save
	game.testing=false
	var cap:=Engine.max_fps
	print("PID ",OS.get_process_id()," count=",game.stage._buddies.size()," size=",root.size)
	await wait_ms(2400)
	for cycle in 3:
		root.mode=Window.MODE_MINIMIZED
		await wait_ms(650)
		check(root.mode==Window.MODE_MINIMIZED and Engine.max_fps<=5,"taskbar minimize")
		var clock:float=game.stage._clock
		var coins:int=game.d.coins
		var jobs:int=game.d.total
		game.d.focus_owned=true
		game.model.start_focus()
		game.d.remaining=1.
		game.d.passive=59.
		game.d.progress=game.model.duration()-1.5
		game.save_time=28.
		for i in (12 if cycle==0 and "--soak" in OS.get_cmdline_user_args() else 1):
			await wait_ms(5000)
			if i==0:check(game.save_time<6.,"periodic save clock reset")
			print("cycle=",cycle," clock=",game.stage._clock," staticMB=",OS.get_static_memory_usage()/1048576," nodes=",get_node_count()," queue=",game._pending_photos.size())
		check(game.stage._clock==clock and game._pending_photos.is_empty(),"no invisible simulation or photos")
		check(game.d.total==jobs+1 and game.d.coins>=coins+1+game.model.REPEAT_COINS,"printing and passive coins")
		check(game.d.rounds==cycle+1 and game.d.phase=="extra" and game.d.remaining>0.,"focus counts overtime after the bell")
		var saved:Dictionary=game.model._read(save)
		print("stored rounds=",saved.get("rounds")," total=",saved.get("total")," save clock=",game.save_time)
		check(saved.get("rounds")==cycle+1 and saved.get("total")==jobs+1,"saved progress")
		root.mode=Window.MODE_WINDOWED
		await wait_ms(1500)
		check(Engine.max_fps==cap and game.stage._clock>clock and game.stage._buddies.size()==game.cfg.limit,"resume")
		print("restored ",cycle," fps cap=",Engine.max_fps," jobs=",game.d.total," rounds=",game.d.rounds)
	game.free()
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
	print("Minimize failures: ",failures)
	quit(int(failures>0))
