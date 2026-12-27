extends SceneTree
# Exercise the native companion without touching either player profile.
var game

func _init():
	run.call_deferred()

func run():
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if folder.is_empty() or DisplayServer.get_name()=="headless" or not folder.get_file().begins_with("layer-"):
		quit(2)
		return
	game=load("res://main.tscn").instantiate()
	game.profile=folder.replace("\\","/")+"/"
	root.add_child(game)
	game.cfg.mute=true
	game.cfg.fullscreen=false
	game._flag()
	game._goto(6)
	if not game.cfg.behind:game._activate("behind")
	game._fold()
	if not game.cfg.behind:quit(3);return
	for frame in 1200:
		await process_frame
		if game.shutting_down:return
		for action in ["collapse","behind"]:
			var path:=folder.path_join(action+".test")
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
				game._activate(action)
	game._finish()
