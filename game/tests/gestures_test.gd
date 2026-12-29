extends "res://tests/social_test.gd"
## Drive actual pointer presses and releases, not just scripted start calls.
const Model=preload("res://scripts/model.gd")
var shot:SubViewport
var saved:={}
var checked:=0

func _capture(kind:String,_ids:Array) -> void:
	if DisplayServer.get_name()=="headless" or shot!=null or kind in saved:return
	if kind not in ["fetch","flop","pluck","brake","cursor","poweroff"]:return
	if kind=="fetch" and (_ids[1]!=6 or not s.social.events[0].swap):return
	shot=s.photo_frame(kind)
	_check(shot!=null,kind+" photo")
	if shot:
		root.add_child(shot)
		saved[kind]=true

func _inspect(kind:String):
	if not shot:return
	await RenderingServer.frame_post_draw
	var pic:=shot.get_texture().get_image()
	var bounds:=pic.get_used_rect()
	_check(bounds.has_area() and Rect2i(Vector2i.ZERO,pic.get_size()).encloses(bounds.grow(2)),kind+" clipped or empty")
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if folder!="" and bounds.has_area():
		_check(pic.get_region(bounds.grow(8).intersection(Rect2i(Vector2i.ZERO,pic.get_size()))).save_png(folder.path_join("Milkyfrog-"+kind+".png"))==OK,kind+" preview")
	shot.queue_free()
	shot=null

func _place(ids:Array,roam:bool) -> Array:
	var pets:=_arrange(ids,roam)
	s.social._scan=999.
	for i in pets.size():
		var b=pets[i]
		b.x=181.+i*141.
		b.previous_x=b.x
		b.target=b.x
		s._pose(b)
	return pets

func _input_at(point:Vector2,pressed:bool):
	var event:=InputEventMouseButton.new()
	event.position=s.get_global_transform_with_canvas()*point
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	s._input(event)

func _grab(b):
	var point:Vector2=b.collider.get_center()
	if s._actor_at(point)!=b:
		for y in range(int(b.collider.position.y),int(b.collider.end.y),2):
			for x in range(int(b.collider.position.x),int(b.collider.end.x),2):
				if s._actor_at(Vector2(x,y))==b:
					point=Vector2(x,y)
					break
			if s._actor_at(point)==b:break
	_input_at(point,true)
	_check(s._held==b,"real hit on "+str(b.id))
	return point

func _move(point:Vector2):
	var motion:=InputEventMouseMotion.new()
	motion.position=s.get_global_transform_with_canvas()*point
	s._input(motion)

func _finish(kind:String):
	for n in 420:
		if shot!=null:await _inspect(kind)
		if s.social.events.is_empty():break
		_step()
		for i in range(s._puffs.size()-1,-1,-1):
			var puff=s._puffs[i]
			puff.t-=DT
			if puff.t<=0.:s._puffs.remove_at(i)
			else:
				puff.v.y+=238.*DT
				puff.p+=puff.v*DT
	_check(s.social.events.is_empty() and s.social.front.is_empty() and s.social.active.is_empty() and s.social.hidden.is_empty(),kind+" cleaned up")
	_check(rewards.size()==1 and rewards[0].kind==kind,kind+" photo: "+str(rewards))
	checked+=1

func _throw(id:int,roam:bool,roll:float):
	var actors:=_place([5,id],roam)
	var b=actors[1]
	var start:Vector2=_grab(b)
	var p:=start+Vector2(202.,-86. if roam else -22.)
	_move(p)
	s._thrown=Vector2(499.,120.)
	_input_at(p,false)
	if not s.social.active.has(b):
		_check(false,"no fetch "+str(id))
		return
	var e:Dictionary=s.social.active[b]
	_check(e.kind=="fetch" and b.vx>200. and b.motion>0.,"preserve throw")
	e.roll=roll
	await _finish("fetch")
	_check(e.has("returned") and e.swap==(roll>=.75),"return "+str(id))
	if e.has("carrier") and roll<.95:_check(s.social.Gestures._point(s,e.carrier).distance_to(e.home)<50.,"return to player "+str(id))
	_check(actors.size()==s._buddies.size() and b.id==id and b.collider.has_area(),"kept original "+str(id))

