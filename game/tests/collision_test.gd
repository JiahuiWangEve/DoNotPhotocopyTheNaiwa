extends SceneTree

var stage
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		if failures < 12:
			printerr("FAIL: ", what)
		failures += 1

func _frames(count: int, step := 1.0 / 30.0) -> void:
	for n in count:
		stage._process(step)

func _arrange(ids: Array, xs: Array) -> Array:
	stage._end_scene()
	stage.sync_cast([],[])
	stage.configure(864,200,"zh",false,false,0,0.2)
	stage.sync_cast(ids,[])
	stage._puffs.clear()
	stage._next_story = 1000.0
	for i in ids.size():
		var b = stage._buddies[i]
		b.x = xs[i]
		b.target = b.x
		b.wait = 60.0
		stage._pose(b)
	return stage._buddies

func _separated(bodies: Array) -> void:
	for i in bodies.size()-1:
		for j in range(i+1,bodies.size()):
			var a=bodies[i]
			var b=bodies[j]
			if a.use_time>0. or b.use_time>0. or stage._passing(a,b): continue
			var hit: Vector3=stage._alpha_contact(a,b)
			_check(hit.x==0.0,"opaque overlap %d/%d depth=%s centers=%s %s"%[a.id,b.id,hit.x,a.center,b.center])

func _hit_performer(pair:Array, label:String) -> void:
	var egg=pair[0]
	var actor=pair[1]
	egg.vx=640.
	egg.motion=.95
	for tick in 45:
		_frames(1,1./60.)
		if actor.impact_count>0:break
	_check(egg.impact_count>0 and actor.impact_count>0 and actor.vx>0.,label+" should receive the impact")
	# A one-off separation correction alone does not count as knockback.
	var at_hit:float=actor.x
	_frames(6,1./60.)
	_check(actor.x>at_hit+3. and actor.vx>0.,label+" lost momentum on the next animation frame")

func _animation_contacts() -> void:
	var saved:int=stage._rng.state
	stage._rng.seed=185
	for id in [0,5]:
		for happy in [false,true]:
			var pair:=_arrange([2,id],[160,340])
			var actor=pair[1]
			# Keep this a pure knockback test. A normal pet can now roll
			# anger on impact, which legitimately ends its laughter.
			actor.trait_id=stage.Temper.Trait.CHEERFUL
			if happy:stage.set_mood(1,"happy")
			else:stage._tap_jump(actor)
			_frames(48,1./60.)
			var start:float=actor.laugh_time
			var clock:float=stage._clock
			var label:="laugh %d, happy=%s"%[id,happy]
			_check(start>.7 and actor.joy_laugh==happy,label+" did not start")
			_hit_performer(pair,label)
			_check(actor.joy_laugh==happy and absf(actor.laugh_time-start-(stage._clock-clock))<.002,label+" was reset or paused")
	# In full desktop roam a charging pet must move the laughing body in
	# screen depth, independently of the height of its reaction jump.
	var vertical:=_arrange([2,0],[450,450])
	stage.configure(1440,900,"zh",false,false,0,0.2,true)
	for i in 2:
		var pet=vertical[i]
		pet.x=450.
		pet.target=pet.x
		pet.floor_y=290.+270.*i
		pet.goal_y=pet.floor_y
		stage._pose(pet)
	stage.set_mood(1,"happy")
	stage.set_mood(0,"angry")
	vertical[0].drift_y=660.
	vertical[0].motion=.95
	for tick in 60:
		_frames(1,1./60.)
		if vertical[1].impact_count>0:break
	var y:float=vertical[1].floor_y
	_check(vertical[1].impact_count>0 and vertical[1].drift_y>0.,"laughing frog should take vertical impulse")
	_frames(6,1./60.)
	_check(vertical[1].floor_y>y+3. and vertical[1].joy_laugh,"vertical knockback should continue through laughter")
	for id in [0,1,2,6,11]:
		var idle:=_arrange([2,id],[160,340])
		_check(stage._start_idle(idle[1]),"start idle %d"%id)
		_frames(15,1./60.)
		_hit_performer(idle,"idle %d"%id)
		_check(idle[1].idle_age<0.,"contact interrupts idle %d"%id)
	var prone:=_arrange([2,1],[160,340])
	prone[1].fallen=1.3
	_hit_performer(prone,"fallen minifrog")
	for scene in [7,0]:
		var cast:=_arrange([2,9],[160,340])
		cast[0].motion=.95 # only the rooster can be cast in the solo skit
		cast[0].vx=870.
		stage.replay(scene)
		if scene==0:stage._age=1.11
		_check(cast[1] in stage._actors,"missing performer %d"%scene)
		_check((cast[0] in stage._actors)==(scene==0),"wrong skit participants")
		var crossed:=false
		for tick in 30:
			_frames(1,1./60.)
			if stage._alpha_contact(cast[0],cast[1]).x>0.:crossed=true
		_check(crossed and cast[0].x>cast[1].x and cast[1].x==340.,"throw blocked during skit %d"%scene)
		_check(cast[0].impact_count==0 and cast[1].impact_count==0,"unexpected impact during skit %d"%scene)
		_check(stage._scene==scene and cast[1] in stage._actors,"passing should not cancel skit %d"%scene)
		if scene==0:_check(cast[1].jump_offset>10.,"group jump interrupted")
	stage._rng.state=saved


