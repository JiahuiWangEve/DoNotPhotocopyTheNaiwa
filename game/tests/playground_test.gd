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

func _key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
	await _settle()

func _shift_press(point:Vector2):
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.shift_pressed=true
	root.push_input(e,true)

func _motion(point:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=point
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func _decorate(canvas:Vector2):
	var stage=game.stage
	var layout:Dictionary=game.cfg.playground_layout
	_check(stage._furniture.is_empty() and stage._prop_boxes.is_empty(),"start with a blank playground")
	await _click("play_open")
	_check(game.play_shelf and game.hits.has("play_prop8") and not game.hits.has("play_prop4"),"only owned thumbnails")
	if not game.hits.has("play_prop8"):return
	var destination:=canvas*Vector2(.24,.47)
	_press(game.hits.play_prop8.get_center(),true)
	_motion(destination)
	_check(game.play_item==8 and stage._held==null and stage.drag_prop_index<0,"new piece blocks pet grabs")
	_press(destination,false)
	await _settle()
	_check(layout.placed==[8] and stage._furniture==[8],"drag thumbnail to place")
	if stage._prop_boxes.is_empty():return
	_check(stage._prop_boxes[0].get_center().distance_to(destination)<1.,"drop under pointer")
	_shift_press(destination)
	_press(destination,false)
	_check(stage._pressed_prop==0 and stage._buddies.any(func(b):return b.prop==8),"click sends a pet")
	_shift_press(destination)
	_motion(canvas)
	_press(canvas,false)
	var moved:Vector2=stage._prop_boxes[0].get_center()
	_check(moved.x>canvas.x-75. and moved.y>canvas.y-75.,"no invisible dock at bottom right")
	_shift_press(moved)
	_motion(destination)
	_press(destination,false)
	await _click("play_prop8")
	_press(destination,true)
	_press(destination,false)
	await _settle()
	_check(stage._furniture==[8,8] and layout.positions.has("8:1"),"click then place a twin")
	if stage._prop_boxes.size()!=2:return
	_check(not stage._prop_boxes[0].intersects(stage._prop_boxes[1]),"snap away from another prop")
	await _click("play_prop8",MOUSE_BUTTON_RIGHT)
	_check(stage._furniture==[8] and not layout.positions.has("8:1") and stage._prop_boxes[0].get_center().distance_to(destination)<1.,"return last copy without shifting first")
	await _click("play_prop1")
	await _key(KEY_ESCAPE)
	_check(game.playground and game.play_shelf and game.play_item<0 and layout.placed==[8],"cancel preview")
	for row in [[7,.50,.74],[1,.76,.47],[0,.28,.84],[6,.72,.84],[10,.10,.70],[2,.88,.68],[5,.50,.36]]:
		var point:=canvas*Vector2(row[1],row[2])
		_press(game.hits["play_prop%d"%row[0]].get_center(),true)
		_motion(point)
		_press(point,false)
		await _settle()
		if stage._furniture.size()==4:_snapshot("Decorate")
	_check(stage._furniture.size()==8 and game.d.coins==11,"full without repurchasing")
	await _click("play_prop8")
	_check(game.play_item<0 and stage._furniture.size()==8 and stage._furniture[0]==8,"full room preserves existing pieces")
	await _click("play_close")
	_check(not game.play_shelf and not game.stage.ui_block.has_area(),"close toolbar")
	await _key(KEY_B)
	_check(game.play_shelf,"shortcut opens shelf")
	await _key(KEY_B)
	_check(not game.play_shelf,"shortcut hides shelf")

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
	game.cfg.scale=250
	game.d.owned=[8,7,0,1,2,5,6,10,11]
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
	_check(not game.d.playground_owned,"new account")
	await _click("shop_tools")
	_check(game.hits.has_all(["tool_focus","tool_album"]) and not game.hits.has("tool_playground"),"tools only offers the timer and album")
	game._activate("tool_playground")
	_check(not game.playground and not game.d.playground_owned,"playground cannot open from tools")
	await _click("shop_scenes")
	_check(game.shop_tab==game.Shop.SCENES and game.hits.has("tool_playground"),"playground belongs to scenes")
	await _click("tool_playground")
	_check(not game.playground and not game.d.playground_owned and game.d.coins==cost-1,"short on coins")
	game.d.coins=cost+11
	game.note_time=0.
	game.queue_redraw()
	await _settle()
	_snapshot("Scenes")
	var stage=game.stage
	var desktop:=_desktop()
	var window:=Rect2i(root.position,root.size)
	for escape in [true,false]:
		if not escape:
			await _click("cap_play-")
			_check(game.cfg.play_limit==7 and game.cfg.limit==8,"adjust playground independently")
		await _click("tool_playground")
		await _settle()
		_check(game.d.playground_owned and game.d.coins==11,"one-time purchase")
		_check(game.playground,"shop opens the playground")
		if not game.playground:break
		_check(game.stage._roam and game.stage._buddies.size()==(8 if escape else 7),"playground uses saved cap")
		if escape:await _decorate(Vector2(root.content_scale_size))
		else:_check(game.stage._furniture==[8,7,1,0,6,10,2,5],"independent layout on next visit")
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
		_check(restored.data.ui.play_limit==game.cfg.play_limit,"playground capacity survives reload")
		_check(restored.data.ui.space==game.cfg.space and restored.data.placed==desktop.back(),"no temporary layout in save")
		_check(restored.data.ui.furniture_positions==game.cfg.furniture_positions,"saved furniture positions")
		_check(restored.data.ui.playground_layout.placed==game.stage._furniture and restored.data.ui.playground_layout.positions.size()==8,"saved furniture in playground")
		var at:Array=restored.data.ui.playground_layout.positions.get("8",[])
		# JSON rounds fractional coordinates. Compare in screen space.
		_check(at.size()==2 and (Vector2(at[0],at[1])*canvas).distance_to(canvas*Vector2(.24,.47))<.1,"stored relative placement")
		_check(not game.stage._prop_boxes.is_empty() and game.stage._prop_boxes[0].get_center().distance_to(canvas*Vector2(.24,.47))<.1,"reopened in the original spot")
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
			await _settle()
			await _click("shop_scenes")
	# Switch the independent playground cap without granting extra desktop slots.
	game.cfg.play_limit=30
	game._activate("cap_play+",true)
	_check(game.cfg.play_limit==35,"previous maximum is adjustable")
	game.cfg.play_limit=99
	await _settle()
	await _click("cap_play+")
	game._activate("cap_play+",true)
	_check(game.cfg.play_limit==100 and game.cfg.limit==8,"playground cap, independent of desktop")
	game.cfg.cast=[]
	for i in 100:
		game.cfg.cast.append(0)
	game.d.counts[0]=100
	game._sync_cast()
	await _click("tool_playground")
	await _settle()
	_check(game.playground and game.stage._buddies.size()==100,"100 members enter playground")
	_check(game.model.save(),"save 100")
	var saved=load("res://scripts/model.gd").new()
	saved.setup(save)
	_check(saved.data.ui.play_limit==100 and saved.data.ui.cast.size()==100,"restore 100")
	await _exit_play(true)
	_check(game.stage._buddies.size()==8 and game.cfg.cast.size()==100,"desktop keeps its own cap")
	game.queue_free()
	await process_frame
	for suffix in ["",".new",".bak"]:
		if FileAccess.file_exists(save+suffix):DirAccess.remove_absolute(save+suffix)
	DirAccess.remove_absolute(path)
	print("Playground checks: ",checks,", failures: ",errors)
	quit(1 if errors else 0)
