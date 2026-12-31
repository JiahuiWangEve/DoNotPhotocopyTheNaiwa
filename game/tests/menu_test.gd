extends SceneTree

# Run with -- --verify so that the main scene uses an in-memory game.
var game
var checks:=0
var errors:=0

func _init() -> void:
	if "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	_run.call_deferred()

func _check(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		printerr("Menu check failed: ",why)
		errors+=1

func _settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func _click(id:String,button:=MOUSE_BUTTON_LEFT) -> void:
	if not game.hits.has(id):
		_check(false,"missing "+id)
		return
	var p:Vector2=game.hits[id].get_center()
	_check(game._hit(p)==id,"hit "+id)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.position=p
		e.pressed=down
		root.push_input(e,true)
	await _settle()

func _spot() -> Vector2:
	return Vector2(root.position)+game.stage.position*Vector2(root.size)/Vector2(root.content_scale_size)

func _press(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)

func _check_drag(key:String,dir:int):
	var p:Vector2=game.hits[key].get_center()
	if key=="title":p=game.hits[key].position+Vector2(50,20)
	var original:Vector2i=root.position
	_press(p,true)
	_check(game.drag_window,"window drag begins "+key)
	game.drag_point.y-=dir*23
	for n in 4:
		var b=game.stage._buddies[0]
		b.x=game.stage._fit_x(b,game.stage._right*(.2+n*.19))
		b.target=b.x
		game.stage._pose(b)
		await _settle()
		for frac in [.12,.56,.83]:
			var pt:Vector2=game.stage.position+Vector2(frac*game.desk_width,60)
			_check(game._wants_pointer(pt) and root.mouse_passthrough_polygon.is_empty(),"unclipped during "+key+" frame "+str(n)+" drag "+str(game.drag_window))
	game.drag_point=DisplayServer.mouse_get_position()
	await _settle()
	_press(p,false)
	await _settle()
	_check(not game.drag_window and original==root.position,"window drag released "+key)
	var gap:Vector2=Vector2(root.content_scale_size.x-150,10)
	game._update_pointer(gap)
	_check(root.get_flag(Window.FLAG_MOUSE_PASSTHROUGH),"empty pixels pass through after "+key)
	game._update_pointer(game.dock_rect().get_center())
	_check(not root.get_flag(Window.FLAG_MOUSE_PASSTHROUGH),"dock accepts input after "+key)
	game._update_pointer()

func _check_parent_drop():
	var b=game.stage._buddies[0]
	var from:Vector2=b.center-Vector2(0,b.size.y*.4)
	var dest:Vector2=game.hits.nursery.get_center()
	_check(game.stage.nursery_box.has_point(dest-game.stage.position),"avatar and nursery drop coincide")
	_press(from+game.stage.position,true)
	_check(game._wants_pointer(Vector2.ZERO),"keep mouse capture away from dragged pet")
	var motion:=InputEventMouseMotion.new()
	motion.position=dest
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	_check(game.stage._dragging and root.mouse_passthrough_polygon.is_empty(),"drag keeps the canvas unclipped")
	_press(dest,false)
	await _settle()
	_check(game.show_panel and game.page==0 and game.d.source==b.id,"avatar accepted a parent")

func _check_hide_label() -> void:
	game.set_process(false)
	var row:Rect2=game.hits.hide_ui
	var scale:=Vector2(root.size)/Vector2(root.content_scale_size)
	var area:=Rect2i((row.position+Vector2(46,2))*scale,(row.size-Vector2(46,4))*scale)
	for lang in ["en","zh"]:
		game.d.lang=lang
		game.hover=""
		game.queue_redraw()
		await _settle()
		var normal:=root.get_texture().get_image().get_region(area).get_data()
		game.hover="hide_ui"
		game.queue_redraw()
		await _settle()
		var hot:=root.get_texture().get_image().get_region(area).get_data()
		_check(normal==hot,"hide UI text stays fixed on hover "+lang)
	game.set_process(true)

func _check_hidden_furniture() -> void:
	var stage=game.stage
	var mode:=str(game.cfg.space)
	await _click("collapse")
	_check(game.hits.is_empty() and not stage.nursery_box.has_area() and not stage.dock_block.has_area(),"hidden dock has no hit targets "+mode)
	_check(stage._furniture==[8] and game.d.placed==[8],"fold keeps the plant "+mode)
	game._sync_cast()
	await _settle()
	_check(stage._prop_boxes.size()==1 and stage._furniture==[8],"cast refresh keeps the plant "+mode)
	if stage._prop_boxes.is_empty():
		game._goto(6)
		await _settle()
		return
	var plant:Rect2=stage._prop_rect(0)
	var b=stage._buddies[0]
	b.x=stage._right*(.85 if plant.get_center().x<stage._right*.5 else .15)
	stage._pose(b)
	stage.queue_redraw()
	await _settle()
	var gap:Vector2=stage.position+plant.position+plant.size*Vector2(.13,.87)
	var pot:Vector2=stage.position+plant.position+plant.size*Vector2(.5,.8)
	_check(not game._wants_pointer(gap),"transparent plant corner passes through "+mode)
	_check(game._wants_pointer(pot),"visible pot accepts a click "+mode)
	var pixel:=Vector2i(pot*Vector2(root.size)/Vector2(root.content_scale_size))
	_check(root.get_texture().get_image().get_pixelv(pixel).a>.8,"pot rendered with dock hidden "+mode)
	_press(pot,true)
	_press(pot,false)
	_check(stage._visitor_slot(b)==0,"plant click summons the pet "+mode)
	_press(pot,true)
	var motion:=InputEventMouseMotion.new()
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	motion.position=pot+Vector2(48 if plant.get_center().x<stage._right*.5 else -48,-36 if stage._roam else 0)
	root.push_input(motion,true)
	_check(stage.drag_prop_active and game._wants_pointer(gap),"plant drag keeps capture "+mode)
	_press(motion.position,false)
	var moved:Rect2=stage._prop_rect(0)
	_check(stage.drag_prop_index<0 and absf(moved.position.x-plant.position.x)>40. and game.cfg.furniture_positions.has("8"),"plant drag saved "+mode)
	var mouse:=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_RIGHT
	mouse.position=stage.position+b.collider.get_center()
	_check(game._wants_pointer(mouse.position),"pet remains interactive "+mode)
	for down in [true,false]:
		mouse.pressed=down
		root.push_input(mouse,true)
	await _settle()
	_check(game.show_panel and game.hits.has("hide_ui") and stage._furniture==[8],"right click restores menu with plant "+mode)

func _run() -> void:
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.cfg.mute=true
	game.d.coins=game.model.FOCUS_COST+game.model.ALBUM_COST
	_check(game.model.unlock("album") and game.model.unlock("focus"),"tools unlocked")
	game.d.coins=game.model.space_price(0)+game.model.space_price(3)
	_check(game.model.unlock_space(0) and game.model.unlock_space(3),"desktop scenes unlocked")
	game.note_time=0
	var out:=OS.get_environment("MILKYFROG_VERIFY")
	game.cfg.space=1
	game.cfg.x=1.
	game.cfg.y=1.
	game.cfg.scale=100
	game.model.set_pair(9,9)
	game.d.progress=game.model.duration()*.65
	game._fold()
	await _settle()
	_check(not game.hits.has("watch") and game.dock_rect().size==Vector2(92,104)*game.windows.dock_zoom,"compact B even with tools")
	if not out.is_empty():root.get_texture().get_image().save_png(out.path_join("Milkyfrog-Idle.png"))
	await _check_drag("drag",-1)
	await _check_parent_drop()
	await _check_drag("title",-1)
	await _click("pg1")
	await _click("start")
	game.note_time=0.
	await _click("pause")
	_check(game.d.paused and game.hits.has("watch"),"paused timer visible")
	_check(game.atlas.tomato_paused!=null and game.atlas.tomato_paused!=game.atlas.tomato,"paused artwork loaded")
	if not out.is_empty():root.get_texture().get_image().save_png(out.path_join("Milkyfrog-Paused.png"))
	await _click("focus_tomato")
	_check(not game.d.paused and game.page==1,"large tomato resumes")
	await _click("skip")
	_check(game.d.phase=="short" and game.hits.has("watch"),"break visible")
	await _click("watch_toggle")
	_check(game.d.paused and game.d.phase=="short","break can pause from the dock")
	await _click("stop")
	_check(not game.hits.has("watch") and not game.hits.has("watch_toggle") and not game.hits.has("focus_tomato"),"stopped timer compact")
	await _click("start")
	game.model.tick(396)
	game.note_time=0
	game._fold()
	await _settle()
	_check(game.hits.has("watch") and game.dock_rect().size==Vector2(92,136)*game.windows.dock_zoom,"expanded B")
	if not out.is_empty():root.get_texture().get_image().save_png(out.path_join("Milkyfrog-Timing.png"))
	for placement in [Vector2(0.,0.),Vector2(1.,1.)]:
		for mode in [1,3,0]:
			game.cfg.windows.clear()
			game.cfg.x=placement.x
			game.cfg.y=placement.y
			game.cfg.space=mode
			game.cfg.scale=100
			game._fold()
			await _settle()
			var folded:=_spot()
			_check(not game.hits.watch.intersects(game.hits.watch_toggle),"separate dock buttons")
			var seconds:float=game.d.remaining
			await _click("watch_toggle")
			game.model.tick(4.)
			_check(not game.show_panel and game.d.paused and game.d.remaining==seconds,"pause without expanding")
			await _click("watch_toggle")
			_check(not game.show_panel and not game.d.paused,"resume without expanding")
			var expected:Vector2i=game._layout_metrics(Vector2i(game.windows.area),game.cfg.scale,mode,false).pixels
			var actual:Vector2=game.stage.scale*Vector2(game.desk_width,game.stage._height)
			_check(Vector2(expected).distance_to(actual)<=1.01,"stage size after layout change")
			await _click("watch")
			_check(game.quick.opened and not game.show_panel,"time opens quick controls")
			await _click("quick_close")
			game._goto(1)
			await _settle()
			var opened:=_spot()
			_check(game.show_panel and game.page==1 and not game.d.paused,"time opens focus without toggling")
			if mode==3:
				_check(game.stage.position==Vector2.ZERO,"roaming origin")
				_check(game.hits.has("drag"),"movable roaming toolbar")
			else:
				_check((game.windows.panel.get_center().y>game.dock_rect().get_center().y)==(placement.y==0.),"direction")
			_check(game.dock_rect().grow(.02).encloses(game.hits.watch) and game.dock_rect().grow(.02).encloses(game.hits.nursery),"timer follows strip")
			_check(absf(game.hits.collapse.get_center().y-game.panel_y-45.*game.panel_zoom)<.6,"panel target")
			_check(opened.distance_to(folded)<=1.5 or game.actual_scale!=game.folded_scale,"same screen position %d %s %s %s %s"%[mode,placement,folded,opened,game.work_area])
			var frame:=root.get_texture().get_image()
			var ratio:=Vector2(root.size)/Vector2(root.content_scale_size)
			for key in ["collapse","watch","pg1"]:
				var p:=Vector2i(game.hits[key].get_center()*ratio)
				_check(frame.get_pixelv(p).a>0.85,"control drawn: "+key)
			if mode==1 and not out.is_empty():
				frame.save_png(out.path_join("Menu-Down.png" if placement.y==0. else "Menu-Up.png"))
			await _click("pg2")
			await _click("watch_toggle")
			_check(game.show_panel and game.page==2 and game.d.paused,"pause keeps the gallery")
			await _click("watch_toggle")
			_check(opened.distance_to(_spot())<=1.,"tab change")
			await _click("pet0",MOUSE_BUTTON_RIGHT)
			_check(game.show_panel and game.page==2,"gallery RMB")
			await _click("shot")
			await _settle()
			_check(not game.taking_shot,"stage photo")
			await _click("collapse")
			_check(not game.show_panel and _spot().distance_to(folded)<=1.,"restored after folding")
	await _click("toggle")
	await _click("pg3")
	await _click("shop_scenes")
	await _click("space3")
	await _click("pg6")
	_check(game.cfg.space==3 and game.hits.has("behind"),"roaming still offers the desktop layer")
	_check(not game.hits.has("icon_bounce") and not game.cfg.has("icon_bounce"),"no desktop icon toggle or preference")
	await _check_hide_label()
	await _click("hide_ui")
	var stage=game.stage
	stage.set_process(false)
	game.cfg.cast=[9]
	game.cfg.cast_traits=[0]
	game._sync_cast()
	for mode in [1,0,3]:
		await _click("pg3")
		await _click("shop_scenes")
		await _click("space%d"%mode)
		await _click("pg6")
		await _check_hidden_furniture()
	game._fold()
	stage.sync_cast([],[])
	stage.sync_cast(game.model.ACTIVE,[])
	_check(stage._buddies.size()==game.model.ACTIVE.size(),"full family on one canvas")
	for pet in stage._buddies:
		for angle in [0.,.86,2.1]:
			pet.roll=angle
			stage._pose(pet)
			var point:Vector2=pet.collider.get_center()
			if stage._actor_at(point)!=pet:
				for f in [.25,.35,.65,.75]:
					point.y=pet.collider.position.y+pet.collider.size.y*f
					if stage._actor_at(point)==pet:break
			game._update_pointer(point)
			_check(stage._actor_at(point)==pet and not root.get_flag(Window.FLAG_MOUSE_PASSTHROUGH),"opaque pet %d, roll %.2f"%[pet.id,angle])
			game._update_pointer(Vector2(2,2))
			_check(root.get_flag(Window.FLAG_MOUSE_PASSTHROUGH) and root.mouse_passthrough_polygon.is_empty(),"transparent desktop, no clipping %d"%pet.id)
	print("Milkyfrog menu checks: %d, failures: %d"%[checks,errors])
	quit(errors)