func _place(b,x:float,vx:=0.) -> void:
	b.x=x
	b.previous_x=x
	b.target=x
	b.vx=vx
	stage._pose(b)


func _performance_crossing(roam:bool,skit:bool) -> void:
	# Actor and passer have the same art. The passer was added last, so a
	# simple reverse-roster hit test would pick it over the performance.
	var pets:=_arrange([1,1,1,1],[300,480,150,665])
	if roam:
		stage.configure(1440,900,"zh",false,false,0,0.,true)
		for b in pets:
			b.floor_y=420.
			b.goal_y=b.floor_y
	for i in pets.size():_place(pets[i],[300.,480.,150.,665.][i])
	var actor=pets[0]
	var other=pets[1]
	var walker=pets[2]
	var extra=pets[3]
	var label:="skit=%s roam=%s "%[skit,roam]
	var enabled:bool=stage.social.enabled
	if skit:
		walker.motion=.9
		extra.motion=.9
		stage.replay(2)
		_check(stage._actors==[actor,other],label+"wrong cast")
		walker.motion=0.
		extra.motion=0.
	else:
		stage.social.enabled=true
		_check(stage.social.begin(stage,"twins",[actor,other],true),label+"start twins")
	_check(stage._passing(actor,other) and stage._passing(other,actor),label+"cast mates collide")
	_check(not stage._passing(walker,extra),label+"unrelated passers lost collisions")
	for x in range(180,601,5):
		_place(walker,x,200.)
		stage._resolve_contacts(1./60.)
		_check(walker.x==x and walker.vx==200. and actor.x==300. and other.x==480.,label+"crossing moved a body")
		if x in [300,480]:
			var lead=actor if x==300 else other
			_check(stage._alpha_contact(lead,walker).x>0.,label+"missing visible overlap")
			_check(stage._actor_at(lead.center)==lead,label+"passer stole the foreground click")
	# End mid-crossing. Only the overlapping pair may finish walking through.
	_place(walker,310.,-160.)
	stage._resolve_contacts(1./60.)
	if skit:stage._end_scene()
	else:stage.social.cancel(stage,other)
	for x in [310.,300.,289.,280.]:
		_place(walker,x,-160.)
		stage._resolve_contacts(1./60.)
		_check(actor.x==300. and walker.x==x and walker.vx==-160.,label+"snapped apart on exit")
		_check(stage._passing(actor,walker) and not stage._passing(actor,extra),label+"exit exception must be pair-specific")
	_place(walker,170.)
	stage._resolve_contacts(1./60.)
	_check(not stage._passing(walker,actor) and not stage._passing(actor,walker),label+"stuck after walking clear")
	for b in pets:_check(b.impact_count==0,label+"unexpected collision in performance")
	_place(walker,265.,200.)
	stage._resolve_contacts(1./60.)
	_check(actor.impact_count==1 and walker.impact_count==1,label+"first new approach must collide")
	stage.social.enabled=enabled