func _scenes(roam:bool):
	var actors:=_place([9,2],roam)
	s.social.start(s,actors[0],actors[1])
	for i in 47:_step()
	var pos:Vector2=_grab(actors[0])
	_move(pos+Vector2(34,-34))
	for i in 8:_step()
	_move(pos+Vector2(136,-58))
	for i in 3:_step()
	s._thrown=Vector2.ZERO
	_input_at(pos+Vector2(136,-58),false)
	await _finish("pluck")

	actors=_place([11,6],roam)
	actors[1].x=274.
	actors[1].target=274.
	s._pose(actors[1])
	_check(s._start_idle(actors[0]),"spin")
	for i in 16:_step()
	pos=_grab(actors[0])
	_input_at(pos,false)
	await _finish("brake")
	_check(absf(actors[1].x-274.)>35.,"spin knocked a bean away")

	actors=_place([14,15],roam)
	s.social.start(s,actors[0],actors[1])
	for i in 51:_step()
	pos=_grab(actors[0])
	_input_at(pos,false)
	await _finish("poweroff")

	actors=_place([3,11],roam)
	pos=actors[0].center+Vector2(-8.,0.)
	for i in 42:
		s.social.hand.pointer_step(s,pos,DT)
		_step()
	s.social.hand.pointer_step(s,pos+Vector2(43.,-25.),.04)
	await _finish("cursor")

	actors=_place([9,1],roam)
	pos=_grab(actors[0])
	_move(pos+Vector2(40.,0.))
	for i in 17:_step()
	_move(pos+Vector2(253.,0.))
	var old_x:float=actors[1].x
	for i in 36:
		_step()
		if shot:await _inspect("flop")
	_check(actors[1].x>old_x+30.,"crawls to new path")
	s._thrown=Vector2.ZERO
	_input_at(pos+Vector2(253.,0.),false)
	await _finish("flop")

	actors=_place([18,6,6,6],roam)
	s.social.begin(s,"think",actors.duplicate(),true)
	for i in 78:_step()
	pos=_grab(actors[2])
	_move(pos+Vector2(185.,0.))
	s._thrown=Vector2.ZERO
	_input_at(pos+Vector2(185.,0.),false)
	await _finish("missing")
	_check(rewards.size()==1 and rewards[0].ids==[18,6,6],"remaining actors")

	actors=_place([18,6,6,6,11],roam)
	s.social.begin(s,"think",actors.slice(0,4),true)
	for i in 73:_step()
	pos=_grab(actors[-1])
	pos=actors[0].collider.get_center()
	_move(pos)
	s._thrown=Vector2.ZERO
	_input_at(pos,false)
	for i in 68:_step()
	_check(actors[0].mood.mode=="lazy" and actors[0].message=="已停止思考","cat hit stops thought, roam=%s mode=%s text=%s"%[roam,actors[0].mood.mode,actors[0].message])
	await _finish("stop")

func _run():
	s=load("res://scripts/stage.gd").new()
	root.add_child(s)
	s.set_process(false)
	var atlas=load("res://scripts/atlas.gd").new()
	atlas.setup()
	s.expressions=atlas.expressions
	s.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	s.silent=true
	s.encounter.connect(_on_encounter)
	s.encounter.connect(_capture)
	await process_frame
	for roam in [false,true]:
		for id in Model.ACTIVE:
			for roll in [.34,.81,.98]:await _throw(id,roam,roll)
		await _scenes(roam)
		var pets:=_place([5,5],roam)
		var pos:Vector2=_grab(pets[1])
		_move(pos+Vector2(173.,0.))
		_input_at(pos+Vector2(173.,0.),false)
		_step()
		s.social.cancel(s,pets[0])
		_check(s.social.active.is_empty() and s._buddies.size()==2,"interrupt fetch")
	print("GESTURE TEST: ",checked," performances, ",saved.size()," photos, ",failures," failures")
	quit(1 if failures else 0)
