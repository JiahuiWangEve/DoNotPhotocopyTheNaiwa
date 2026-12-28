extends SceneTree
# Isolated rendering and placement verification. Does not read the normal save.
var atlas=load("res://scripts/atlas.gd").new()
var output:=OS.get_environment("MILKYFROG_VERIFY")
var s
var errors:=0
var zone:SubViewport
var bg:ColorRect

func _init():
	_go.call_deferred()

func _test(ok:bool,msg:String):
	if not ok:
		printerr(msg)
		errors+=1

func _render()->Image:
	s.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return zone.get_texture().get_image()

func _save(img:Image,name:String):
	if not output.is_empty():img.save_png(output.path_join(name+".png"))

func _go():
	atlas.setup()
	zone=SubViewport.new()
	zone.size=Vector2i(1050,200)
	zone.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(zone)
	bg=ColorRect.new()
	bg.color=Color("64574e")
	bg.size=zone.size
	zone.add_child(bg)
	s=load("res://scripts/stage.gd").new()
	zone.add_child(s)
	s.set_process(false)
	s.silent=true
	s.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	s.expressions=atlas.expressions
	s.configure(1174,200,"zh",false,false,0,0.65)
	s.sync_cast([0,1,6,16],[7])
	await process_frame
	var a=s._buddies[0]
	var guest=s._buddies[1]
	var desk:Rect2=s._prop_rect(0)
	for i in 4:
		var b=s._buddies[i]
		b.x=[410.0,606.0,726.0,814.0][i]
		b.direction=-1
		b.wait=80
		b.target=b.x
		s._pose(b)
		if i>0:_test(b.size.y<s._buddies[i-1].size.y-12,"shrink chain")
	var blank:=await _render()
	var sample:=Image.create(1050,600,false,Image.FORMAT_RGBA8)
	sample.blit_rect(blank,Rect2i(0,0,1050,200),Vector2i.ZERO)
	var target:float=s._work_x(guest,0)
	var below:=Rect2i(int(target-guest.size.x*0.42),int(s._ground-16),int(guest.size.x*0.84),14)
	var reference:=blank.get_region(below).get_data()
	guest.x=target
	guest.prop=7
	guest.target=guest.x
	guest.use_time=15
	s._pose(guest)
	var working:=await _render()
	_test(working.get_region(below).get_data()!=reference,"working pet's feet are missing")
	_test(s._seat_index(guest)<0 and guest.box.size.y>=guest.size.y*0.97,"desk clipped the visitor")
	_test(guest.direction==-1 and guest.lean<0 and guest.x>desk.get_center().x,"visitor not facing keyboard")
	_test(absf(guest.above)<0.01 and guest.box.end.y>=s._ground-1,"visitor not standing at ground")
	sample.blit_rect(working,Rect2i(0,0,1050,200),Vector2i(0,200))
	s._begin_laugh(a)
	s.replay(0)
	for k in 47:s._process(1.0/30)
	for b in s._buddies:_test(b.jump_offset>26.0,"no jump "+str(b.id))
	var hop:=await _render()
	_test(guest.box.size.y>=guest.size.y*0.97 and guest.box.end.y<=s._ground-18,"desk jump clipped the visitor")
	sample.blit_rect(hop,Rect2i(0,0,1050,200),Vector2i(0,400))
	_save(sample,"desk-check")
	for k in 124:s._process(1.0/30)
	_test(guest.prop==7 and a.laugh_time>0,"group jump disturbed visitor or laugh")
	s._end_laugh(a)
	s.sync_cast([0],[])
	a=s._buddies[0]
	a.x=205
	a.target=205
	a.direction=-1
	a.y=0
	a.above=0
	a.jump_offset=0
	s._pose(a)
	var strip:=Image.create(960,300,false,Image.FORMAT_RGBA8)
	var clip:=Rect2i(125,50,160,150)
	for i in 12:
		if i==1:s._begin_laugh(a)
		if i>=1:
			a.laugh_time=[0.0,0.1,0.86,1.55,3.8,5.25,6.52,8.85,10.2,12.58,13.2,14.31][i]
			s._laugh_pose(a)
		var frame:=await _render()
		strip.blit_rect(frame,clip,Vector2i(160*(i%6),150*(i/6)))
	_save(strip,"laugh-check")
	for tick in range(849):
		var n:int=s._laugh_frame(tick/30.)
		_test(n==mini(tick,848-tick),"unexpected frame at "+str(tick))
	for tick in [0,57,213,399,423]:
		a.laugh_time=tick/30.
		s._laugh_pose(a)
		var out_image:Image=await _render()
		a.laugh_time=(848-tick)/30.
		s._laugh_pose(a)
		var return_image:Image=await _render()
		_test(out_image.get_region(clip).get_data()==return_image.get_region(clip).get_data(),"non-matching return frame "+str(tick))
	s._end_laugh(a)
	s.configure(1174,200,"zh",true,false,0,0.3)
	for i in 40:s._process(1./30.)
	var focused:=await _render()
	_test(a.focus_weight>=0.9 and a.lid>0.9 and not a.sleep,"settling breath did not close the eyes")
	for j in [-1,1]:
		var corner:=Rect2i(205+(35 if j>0 else -71),165,36,28)
		var layer:=focused.get_region(corner)
		var clean:=layer.duplicate()
		clean.fill(bg.color)
		_test(layer.get_data()==clean.get_data(),"unexpected floor prop during quiet focus")
	_save(focused,"focus-check")
	s.configure(1174,200,"zh",false,false,0,0.3)
	s.sync_cast([0,2],[6])
	var box:Rect2=s._prop_rect(0)
	var egg=s._buddies[1]
	egg.x=box.get_center().x
	egg.target=egg.x
	egg.prop=6
	egg.use_time=6.0
	a.x=box.end.x+105.0
	a.target=a.x
	s._pose(a)
	s._pose(egg)
	var inside:=await _render()
	_test(s._seat_index(egg)==0 and egg.box.size.y<egg.size.y,"box visitor missing")
	var box_sample:=Image.create(1050,400,false,Image.FORMAT_RGBA8)
	box_sample.blit_rect(inside,Rect2i(0,0,1050,200),Vector2i.ZERO)
	a.x=box.get_center().x+box.size.x*0.16
	a.target=a.x
	s._pose(a)
	_test(s._seat_index(a)==-1 and a.box.size.y>=a.size.y*0.97,"unrelated actor clipped at box")
	var in_front:=await _render()
	var legs:=Rect2i(int(a.x-26),int(s._ground-25),52,23)
	_test(in_front.get_region(legs).get_data()!=inside.get_region(legs).get_data(),"box masked unrelated actor")
	box_sample.blit_rect(in_front,Rect2i(0,0,1050,200),Vector2i(0,200))
	_save(box_sample,"box-check")
	var workers:=Image.create(1128,624,false,Image.FORMAT_RGBA8)
	for id in s._tex.size():
		s.sync_cast([],[])
		s.sync_cast([id],[7])
		var worker=s._buddies[0]
		worker.x=s._work_x(worker,0)
		worker.target=worker.x
		s._visit_prop(0,worker)
		for k in 6:s._process(1.0/30)
		worker.message_time=0
		s._puffs.clear()
		_test(worker.prop==7 and worker.use_time>0 and s._seat_index(worker)<0,"desk interaction "+str(id))
		_test(worker.direction==-1 and worker.box.end.y>=s._ground-1,"worker not on ground "+str(id))
		var frame:=await _render()
		var start:=int(s._prop_rect(0).position.x-10)
		workers.blit_rect(frame,Rect2i(start,44,188,156),Vector2i((id%6)*188,(id/6)*156))
	_save(workers,"office-workers")
	s.sync_cast([],[])
	s.configure(1174,200,"zh",false,false,0,0.3)
	s.sync_cast([7,16,1,6,2,0],[7,6,8])
	s.replay(0)
	for i in 47:s._process(1.0/30)
	for b in s._buddies:_test(b.jump_offset>28,"idle participant missing "+str(b.id))
	_save(await _render(),"jump-check")
	print("PATCH TEST: 4 sizes, floor-standing desk, quiet focus, box overlap, laughter, all participants; failures ",errors)
	zone.free()
	quit(errors)