func _pixel_regression() -> void:
	# The two sprites have overlapping opaque bounds but one sits entirely
	# inside the cutout of the other. A row min/max or convex hull would fail.
	var ring:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	ring.fill(Color.TRANSPARENT)
	ring.fill_rect(Rect2i(6,6,52,52),Color.WHITE)
	ring.fill_rect(Rect2i(17,17,30,30),Color(1,1,1,0.12))
	var dot:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	dot.fill(Color.TRANSPARENT)
	dot.fill_rect(Rect2i(27,27,10,10),Color.WHITE)
	var old_a=stage._tex[2]
	var old_b=stage._tex[16]
	stage._tex[2]=ImageTexture.create_from_image(ring)
	stage._tex[16]=ImageTexture.create_from_image(dot)
	var pair:=_arrange([2,16],[200,200])
	var a=pair[0]
	var b=pair[1]
	stage._hover=null
	for pet in pair:
		pet.size=Vector2(64,64)
		pet.set_meta("natural_size",pet.size)
		pet.previous_x=pet.x
		pet.phase=-stage._clock
		pet.zoom=1.0
		pet.direction=stage.FACING[pet.id]
		stage._pose(pet)
	_check(a.collider.intersects(b.collider) and stage._alpha_contact(a,b).x==0,"transparent hole blocked a pet")
	_check(stage._actor_at(a.center)==b,"transparent middle should select the pet inside")
	_check(stage._actor_at(a.center-Vector2(30,30))==null,"transparent corner was clickable")
	b.vx=-55.0
	stage._resolve_contacts(0.033)
	_check(a.x==200 and b.x==200 and b.vx==-55 and b.impact_count==0,"air wall inside transparent cutout")
	b.x+=12
	b.previous_x=b.x
	b.vx=0.0
	stage._pose(b)
	b.vx=55.0
	_check(stage._alpha_contact(b,a).x==2,"known two-pixel overlap")
	stage._resolve_contacts(0.033)
	_check(a.impact_count==1 and b.impact_count==1,"solid pixels did not generate a real impact")
	_check(absf(a.x-200)+absf(b.x-212)<=2.01,"pushed through the cutout instead of separating at the rim")
	_separated(pair)
	# Only the upper left quadrant is coloured. Verify the inverse drawing
	# transform rather than testing another point at the centre.
	dot.fill(Color.TRANSPARENT)
	dot.fill_rect(Rect2i(6,9,10,14),Color.WHITE)
	stage._tex[16]=ImageTexture.create_from_image(dot)
	b.x=400.0
	b.angle=PI*0.5
	b.direction=-stage.FACING[b.id]
	b.zoom=1.28
	b.vx=0.0
	stage._pose(b)
	_check(stage._actor_at(b.center+Vector2(16,21)*b.zoom)==b,"rotated, mirrored, zoomed hit")
	_check(stage._actor_at(b.center+Vector2(16,-21)*b.zoom)==null,"mirrored transparent side")
	stage._tex[2]=old_a
	stage._tex[16]=old_b


func _real_frame_regression() -> void:
	var pair:=_arrange([0,16],[190,260])
	var a=pair[0]
	var b=pair[1]
	a.direction=-1
	stage._pose(a)
	b.x=a.collider.end.x+b.size.x*0.5-2
	b.previous_x=b.x
	a.previous_x=a.x
	b.vx=-80
	stage._pose(b)
	var before:float=b.x
	_check(a.collider.intersects(b.collider),"real art requires an overlapping broad phase")
	stage._resolve_contacts(0.033)
	_check(b.x==before and b.impact_count==0,"real frog's empty ankle corner blocked a hopper")
	var frog=_arrange([0],[274])[0]
	frog.activity=1
	stage._pose(frog)
	_check(frog.alpha==stage._alpha_cache[stage.expressions[2]],"sleep alpha does not match the visible texture")
	var rng_state:int=stage._rng.state
	stage._rng.seed=185
	var spans:={}
	for attempt in 8:
		_check(stage._start_idle(frog),"start the phone sequence")
		var glance:float=frog.idle_span-2.12
		spans[glance]=true
		_check(glance-.21>=2. and glance-.21<=7.,"phone reading duration outside 2–7 s")
		for sample in [[.1,"lower"],[.22,"screen"],[glance-.1,"screen"],[glance+.1,"glance"],[glance+1.14,"glance"],[glance+1.16,"lower"],[glance+1.83,"lower"]]:
			frog.idle_age=sample[0]
			stage._pose(frog)
			var expression=stage._poses[sample[1]]
			_check(frog.frame==expression and frog.alpha==stage._alpha_cache[expression],"wrong phone pose or mask during "+sample[1])
			if sample[1]=="glance": _check(frog.lean*frog.direction<0.,"look-up movement must track the glance")
		frog.idle_age+=.02
		stage._pose(frog)
		_check(frog.frame==stage._tex[0],"phone returns to standing")
		stage._stop_idle(frog)
	_check(spans.size()>1,"phone reading duration should vary between idles")
	stage._rng.state=rng_state
	for frame in [53,206,410]:
		frog.laugh_time=frame/30.0
		frog.flip=frame!=206
		stage._laugh_pose(frog)
		var page:Image=stage.LAUGH_PAGES[frame/144].get_image()
		if page.is_compressed(): page.decompress()
		var hits:=0
		var unit:float=frog.size.y/183.0
		for row in range(6,218,14):
			for x in range(6,160,14):
				var pos:Vector2=frog.center+Vector2((x-79.5)*(-1 if frog.flip else 1),row-203.5)*unit
				var expected:=page.get_pixel(164*(frame%12)+2+x,222*((frame%144)/12)+2+row).a>0.42
				if expected: hits+=1
				_check((stage._actor_at(pos)==frog)==expected,"laugh atlas alpha mismatch on frame %d"%frame)
		_check(hits>5,"laughing frog has no solid pixels")


