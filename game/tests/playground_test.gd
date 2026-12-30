extends "res://tests/menu_test.gd"
## Use the menu harness's --verify graphics guard and real viewport input.
## Keep the live profile, desktop helper and Windows startup settings out.

func _snapshot(name:String) -> void:
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if folder.is_empty():return
	var file:=folder.path_join("Milkyfrog-"+name+".png")
	_check(root.get_texture().get_image().save_png(file)==OK,"write "+name)

func _desktop() -> Array:
	var ui=game.cfg
	return [ui.space,ui.limit,ui.limits,ui.x,ui.y,ui.scale,ui.screen,ui.behind,ui.hide_ui,
		ui.cast,ui.cast_traits,ui.furniture_positions,ui.furniture_layouts,game.d.placed].duplicate(true)

func _exit_play(escape:bool) -> void:
	for pressed in [true,false]:
		if escape:
			var key:=InputEventKey.new()
			key.keycode=KEY_ESCAPE
			key.pressed=pressed
			root.push_input(key,true)
		else:
			var event:=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_RIGHT
			event.position=Vector2(3,3)
			event.pressed=pressed
			root.push_input(event,true)
	await _settle()
	await _settle()
	_check(not game.playground,"exit via "+("Escape" if escape else "right click"))

func _run() -> void:
	var path:=ProjectSettings.globalize_path("res://tests/play-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	if DirAccess.dir_exists_absolute(path) or DirAccess.make_dir_absolute(path)!=OK:
		quit(2)
		return
	var save:=path.path_join("milkyfrog.json")
	game=load("res://main.tscn").instantiate()
	game.profile=path+"/"
	game.set_meta("external_test",true)
	root.add_child(game)
	game.model._path=save
	game.cfg.mute=true
	game.cfg.hide_ui=true
	game.cfg.behind=true
	game.cfg.x=.21
	game.cfg.y=.13
	game.cfg.furniture_positions["8"]=.32
	game.d.placed=[8,8]
	game.cfg.furniture_positions["8:1"]=.70
	game.cfg.cast=[0,9,13,11,7,5,6,1]
	game.cfg.limit=game.cfg.cast.size()
	game.cfg.limits[str(game.cfg.space)]=game.cfg.limit
	for id in game.cfg.cast:game.d.counts[id]=1
	game._sync_cast()
	game._goto(3)
	game.note_time=0.
	var cost:int=game.model.PLAYGROUND_COST
	game.d.coins=cost-1
	await _settle()
	_check(game.testing and game.tray_pid<=0,"isolated profile")
	_check(game.shop_tab==game.Shop.TOOLS and not game.d.playground_owned,"new account")
	await _click("tool_playground")
	_check(not game.playground and not game.d.playground_owned and game.d.coins==cost-1,"short on coins")
	game.d.coins=cost+11
	game.note_time=0.
	game.queue_redraw()
	await _settle()
	_snapshot("Tools")
	var stage=game.stage
	var desktop:=_desktop()
	var window:=Rect2i(root.position,root.size)
	for escape in [true,false]:
		await _click("tool_playground")
		await _settle()
		_check(game.d.playground_owned and game.d.coins==11,"one-time purchase")
		_check(game.playground,"shop opens the playground")
		if not game.playground:break
		_check(game.stage._roam and game.stage._buddies.size()==game.cfg.cast.size(),"free movement")
		_check(game.stage._furniture.is_empty() and game.stage._prop_boxes.is_empty(),"no furniture in playground")
		_check(not game.stage.nursery_box.has_area() and not game.stage.dock_block.has_area(),"no invisible dock hit target")
		_check(root.size==DisplayServer.screen_get_size(game.cfg.screen),"full monitor")
		var canvas:=Vector2(root.content_scale_size)
		for p in [Vector2(2,2),canvas*.5,canvas-Vector2(2,2)]:
			game._update_pointer(p)
			_check(game._wants_pointer(p) and not root.get_flag(Window.FLAG_MOUSE_PASSTHROUGH),"capture "+str(p))
		_check(_desktop()==desktop and game.model.save(),"save without changing the desktop")
		var restored=load("res://scripts/model.gd").new()
		restored.setup(save)
		_check(restored.data.playground_owned and restored.data.coins==11,"ownership survives reload")
		_check(restored.data.ui.space==game.cfg.space and restored.data.placed==desktop.back(),"no temporary layout in save")
		_check(restored.data.ui.furniture_positions==game.cfg.furniture_positions,"saved furniture positions")
		if escape:
			_snapshot("Playground")
			var pet=game.stage._buddies[0]
			_press(pet.collider.get_center()+game.stage.position,true)
			_check(game.stage._held==pet,"interactive character")
		await _exit_play(escape)
		if escape:_press(Vector2(2,2),false)
		_check(_desktop()==desktop and game.stage==stage and game.stage._held==null,"desktop restored")
		_check(game.stage._furniture==game.d.placed,"furniture restored")
		_check(root.mode==Window.MODE_WINDOWED and Rect2i(root.position,root.size)==window,"window restored")
		game._update_pointer(Vector2(1,1))
		_check(root.get_flag(Window.FLAG_MOUSE_PASSTHROUGH),"desktop transparency restored")
		if not game.hits.has("tool_playground"):
			game._goto(3)
			game.shop_tab=game.Shop.TOOLS
			await _settle()
	game.queue_free()
	await process_frame
	for suffix in ["",".new",".bak"]:
		if FileAccess.file_exists(save+suffix):DirAccess.remove_absolute(save+suffix)
	DirAccess.remove_absolute(path)
	print("Playground checks: ",checks,", failures: ",errors)
	quit(1 if errors else 0)
