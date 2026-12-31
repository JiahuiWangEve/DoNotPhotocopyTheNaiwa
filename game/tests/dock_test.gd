extends "res://tests/menu_test.gd"

func _move_dots(delta:Vector2):
	var pos:Vector2=game.hits.drag.get_center()
	var at:Vector2=pos+game.view_offset+delta
	_press(pos,true)
	_check(game.drag_window,"four dots capture, without Shift")
	var e:=InputEventMouseMotion.new()
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.position=at
	root.push_input(e,true)
	_press(at,false)
	await _settle()
	_check(not game.drag_window,"released")
	_check(game.stage.position+game.view_offset==game.windows.cast_origin(),"folded input origin matches rendered row")
	var pet=game.stage._buddies[0]
	var p:Vector2=game.stage.position+pet.center*game.stage.scale
	_check(game._wants_pointer(p) and game._hit(game.hits.nursery.get_center())=="nursery","pet and portrait clickable")

func _run():
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.cfg.mute=true
	game.cfg.windows={"zoom":1.25}
	game.cfg.space=1
	game.cfg.scale=100
	game.cfg.x=1.
	game.cfg.y=1.
	game._fold()
	await _settle()
	game.stage.set_process(false)
	var pet=game.stage._buddies[0]
	var before:Vector2=game.windows.cast_origin()+pet.center
	var item:Vector2=game.stage._prop_boxes[0].position
	await _move_dots(Vector2(-97,-80))
	_check((game.windows.cast_origin()+pet.center).distance_to(before-Vector2(97,80))<1.1,"corner moves group")
	_check(item==game.stage._prop_boxes[0].position,"relative placement preserved")
	await _move_dots(Vector2(-game.windows.strip.position.x,0))
	_check(not game.windows.dock_left,"contact with edge")
	await _move_dots(Vector2(-52,0))
	_check(game.windows.dock_left and game.dock_rect().end.x<game.stage.position.x,"corner moved to left")
	var corner:Rect2=game.windows.dock
	game.cfg.space=0
	game._fold()
	await _settle()
	_check(not game.windows.dock_left,"horizontal starts right")
	var line:Rect2=game.windows.strip
	await _move_dots(Vector2(5,-167))
	_check((line.position-game.windows.strip.position).is_equal_approx(Vector2(0,167)),"walk height only")
	await _move_dots(Vector2(-80,0))
	_check(game.windows.dock_left and game.stage.position.x>game.dock_rect().end.x,"walk left side")
	await _move_dots(Vector2(80,0))
	_check(not game.windows.dock_left,"walk right side")
	var walk:Rect2=game.windows.dock
	game.cfg.space=3
	game._fold()
	await _settle()
	var dock:Rect2=game.windows.dock
	await _move_dots(Vector2(-187,-119))
	_check(game.stage.position==Vector2.ZERO and (game.windows.dock.position-dock.position).is_equal_approx(Vector2(-187,-119)),"free roam")
	var free:Rect2=game.windows.dock
	for mode in [1,0,3]:
		game.cfg.space=mode
		game._fold()
		await _settle()
		_check(game.windows.dock.is_equal_approx({1:corner,0:walk,3:free}[mode]),"return to scene "+str(mode))
	print("Dock checks ",checks," failures ",errors)
	quit(errors)