func _passing_regression() -> void:
	var pair:=_arrange([16,6],[115,173])
	var jumper=pair[0]
	jumper.motion=0.94
	jumper.vx=1390.0
	jumper.y=124.0
	stage._pose(jumper)
	_frames(1,0.08)
	_check(jumper.x>pair[1].x and jumper.impact_count==0 and pair[1].x==173.0,"reserved invisible landing slot")
	for direction in [1,-1]:
		var fast:=_arrange([16,16],[142,214] if direction==1 else [214,142])
		fast[0].motion=0.8
		fast[0].vx=direction*1880.0
		fast[0].spin=direction*8.0
		_frames(1,0.08)
		_check(fast[0].impact_count==1 and fast[1].impact_count==1,"fast hopper tunneled through another hopper")
		_check((fast[1].x-fast[0].x)*direction>0,"contact detected too late at high speed")
		_separated(fast)

func _ten_slots() -> void:
	stage.reset_session()
	stage._rng.seed = 12472
	stage.configure(864,200,"zh",false,false,0,0.2)
	stage.sync_cast([0,9,7,3,16,5,14,2,0,11],[0,6,8])
	var bodies:Array=stage._buddies
	_check(bodies.size()==10,"ten slots on the desktop")
	if bodies.size()!=10: return
	_check(stage.hit_rects().size()==13,"ten independent hit targets and three props")
	_separated(bodies)
	for i in bodies.size():
		var pet=bodies[i]
		pet.target=stage._right if i%2==0 else 0.
		pet.wait=0.
	for _tick in 600:
		_frames(1)
		_separated(bodies)
		for pet in bodies:
			_check(pet.x>=0. and pet.x<=stage._right and pet.box.has_area(),"ten slots on a narrow strip")
	var hits:=0
	for pet in bodies: hits+=pet.impact_count
	_check(hits>0,"ten pets can make contact")
	stage.replay(0)
	_frames(47)
	for pet in bodies: _check(pet.jump_offset>25.,"ten-way group jump")
	stage.configure(1440,900,"zh",false,false,0,0.2,true)
	_check(stage.hit_rects().size()==13,"all ten and all furniture in roam mode")
	_check(absf(bodies[0].floor_y-bodies[1].floor_y)>100.,"roam mode separates rows")
	stage.configure(1920,200,"zh",false,false,0,0.2)
	_check(stage.hit_rects().size()==13,"all ten return after roam mode")
	_separated(bodies)
	var old_actor=bodies[0]
	var mask=stage._alpha_cache[stage._tex[0]]
	stage.set_mood(0,"angry")
	stage._begin_laugh(old_actor)
	stage.celebrate(9)
	stage.replay(0)
	stage.furniture_positions["8"]=0.5
	stage.last_story=13
	stage._held=bodies[2]
	stage._dragging=true
	stage.reset_session()
	_check(stage._buddies.is_empty() and stage._actors.is_empty() and stage._scene<0 and stage.last_story<0,"reset clears theater and cast")
	_check(stage._furniture.is_empty() and stage.furniture_positions.is_empty() and stage._prop_boxes.is_empty(),"reset clears props and positions")
	_check(stage._held==null and not stage._dragging and stage._voice_owner==null and stage._puffs.is_empty(),"reset clears interactions")
	stage.sync_cast([0,9],[8])
	_frames(1)
	_check(stage._buddies[0]!=old_actor and stage.mood_of(0)=="calm" and stage._buddies[0].laugh_time<0.,"reset recreates fresh starters")
	_check(stage._alpha_cache[stage._tex[0]]==mask,"reset keeps cached masks")

