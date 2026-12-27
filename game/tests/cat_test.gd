extends SceneTree

# Real textures and physics, with no game profile or desktop helper.
var stage
var bank
var turns:Array
var failures:=0
var checks:=0

func _init() -> void:
	_run.call_deferred()

func check(ok:bool, reason:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=12: printerr("CAT FAIL: ",reason)

func arrange(direction:int, twin:=false):
	stage.reset_session()
	stage.configure(864,200,"zh",false,false,0,0.)
	stage.sync_cast([11,11] if twin else [11],[])
	for i in stage._buddies.size():
		var cat=stage._buddies[i]
		cat.direction=direction
		cat.x=305. if i==0 else 108.
		cat.target=cat.x
		cat.wait=90.
		stage._pose(cat)
	return stage._buddies[0]

func tick(fps:=60) -> void:
	var dt:=1./fps
	stage._clock+=dt
	stage._update_moods(dt)
	stage._advance_scene(dt)
	var steps:int=stage._contact_steps(dt)
	for i in steps: stage._simulate(dt/steps,dt/steps)

func check_frame(cat) -> void:
	var texture:Texture2D=cat.frame
	var region:=Rect2(Vector2.ZERO,texture.get_size())
	if texture is AtlasTexture:
		region=texture.region
		texture=texture.atlas
	check(cat.alpha==stage._bitmap(texture) and cat.pixel_region==region,"stale alpha mask or source rectangle")
	var local_right:Vector2=cat.to_pixel.basis_xform(Vector2.RIGHT.rotated(cat.lean))
	check((local_right.x<0.)==cat.flip,"mirrored drawing and contact mask disagree")
	check(stage._actor_at(cat.center)==cat,"body center should be clickable")

func check_turn(direction:int,fps:int) -> void:
	var cat=arrange(direction,true)
	var twin=stage._buddies[1]
	if fps==30:
		cat.wait=0.
		cat.next_idle=0.
		tick(fps)
		check(cat.idle_age>=0.,"wander missed the scheduled turn")
	else:
		check(stage._start_idle(cat),"cannot start turn")
	var views:={}
	var peak:=0.
	for i in 3*fps:
		tick(fps)
		if cat.idle_age<0.: break
		var angle:=turns.find(cat.frame)
		if angle>=0:
			views[angle]=int(views.get(angle,0)) | (2 if cat.flip else 1)
		check_frame(cat)
		check(twin.idle_age<0. and twin.frame==bank.pets[11],"another cat inherited the turn")
		peak=maxf(peak,cat.above)
		# Compare the lowest opaque pixel with the lifted floor line. Empty
		# corners of rotated rectangles are not part of the paws.
		var floor_y:float=stage._ground-cat.above
		var bottom:=-1.
		for y in range(ceili(cat.collider.end.y),floori(floor_y)-6,-1):
			for x in range(floori(cat.collider.position.x),ceili(cat.collider.end.x)):
				if stage._solid(cat,cat.to_pixel*Vector2(x+.5,y+.5)):
					bottom=y+.5
					break
			if bottom>=0.: break
		check(absf(bottom-floor_y)<5.,"paws drift relative to lift at angle %d"%angle)
	var mirrored:=false
	for i in range(1,5): mirrored=mirrored or views.get(i,0)==3
	check(views.size()>=5 and views.has(5) and mirrored,"missing back or mirrored side views")
	check(peak>1. and cat.idle_age<0.,"turn did not lift and finish")
	for i in 6: tick(fps)
	check(cat.frame==bank.pets[11] and absf(cat.above)<.5,"did not settle on original frame")
	check_frame(cat)

func check_interrupt(kind:String) -> void:
	var cat=arrange(-1,kind=="collision")
	check(stage._start_idle(cat),"cannot begin "+kind+" case")
	for i in 60:
		tick()
		if turns.find(cat.frame)>0: break
	check(turns.find(cat.frame)>0,"expected a changed view before "+kind)
	match kind:
		"focus": stage.configure(864,200,"zh",true,false,0,0.)
		"roam": stage.configure(1440,900,"zh",false,false,0,0.,true)
		"drag":
			var old_center:Vector2=cat.center
			var press:=InputEventMouseButton.new()
			press.button_index=MOUSE_BUTTON_LEFT
			press.pressed=true
			press.position=stage.get_global_transform_with_canvas()*cat.center
			stage._input(press)
			var move:=InputEventMouseMotion.new()
			move.position=press.position+Vector2(26,-12)
			stage._input(move)
			check(stage._held==cat and stage._dragging,"drag did not grab the turning cat")
			check(cat.center.distance_to(old_center+Vector2(26,-12))<3.,"cat snapped down when grabbed")
		"collision":
			var twin=stage._buddies[1]
			twin.vx=610.
			twin.motion=.9
			for i in 36:
				tick()
				if twin.impact_count>0: break
			check(cat.impact_count>0 and twin.impact_count>0,"no two-way collision during turn")
	tick()
	check(cat.idle_age<0. and cat.frame==bank.pets[11],kind+" failed to interrupt")
	check_frame(cat)

func _run() -> void:
	bank=load("res://scripts/atlas.gd").new()
	bank.setup()
	turns=bank.poses_by_name.get("cat_turn",[])
	check(turns.size()==6,"six source views expected")
	stage=load("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.set_process(false)
	stage.expressions=bank.expressions
	stage.setup(bank.pets,bank.props,bank.printer,ThemeDB.fallback_font)
	stage.silent=true
	stage._rng.seed=311
	for fps in [30,60]:
		for direction in [-1,1]: check_turn(direction,fps)
	for kind in ["focus","roam","drag","collision"]: check_interrupt(kind)
	stage.free()
	print("Cat turn checks: %d, failures: %d"%[checks,failures])
	quit(1 if failures else 0)
