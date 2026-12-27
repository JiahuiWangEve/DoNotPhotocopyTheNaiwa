extends SceneTree

# Opt-in smoke test for the Windows release helper. The caller must supply
# a new, empty folder so no existing save or desktop flags can be touched.
func _init():
	run.call_deferred()

func run():
	var folder:=OS.get_environment("MILKYFROG_VERIFY").replace("\\","/")
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless" or "--test-roaming" not in OS.get_cmdline_user_args() or not folder.is_absolute_path() or not folder.get_file().begins_with("roam-") or not DirAccess.dir_exists_absolute(folder) or DirAccess.get_files_at(folder).size()>0 or DirAccess.get_directories_at(folder).size()>0:
		quit(2)
		return
	var game=load("res://main.tscn").instantiate()
	game.profile=folder+"/"
	root.add_child(game)
	game.cfg.mute=true
	game.cfg.fullscreen=false
	game._flag()
	game._goto(6)
	game._activate("space3")
	game._activate("behind")
	game._fold()
	var ok:bool=game.icon_watch and game.cfg.behind
	for frame in 180:
		await process_frame
		if not game.stage.roam_icons.is_empty():break
	var count:int=game.stage.roam_icons.size()
	print("Desktop helper ready=",game.desk_ready,", visible icon rectangles=",count)
	ok=ok and game.desk_ready and FileAccess.file_exists(folder.path_join("icons.txt"))
	game._goto(6)
	game._activate("icon_bounce")
	for frame in 60:
		await process_frame
		if not FileAccess.file_exists(folder.path_join("icons.txt")):break
	ok=ok and game.stage.roam_icons.is_empty() and not FileAccess.file_exists(folder.path_join("icons.txt"))
	game._activate("space1")
	print("Native roaming check: ",ok,", restored ",root.size)
	game._finish()
	if not ok:quit(1)
