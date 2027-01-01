extends SceneTree

var stage
var failures := 0
var memory := {}

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		if failures < 10:
			printerr("FAIL: ", what)
		failures += 1

func _button(p: Vector2, down: bool, shift := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = p + stage.position
	ev.pressed = down
	ev.shift_pressed = shift
	ev.button_index = MOUSE_BUTTON_LEFT
	stage._input(ev)

func _motion(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p + stage.position
	stage._input(ev)

func _clearance() -> void:
	var boxes: Array = stage._prop_boxes
	for i in boxes.size():
		_check(boxes[i].position.x >= -0.01 and boxes[i].end.x <= stage._right + 0.01, "out of bounds")
		for j in i:
			_check(not boxes[i].intersects(boxes[j]), "overlapping furniture")

func _place(b, x:float, vx:=0.) -> void:
	b.x=x
	b.previous_x=x
	b.target=x
	b.vx=vx
	b.wait=90.
	stage._pose(b)

func _visit(prop:int) -> Array:
	stage.reset_session()
	stage.configure(864,200,"zh",false,false,0,0.)
	stage.furniture_positions[str(prop)]=.5
	stage.sync_cast([2,0,0],[prop])
	var pets:Array=stage._buddies
	_place(pets[0],148.)
	_place(pets[1],55.)
	_place(pets[2],stage._right-52.) # Keep the third pet outside the entire sweep.
	stage._walk_to_prop(pets[0],0)
	return pets

func _check_approach(prop:int) -> void:
	var pets:=_visit(prop)
	var guest=pets[0]
	var walker=pets[1]
	_place(walker,guest.x+40.)
	guest.vx=95.
	_check(guest.prop==prop and guest.use_time==0. and guest.target>guest.x,"approach setup")
	stage._resolve_contacts(1./60.)
	_check(guest.impact_count>0 and walker.impact_count>0,"ignored approach collision, prop %d"%prop)

func _finish_visit(guest) -> void:
	# Keep the collision fixture upright. The desk outcomes (including the
	# non-moving laugh pose) are exercised separately in _check_desk.
	if guest.prop==7:
		var sample:=RandomNumberGenerator.new()
		sample.seed=0
		while true:
			var state:=sample.state
			if sample.randi_range(0,2)==1:
				stage._rng.state=state
				break
	guest.use_time=.005
	stage._simulate(1./60.,1./60.)

func _check_crossing(prop:int, exit_overlapping:bool) -> void:
	var pets:=_visit(prop)
	var guest=pets[0]
	var walker=pets[1]
	var spot:float=guest.target
	guest.x=spot
	for i in 12: stage._simulate(1./60.,1./60.)
	_check(guest.use_time>0. and guest.prop==prop,"visit did not start, prop %d"%prop)
	if prop==6: _check(stage._seat_index(guest)==0,"box visitor not seated")
	# Sweep through the drawn silhouette, including the clipped box pose.
	var crossed:=false
	for offset in range(-110,111,5):
		_place(walker,spot+offset,150.)
		if stage._alpha_contact(guest,walker).x>0.: crossed=true
		stage._resolve_contacts(1./60.)
		_check(guest.x==spot and walker.x==spot+offset and guest.vx==0. and walker.vx==150.,
			"visit redirected a passer or displaced the guest, prop %d"%prop)
	_check(crossed and guest.impact_count==0 and walker.impact_count==0,"expected pass-through, prop %d"%prop)
	_check(guest.use_time>0. and guest.prop==prop,"crossing cancelled visit, prop %d"%prop)
	if exit_overlapping:
		_place(walker,spot+8.,-110.)
		_check(stage._alpha_contact(guest,walker).x>0.,"exit must start in real contact")
		stage._resolve_contacts(1./60.)
	_finish_visit(guest)
	_check(guest.use_time==0. and guest.prop<0,"visit did not end")
	if exit_overlapping:
		_check(guest.x==spot and walker.x==spot+8.,"separation impulse on exit")
		for offset in [6.,0.,-8.,-20.,-40.,-110.]:
			_place(walker,spot+offset,-110.)
			stage._resolve_contacts(1./60.)
			_check(guest.x==spot and walker.x==spot+offset and walker.vx==-110.,"pushed apart before clearing")
		_check(stage._alpha_contact(guest,walker).x==0.,"exit overlap never cleared")
	_check(guest.impact_count==0 and walker.impact_count==0,"spurious impact at end of visit")
	var side:float=-1. if exit_overlapping else 1.
	_place(walker,spot+side*40.,-side*155.)
	stage._resolve_contacts(1./60.)
	_check(guest.impact_count>0 and walker.impact_count>0,"collision not restored, prop %d"%prop)

func _check_pair_only() -> void:
	var pets:=_visit(7)
	var guest=pets[0]
	var spot:float=guest.target
	guest.x=spot
	stage._simulate(1./60.,1./60.)
	# Angry frog has an outstretched hand. Keep the two passers separated
	# while each of them is in contact with the visitor.
	_place(pets[1],spot-44.)
	stage._resolve_contacts(1./60.)
	_finish_visit(guest)
	_check(stage._alpha_contact(guest,pets[1]).x>0.,"first passer must still overlap")
	_place(pets[2],spot+44.,-175.)
	_check(stage._alpha_contact(pets[1],pets[2]).x==0.,"passers should not touch each other")
	stage._resolve_contacts(1./60.)
	_check(pets[2].impact_count>0 and guest.impact_count>0,"a different passer must collide immediately")

func _check_pick() -> void:
	# The older walker must remain in front even when the guest was added last.
	var pets:=_visit(7)
	var walker=pets[0]
	var guest=pets[2]
	stage._walk_to_prop(guest,0)
	guest.x=guest.target
	_place(walker,guest.x)
	stage._simulate(1./60.,1./60.)
	_check(guest.use_time>0. and stage._solid(guest,guest.to_pixel*walker.center),"pick test needs overlap")
	_check(stage._actor_at(walker.center)==walker,"picked worker behind the passing egg")

func _check_eight() -> void:
	stage.reset_session()
	var cast:=[0,9,7,3,16,5,14,2,0,11]
	var props:=[8,0,6,1,2,4,5,7]
	stage.configure(864,200,"zh",false,false,0,0.)
	stage.sync_cast(cast,props.slice(0,3))
	var baseline:float=stage._buddies[0].size.y
	for count in range(4,9):
		stage.sync_cast(cast,props.slice(0,count))
		_check(stage._prop_boxes.size()==count,"adding furniture")
		_check(stage._buddies[0].size.y>=baseline-.01,"crowded row shrank the pets")
		_clearance()
	stage.sync_cast(cast,props+[10,11])
	_check(stage._furniture==props,"stage exceeded eight")
	for width in [320,430,864,1260,1920,3000,864]:
		stage.configure(width,200,"zh",false,false,0,0.)
		_check(stage.hit_rects().size()==18,"eight furniture + ten pets")
		_clearance()
		for i in 8:
			var rect:Rect2=stage._prop_boxes[i]
			var start:=rect.get_center()
			var other:Vector2=stage._prop_boxes[(i+4)%8].get_center()
			_button(start,true,true)
			_check(stage.drag_prop_index==i,"select one of eight")
			_motion(other)
			_button(other,false)
			_check(absf(stage._prop_boxes[i].get_center().x-other.x)<rect.size.x*.6,"full row blocked drag")
			_clearance()
	var saved:Dictionary=stage.furniture_positions.duplicate()
	stage.configure(1440,900,"zh",false,false,0,0.,true)
	_check(stage._prop_boxes.size()==8 and stage._prop_boxes[0].position.y>700.,"roam furniture at the screen bottom")
	_clearance()
	stage.configure(864,200,"zh",false,false,0,0.)
	_check(stage.furniture_positions==saved and stage._prop_boxes.size()==8,"restore eight after roam mode")
	_clearance()

func _check_runners() -> void:
	for id in preload("res://scripts/model.gd").ACTIVE:
		for approach in [-1,1]:
			stage.reset_session()
			stage.configure(864,200,"zh",false,false,0,0.)
			stage.furniture_positions["2"]=.5
			stage.sync_cast([id],[2])
			var b=stage._buddies[0]
			stage._walk_to_prop(b,0)
			b.x=b.target-approach*.3
			b.direction=approach
			b.roll=1.
			stage._simulate(1./60.,1./60.)
			_check(b.use_time>0. and b.direction==1 and b.lean>0. and b.lean<.2,"runner direction %d"%id)
			_check(b.flip==(id in [0,3,6,7,13,16,17,18,19]),"runner sprite faces right %d"%id)
			if id==1: _check(b.frame==stage._poses.mini_air,"running mini uses the upright foot pose")

func _check_copies() -> void:
	stage.reset_session()
	stage.configure(1500,200,"zh",false,false,0,0.)
	stage.furniture_positions={"6":.1,"6:1":.5,"6:2":.9}
	stage.sync_cast([2,9,7],[6,6,6])
	_check(stage._furniture==[6,6,6],"repeated boxes are distinct")
	_clearance()
	for i in 3:
		var b=stage._buddies[i]
		_place(b,stage._prop_boxes[i].get_center().x)
		stage._visit_prop(i)
		stage._live(b,.016)
		stage._pose(b)
	for i in 3:
		_check(stage._seat_index(stage._buddies[i])==i,"each visitor sits in its own box")
	var start:Vector2=stage._prop_boxes[1].get_center()
	var end:=start+Vector2(120,0)
	_button(start,true,true)
	_motion(end)
	_button(end,false)
	_check(stage._buddies[1].prop==-1,"drag releases this box only")
	for i in [0,2]:
		_check(stage._seat_index(stage._buddies[i])==i,"unrelated visitor disturbed")
	_check(stage.furniture_positions["6"]==.1 and stage.furniture_positions["6:1"]>.5 and stage.furniture_positions["6:2"]==.9,"separate drag memory")
	stage.sync_cast([2,9,7],[6,6])
	_check(stage._buddies[2].prop==-1 and stage._seat_index(stage._buddies[0])==0,"remove only the last box")
	stage.sync_cast([2,9,7],[])
	stage.furniture_positions=JSON.parse_string(JSON.stringify(stage.furniture_positions))
	stage.sync_cast([2,9,7],[6,6,6])
	_check(stage._prop_boxes[1].get_center().distance_to(end)<.1,"reloaded second box")
	stage.sync_cast([2,9,7],[1,1,1,1,1,1,1,1,1])
	_check(stage._prop_boxes.size()==8,"repeated props obey cap")
	_clearance()

func _check_roam_visit() -> void:
	stage.reset_session()
	stage.configure(1550,950,"zh",false,false,0,0.,true)
	stage.sync_cast([9,2],[7,7])
	var pets:Array=stage._buddies
	var point:Vector2=stage._prop_rect(1).get_center()
	pets[0].floor_y=250.
	pets[1].floor_y=stage._ground-120.
	_place(pets[0],point.x)
	_place(pets[1],point.x+80.)
	stage._visit_prop(1)
	_check(pets[0].prop==-1 and stage._visitor_slot(pets[1])==1,"2D nearest visitor")
	var ticks:=0
	while ticks<300 and pets[1].use_time<=0.:
		stage._simulate(1./60.,1./60.)
		ticks+=1
	_check(ticks<300 and absf(pets[1].floor_y-stage._ground)<.01 and pets[1].use_time>0.,"visitor arrives on desk floor")
	stage._visit_prop(0)
	_check(stage._visitor_slot(pets[0])==0 and stage._visitor_slot(pets[1])==1 and pets[1].use_time>0.,"second desk uses nearest free pet")

func _drag_prop(index:int, to:Vector2) -> void:
	var offset:=Vector2(7.,-10.)
	var p:Vector2=stage._prop_boxes[index].get_center()+offset
	_button(p,true,true)
	_check(stage.drag_prop_index==index,"2D drag began")
	_motion(to+offset)
	_button(to+offset,false)
	_check(stage.drag_prop_index==-1,"2D drag released")

func _check_desktop_layouts() -> void:
	stage.reset_session()
	stage.configure(1440,900,"zh",false,false,0,0.,true)
	var positions:Dictionary={}
	stage.set_furniture_layout(positions)
	stage.sync_cast([9,2],[7,7])
	var first:Vector2=stage._prop_boxes[0].get_center()
	var second:Vector2=stage._prop_boxes[1].get_center()
	_drag_prop(0,Vector2(first.x,270.))
	_check(stage._prop_boxes[0].get_center().distance_to(Vector2(first.x,270.))<.01,"purely vertical drag without center jump")
	_check(stage._prop_boxes[1].get_center()==second and stage._buddies[0].prop==-1,"other desk stationary, no click")
	_drag_prop(1,Vector2(first.x,540.))
	_check(stage._prop_boxes[1].get_center().distance_to(Vector2(first.x,540.))<.01,"same column allowed")
	_check(positions["7"] is Array and positions["7:1"] is Array,"independent 2D positions")
	_check(absf(positions["7"][1]-.3)<.001 and absf(positions["7:1"][1]-.6)<.001,"saved normalized Y")
	var p0:Vector2=stage._prop_rect(0).get_center()
	var p1:Vector2=stage._prop_rect(1).get_center()
	_check(absf(p1.y-p0.y-270.)<.01,"rendered rectangles match two floors")
	for j in 2:
		var pet=stage._buddies[j]
		pet.floor_y=stage._prop_floor(j)+50.
		pet.goal_y=pet.floor_y
		_place(pet,stage._work_x(pet,j))
		stage._visit_prop(j)
		_check(stage._visitor_slot(pet)==j,"nearest visitor in same column")
		for tick in 40:stage._simulate(1./60.,1./60.)
		_check(pet.use_time>0. and absf(pet.floor_y-stage._prop_rect(j).end.y)<.01,"desk visitor at exact moved floor")
	_drag_prop(1,Vector2(first.x,290.))
	_clearance()
	_check(stage._buddies[1].prop==-1 and stage._buddies[0].use_time>0.,"cancel only moved instance")
	_drag_prop(1,Vector2(first.x,540.))
	var saved:Dictionary=positions.duplicate(true)
	stage.configure(1920,1200,"zh",false,false,0,0.,true)
	for j in 2:
		var here:Vector2=stage._prop_boxes[j].get_center()
		_check(here.distance_to(Vector2(first.x,270.*(j+1))*4./3.)<.1,"roam scales both axes")
	_check(positions==saved,"zoom did not rewrite preferred coordinates")
	stage.set_furniture_layout({"7":.25,"7:1":.75})
	stage.configure(864,200,"zh",false,false,0,0.)
	stage.sync_cast([9,2],[7,7])
	_check(stage._prop_boxes[0].get_center().x<250. and stage._prop_boxes[1].get_center().x>500.,"independent strip layout")
	_drag_prop(1,Vector2(675,170))
	_check(positions==saved,"one layout cannot edit another")
	stage.set_furniture_layout(JSON.parse_string(JSON.stringify(positions)))
	stage.configure(1440,900,"zh",false,false,0,0.,true)
	stage.sync_cast([9,2],[7,7])
	_check(stage._prop_boxes[0].get_center().distance_to(Vector2(first.x,270.))<.01,"roam restored after switching layout")
	var actor=stage._buddies[0]
	stage._visit_prop(1,actor)
	stage.set_furniture_layout({})
	stage.sync_cast([9,2],[7,7])
	_check(actor.prop==-1 and actor.use_time==0. and stage._prop_boxes[0].position.y>700.,"identical placed list rebinds clean")
	stage.set_furniture_layout({"7":.5})
	stage.sync_cast([9,2],[7])
	_check(absf(stage._prop_boxes[0].position.x-(1440.-106.-128.)*.5)<.01 and stage._prop_boxes[0].position.y>700.,"legacy roam position")
	stage.set_furniture_layout({})
	stage.dock_block=Rect2(1341,752,92,136)
	stage.sync_cast([9],[8])
	_drag_prop(0,Vector2(1370.,200.))
	_check(stage._prop_boxes[0].get_center().distance_to(Vector2(1370.,200.))<.01,"full right area above dock")
	_drag_prop(0,Vector2(1430.,890.))
	_check(not stage._prop_boxes[0].intersects(stage.dock_block),"furniture avoids dock")
	var walker=stage._buddies[0]
	walker.floor_y=780.
	walker.goal_y=830.
	_place(walker,1325.)
	stage._simulate(1./60.,1./60.)
	_check(not walker.box.intersects(stage.dock_block),"walker stays visible by dock")
	stage.dock_block=Rect2()

func _check_elevated_visits() -> void:
	for id in 12:
		stage.reset_session()
		stage.configure(1440,900,"zh",false,false,0,0.,true)
		stage.set_furniture_layout({str(id):[.35,.45]})
		stage.sync_cast([9],[id])
		var item:Rect2=stage._prop_boxes[0]
		var p:Vector2=item.get_center()
		var b=stage._buddies[0]
		_check(p.distance_to(Vector2(504,405))<.1 and stage._prop_at(p)==0,"moved prop hit %d"%id)
		_check(stage._prop_rect(0).get_center().distance_to(p)<10.,"render prop at moved height %d"%id)
		b.floor_y=650.
		_place(b,p.x+65.)
		stage._visit_prop(0)
		var frames:=0
		while b.use_time<=0. and frames<180:
			stage._simulate(1./60.,1./60.)
			frames+=1
		_check(b.use_time>0. and absf(b.floor_y-stage._prop_floor(0))<.01,"visitor stands on moved floor %d"%id)
		_check(absf(b.box.get_center().y-p.y)<95.,"pose follows moved floor %d"%id)
		if id==6:
			_check(stage._seat_index(b)==0 and absf(b.box.end.y-stage._lip(0))<.1,"box lip occludes only seated guest")
		stage._tick_visit(b,10.)
		_check(absf(b.floor_y-stage._prop_floor(0))<.01,"visitor stays nearby after use %d"%id)

func _check_desktop_edges() -> void:
	stage.reset_session()
	stage.configure(864,710,"zh",false,false,0,0.,true)
	stage.dock_block=Rect2(765,562,92,136)
	var prefs:Dictionary={}
	for key in stage._prop_keys([0,1,2,5,6,7,7,8]):prefs[key]=[1.,1.]
	stage.set_furniture_layout(prefs)
	stage.sync_cast([0],[0,1,2,5,6,7,7,8])
	_clearance()
	for r in stage._prop_boxes:
		_check(not r.intersects(stage.dock_block) and r.position.y>=0. and r.end.y<=stage._height+1.,"dense corner recovers after resize")
	stage.set_furniture_layout({"7":[.5,0.]})
	stage.sync_cast([0],[7])
	var b=stage._buddies[0]
	b.floor_y=250.
	_place(b,stage._work_x(b,0))
	stage._visit_prop(0)
	for tick in 180:
		stage._simulate(1./60.,1./60.)
		if b.use_time>0.:break
	_check(b.use_time>0. and absf(b.floor_y-stage._prop_floor(0))<.1,"visitor reaches screen-top desk")
	stage.sync_cast([0,1],[7,8])
	_check(b.use_time>0. and absf(b.floor_y-stage._prop_floor(0))<.1,"adding a pet keeps the visitor at the screen-top desk")
	stage.dock_block=Rect2()

func _check_desk() -> void:
	stage.reset_session()
	stage.configure(1500,200,"zh",false,false,0,0.)
	stage.sync_cast([9,1,2,6,5],[7,7])
	var actor=stage._buddies[0]
	var bystander=stage._buddies[1]
	var busy=stage._buddies[2]
	var above=stage._buddies[3]
	var edge=stage._buddies[4]
	stage._walk_to_prop(actor,1)
	actor.x=actor.target
	stage._live(actor,.01)
	_check(actor.mood.mode=="calm" and actor.use_time>0.,"no desk roll on arrival")
	var seen:={}
	var sample:=RandomNumberGenerator.new()
	for side in [64.,128.]:
		stage._prop_boxes[1]=Rect2(820,70,side,side)
		var area:Rect2=stage._prop_rect(1)
		var middle:=area.get_center()
		# Use the visible bounds here so the same test covers a high jump
		# or a pet walking directly above the desk in free-roam mode.
		bystander.box=Rect2(middle+Vector2(side*.4,side*.4)-Vector2(5,5),Vector2(10,10))
		busy.box=Rect2(middle-Vector2(5,5),Vector2(10,10))
		busy.prop=7
		busy.prop_slot=0
		busy.use_time=3.
		above.box=Rect2(middle-Vector2(5,side+5.1),Vector2(10,10))
		edge.box=Rect2(middle+Vector2(side-5,-5),Vector2(10,10))
		for n in 96:
			stage._rng.seed=n
			sample.seed=n
			var expected:String=["happy","angry","lazy"][sample.randi_range(0,2)]
			for b in stage._buddies: b.mood.set_mode("calm")
			bystander.mood.set_mode("angry")
			actor.prop=7
			actor.prop_slot=1
			actor.use_time=.02
			stage._tick_visit(actor,.01)
			_check(actor.mood.mode=="calm" and edge.mood.mode=="calm","no desk roll mid-session")
			stage._tick_visit(actor,.011)
			stage._tick_visit(actor,.011)
			_check(actor.prop<0 and actor.mood.mode==expected,"desk visitor outcome")
			_check(stage._rng.state==sample.state,"desk rolled once")
			seen[actor.mood.mode]=true
			for b in [bystander,busy,edge]:
				_check(b.mood.mode==expected and b.mood.remaining==actor.mood.remaining and not b.mood.can_share,"same result for every neighbor through the boundary")
			_check(above.mood.mode=="calm" and busy.use_time==3.,"vertical distance and independent simultaneous use")
	_check(seen.size()==3,"all three desk outcomes possible")

func _check_effects() -> void:
	var guest_mode:=["lazy","happy","calm","calm","happy","calm","calm","calm","calm","lazy","happy","happy"]
	var guest_time:=[16.,14.,0.,0.,14.,0.,0.,0.,0.,12.,14.,12.]
	var chance:=[.40,.40,.25,0.,0.,.35,.40,.50,.35,.30,.35,.50]
	var effect:=["lazy","happy","angry","","","lazy","happy","calm","calm","lazy","happy","calm"]
	var duration:=[10.,8.,6.,0.,0.,8.,8.,0.,0.,12.,10.,0.]
	var sample:=RandomNumberGenerator.new()
	for prop in 12:
		if prop==7: continue # this resolves on departure
		stage.reset_session()
		stage.configure(1100,200,"zh",false,false,0,0.)
		stage.furniture_positions[str(prop)]=.5
		stage.sync_cast([9,2,2,2],[prop],[1,1,1,1])
		var b=stage._buddies[0]
		var far=stage._buddies[1]
		var near=stage._buddies[2]
		var second=stage._buddies[3]
		var center:float=stage._prop_boxes[0].get_center().x
		_place(b,center-55.)
		_place(far,center-145.)
		_place(near,center+90.)
		_place(second,center-80.)
		b.prop=prop
		b.use_time=5.
		var start: String="angry" if prop==8 else ("lazy" if prop==11 else "calm")
		for n in 64:
			stage._rng.seed=n
			sample.seed=n
			var angry:=prop==2 and sample.randf()<.3
			var affected:bool=sample.randf()<chance[prop]
			b.mood.set_mode("angry")
			near.mood.set_mode(start)
			second.mood.set_mode(start)
			far.mood.set_mode(start)
			near.vy=0.
			stage._furniture_mood(b)
			_check(b.mood.mode==("angry" if angry else guest_mode[prop]) and b.mood.remaining==(8. if angry else guest_time[prop]),"visitor effect %d"%prop)
			_check(not b.mood.can_share and far.mood.mode==start,"no relay or distant recipient %d"%prop)
			_check(near.mood.mode==(effect[prop] if affected else start) and second.mood.mode==near.mood.mode,"single roll for both neighbors %d"%prop)
			if affected:
				_check(not near.mood.can_share and near.mood.remaining==duration[prop],"nearby duration %d"%prop)
				if prop==1: _check(near.vy>150.,"nearby trampoline jump")
				if prop==10: _check(near.activity==4,"nearby dance")

func _run() -> void:
	stage = load("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.set_process(false)
	stage.position = Vector2(30,510)
	stage.furniture_positions = memory
	var atlas = load("res://scripts/atlas.gd").new()
	atlas.setup()
	stage.setup(atlas.pets, atlas.props, atlas.printer, ThemeDB.fallback_font)
	stage.configure(864,200,"zh",false,false,0,0.2)
	stage.sync_cast([0],[8])
	await process_frame
	var plant: Rect2 = stage._prop_boxes[0]
	var mid := plant.get_center()
	var pet = stage._buddies[0]
	_button(mid,true)
	_check(stage.drag_prop_index == 0 and not stage.drag_prop_active, "threshold on press")
	_motion(mid + Vector2(2, 1))
	_button(mid,false)
	_check(pet.prop == 8 and memory.is_empty(), "click should visit without moving")
	pet.use_time = 3.0
	var grab := mid + Vector2(16, 0)
	_button(grab,true)
	_motion(grab + Vector2(90, -80))
	_check(stage.drag_prop_active and stage.hit_rects().size() == 1, "full pointer capture")
	_check(pet.prop == -1 and pet.use_time == 0.0, "visitor released")
	_check(absf(stage._prop_boxes[0].position.x - plant.position.x - 90) < 0.01, "grab point changed")
	_button(grab + Vector2(90, -80),false)
	_check(stage.drag_prop_index < 0 and not stage.drag_prop_active and memory.has("8"), "position was not saved")
	var saved: float = memory["8"]
	var saved_pos: float = stage._prop_boxes[0].position.x
	stage.configure(1440,900,"zh",false,false,0,0.2,true)
	_check(stage._prop_boxes.size()==1 and stage._prop_boxes[0].position.y>700., "roam prop")
	stage.configure(1540,200,"en",false,false,0,0.2)
	var wide: Rect2 = stage._prop_boxes[0]
	_check(absf(wide.position.x / (stage._right - wide.size.x) - saved) < 0.001, "relative travel")
	stage.configure(864,200,"en",false,false,0,0.2)
	stage.sync_cast([0],[])
	stage.furniture_positions = JSON.parse_string(JSON.stringify(memory))
	stage.sync_cast([0],[8])
	_check(absf(stage._prop_boxes[0].position.x - saved_pos) < 0.01, "pickup, reload and replace")
	stage.sync_cast([0,2,7],[8,0,6])
	for width in [864,1500,430,320,864]:
		stage.configure(width,200,"zh",false,false,0,0)
		_clearance()
		for i in 3:
			_button(stage._prop_boxes[i].get_center(), true, true)
			_check(stage.drag_prop_index == i, "shift selects overlapped item")
			for j in 40:
				_motion(Vector2(stage._right * (j / 30.0) - 25.0, 40))
				_clearance()
			_button(Vector2(stage._right + 250, -20), false)
			_check(stage.drag_prop_index < 0, "release outside")
			_clearance()
	stage.configure(1540,200,"en",false,false,0,0.2)
	_button(stage._prop_boxes[0].get_center(),true,true)
	_motion(Vector2(-215,20))
	stage.sync_cast([0,2],[6])
	_check(stage.drag_prop_index < 0, "removing dragged prop")
	var box:Rect2=stage._prop_rect(0)
	_check(stage._drop_target(box.get_center())==0,"solid cardboard did not receive drop")
	_check(stage._drop_target(box.position+box.size*0.12)==-1,"transparent air swallowed throw")
	_clearance()
	for prop in [7,6,8,0]:
		_check_approach(prop)
		_check_crossing(prop,false)
		_check_crossing(prop,true)
	_check_pair_only()
	_check_pick()
	_check_eight()
	_check_runners()
	_check_effects()
	_check_copies()
	_check_roam_visit()
	_check_desktop_layouts()
	_check_elevated_visits()
	_check_desktop_edges()
	_check_desk()
	print("FURNITURE TEST: 2D placement, layout isolation, visitor pass-through, recovery, repeat placements, radius, shared desk outcomes. Failures: ", failures)
	stage.free()
	quit(1 if failures else 0)