func _run() -> void:
	stage = load("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.set_process(false)
	var atlas = load("res://scripts/atlas.gd").new()
	atlas.setup()
	stage.expressions=atlas.expressions
	stage.setup(atlas.pets, atlas.props, atlas.printer, ThemeDB.fallback_font)
	stage._rng.seed = 24680
	stage.silent = true
	await process_frame
	_pixel_regression()
	_real_frame_regression()
	_passing_regression()
	var duo = _arrange([2,2],[195,300])
	duo[0].target = 330.0
	duo[1].target = 170.0
	for i in 28:
		_frames(1)
		_separated(duo)
		if duo[0].impact_count > 0:
			break
	_check(duo[0].vx < 0 and duo[1].vx > 0, "head-on elastic response")
	_check(duo[0].vy > 0 and duo[1].vy > 0, "both pets should hop")
	_check(duo[0].impact_count == 1 and duo[1].impact_count == 1, "two-sided impact")
	_check(stage._puffs.size() >= 2 and stage._puffs[0].star, "star feedback")
	_check(duo[0].collider==duo[0].box and duo[0].alpha!=null,"collision follows the drawn rotation")
	# Immediate repeat contact dissipates energy and cannot spam the effect.
	duo[0].vx = 32.0
	duo[1].vx = -32.0
	_frames(5)
	_check(duo[0].impact_count == 1 and duo[1].impact_count == 1, "contact cooldown")
	_frames(30)
	_check(absf(duo[0].vx) < 0.1 and absf(duo[1].vx) < 0.1, "resting contacts jitter")
	var speeds := []
	for id in [6,17]:
		var pair = _arrange([2,id],[135,223])
		pair[0].motion = 0.8
		pair[0].vx = 220.0
		for i in 12:
			_frames(1)
			if pair[1].impact_count > 0:
				break
		speeds.append(pair[1].vx)
	_check(speeds[0] > speeds[1] and speeds[1] > 0.0, "mass should change transfer speed")
	# Exercise the real release path and a large frame step. A moving egg
	# should transfer the impact to a stationary queue, including the last pet.
	var line = _arrange([2,16,6,9],[90,163,208,277])
	stage._held = line[0]
	stage._dragging = true
	stage._last_move_ms = Time.get_ticks_msec()
	stage._thrown = Vector2(740.0, 0.0)
	stage._release(line[0].center)
	for k in 15:
		_frames(1,0.08)
		_separated(line)
	_check(line[1].impact_count >= 1 and line[3].impact_count >= 1, "thrown egg failed to transfer momentum")
	var reverse = _arrange([3,16,2],[310,380,463])
	reverse[2].motion = 0.92
	reverse[2].vx = -560.0
	for tick in 9:
		_frames(1,0.08)
		_separated(reverse)
	_check(reverse[0].impact_count > 0 and reverse[2].impact_count > 0, "reverse transfer")
	var vertical = _arrange([2,9],[260,268])
	vertical[0].motion = 0.95
	vertical[0].y = 34.0
	vertical[0].vy = -115.0
	_frames(1)
	_separated(vertical)
	_check(vertical[0].vx < 0 and vertical[1].vx > 0, "straight drop did not rebound")
	var held = _arrange([2,3],[190,260])
	stage._held = held[0]
	stage._last_move_ms = Time.get_ticks_msec()
	stage._dragging = true
	held[0].x = held[1].x
	var stationary_x: float = held[1].x
	_frames(1)
	_check(held[1].x == stationary_x and held[1].impact_count == 0, "drag swept other pets")
	stage._held = null
	stage._dragging = false
	var fixed = _arrange([2,9],[90,179])
	stage.sync_cast([2,9],[0])
	fixed[1].prop = 0
	fixed[1].use_time = 4.0
	fixed[0].vx=450.
	fixed[0].motion=.91
	_frames(21)
	_check(fixed[0].x>fixed[1].x and fixed[0].impact_count==0 and fixed[1].impact_count==0,"sofa guest blocked throw")
	_check(fixed[1].prop == 0 and fixed[1].use_time > 3.0, "collider evicted sofa visitor")
	_animation_contacts()
	for roaming in [false,true]:
		for skit in [false,true]:_performance_crossing(roaming,skit)
		var calm = _arrange([2,7],[170,250])
		stage.configure(1440 if roaming else 864,900 if roaming else 200,"zh",true,false,0,0.2,roaming)
		calm[0].vx = 420.0
		calm[0].motion = 1.0
		_frames(28)
		_check(calm[0].impact_count == 0 and stage._puffs.is_empty(), "quiet mode generated effects")
	var wandering = _arrange([2,6,3,7],[95,226,380,486])
	for b in wandering: b.wait = 0.05
	for n in 1800:
		_frames(1)
		_separated(wandering)
	var encounters := 0
	for b in wandering: encounters += b.impact_count
	_check(encounters > 0 and encounters < 130, "natural encounter frequency")
	_ten_slots()
	print("COLLISION TEST: two-way transfer, mass, thrown chain, cooldown, laughter, skits, focus, roaming, idle, ten pets and session reset. Idle reactions/min = ",encounters,". Failures: ",failures)
	stage.free()
	quit(1 if failures else 0)
