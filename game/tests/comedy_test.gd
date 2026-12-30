extends "res://tests/social_test.gd"
## Check the comedy cues in both layouts, including two matching props,
## interruption while zoomed, and the return to normal collision masks.
const BITS := [
	["mute",[13,9],-1,1.40],
	["wings",[0,9],-1,1.37],["liquid",[11,11],6,2.69],
	["shadow",[11,15],-1,3.32],["forgery",[7,0],-1,4.18],
	["shell",[17,3,5],-1,4.3],["coffee",[6,0],11,3.14]
]
var view:SubViewport
var sheet:Image
const CELL:=Vector2i(400,214)


func _sample(index:int, column:int) -> void:
	s.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=view.get_texture().get_image()
	_check(img.get_pixel(2,2).r>.85,"viewport failed to draw the background")
	sheet.blit_rect(img,Rect2i(Vector2i.ZERO,CELL),Vector2i(CELL.x*column,CELL.y*index))


func _run_case(index:int,roam:bool,interrupt:bool) -> void:
	var data:Array=BITS[index]
	var kind:String=data[0]
	var prop:int=data[2]
	var members:=_arrange(data[1],roam,[] if prop<0 else [prop,prop])
	s.social._scan=100.
	var base:=860. if roam else 350.
	if prop>=0:
		s._prop_boxes[1]=Rect2(base-64.,(420. if roam else 195.)-128.*.955,128.,128.)
		s._prop_boxes[0]=Rect2(8.,30.,128.,128.)
	for i in members.size():
		var actor=members[i]
		actor.x=base+(i-.5)*(110. if not roam else -110.)
		actor.target=actor.x
		s._pose(actor)
	_check(s.social.start(s,members[0],members[1],true),kind+" refused start")
	if s.social.events.is_empty():return
	var event:Dictionary=s.social.events[0]
	_check(event.kind==kind and event.cast==members,kind+" wrong actors on manual drop")
	if event.kind!=kind:return
	if prop>=0:_check(event.prop_index==1,kind+" chose the distant identical prop")
	var snapshots:=[1.05,data[3],event.shot,4.66]
	var valid:=true
	for i in 245:
		_step()
		for j in range(s._puffs.size()-1,-1,-1):
			var v=s._puffs[j]
			v.t-=DT
			v.p+=v.v*DT
			if v.t<=0.:s._puffs.remove_at(j)
		if s.social.events.is_empty():break
		if interrupt and event.age>=data[3]:
			s.social.cancel(s,members[0])
			break
		for actor in members:
			if not actor.center.is_finite() or not actor.box.has_area() or actor.box.position.y< -3.:valid=false
		if sheet and not roam and not interrupt:
			for col in snapshots.size():
				if event.age>=snapshots[col]:
					snapshots[col]=INF
					await _sample(index,col)
		if not event.snapped or event.get("checked",false):continue
		event.checked=true
		if prop>=0:_check(absf(event.home-base)<1.,kind+" wrong duplicate prop")
		match kind:
			"liquid":
				for cat in members:_check(cat.frame==s._poses.cube_cat and cat.above>10.,"cube cat not airborne")
			"mute":_check(members[0].frame==s._poses.bunny_base,kind+" ears missing")
			"wings":_check(members[1].frame==s._poses.hen_flap and members[1].above>56.,"winged launch")
			"shadow":_check(members[0].frame==s._poses.cat_swat and members[1].above>52.,"shadow not pinned")
			"forgery":_check(members[0].frame==s._poses.poo_frog,"counterfeit too late")
			"shell":_check(members[0].frame==s._tex[7] and s._gap(members[0],members[1])>90.,"shell not shed")
			"coffee":_check(members[0].above>26. and members[0].zoom<.80,"bean not in cup")
	_check(valid,kind+" invalid pose or cropped at top")
	_check(s.social.events.is_empty() and s.social.active.is_empty() and s.social.front.is_empty() and s.social.hidden.is_empty(),kind+" residue")
	if not interrupt:_check(rewards.size()==1 and rewards[0].kind==kind,kind+" incorrect discovery")
	for actor in members:
		_check(actor.collider.has_area() and actor.frame==s._tex[actor.id] and actor.zoom>.92,kind+" did not restore base sprite")


func _run():
	s=load("res://scripts/stage.gd").new()
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		view=SubViewport.new()
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		view.size=CELL
		root.add_child(view)
		var paper:=ColorRect.new()
		paper.size=Vector2(CELL)
		paper.color=Color("fff8e9")
		view.add_child(paper)
		view.add_child(s)
		s.position=Vector2(-150.,6.)
		sheet=Image.create(CELL.x*4,CELL.y*BITS.size(),false,Image.FORMAT_RGBA8)
	else:root.add_child(s)
	s.set_process(false)
	var atlas=load("res://scripts/atlas.gd").new()
	atlas.setup()
	s.expressions=atlas.expressions
	s.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	s.silent=true
	s.encounter.connect(_on_encounter)
	await process_frame
	for i in BITS.size():
		for roam in [false,true]:
			await _run_case(i,roam,false)
			await _run_case(i,roam,true)
	if sheet:_check(sheet.save_png(folder.path_join("comedy-proof.png"))==OK,"could not save proof")
	print("COMEDY TEST: ",BITS.size()," stories, 2 layouts, ",BITS.size()*2," cancellations, failures: ",failures)
	quit(1 if failures else 0)
