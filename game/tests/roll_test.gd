extends SceneTree

# Headless regression for the two rolls and the long idle leap. No user profile.
var stage
var failures := 0
var checks := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok:bool, reason:String) -> void:
	checks+=1
	if not ok:
		if failures<12: printerr("TRICK FAIL ",reason)
		failures+=1

func _arrange(ids:Array, width:int) -> void:
	stage.reset_session()
	stage.configure(width,200,"zh",false,false,0,0.)
	stage.sync_cast(ids,[])
	for pet in stage._buddies:
		pet.wait=90.
		pet.target=pet.x
		stage._pose(pet)

func _step(dt:float) -> void:
	stage._clock+=dt
	var count:int=stage._contact_steps(dt)
	for i in count: stage._simulate(dt/count,dt/count)

func _inside(b) -> void:
	_check(b.box.position.x>=-.01 and b.box.end.x<=stage._right+.01,"sprite over side edge")
	_check(b.box.position.y>=-.01 and b.box.end.y<=stage._height+.01,"sprite over top or bottom edge")

func _roll(id:int,side:int) -> void:
	_arrange([id],864)
	var b=stage._buddies[0]
	var start:float=stage._fit_x(b,0. if side<0 else stage._right) if side else b.x
	b.x=start
	b.target=start
	stage._pose(b)
	_check(stage._start_idle(b),"begin roll")
	var turn:=0.
	var last:=0.
	for tick in 130:
		_step(1./75.)
		if b.idle_age<0.: break
		_inside(b)
		turn+=wrapf(b.lean-last,-PI,PI)
		last=b.lean
		_check(is_equal_approx(b.x,start),"roll moves along the desk")
		_check(absf(b.box.end.y-stage._ground)<.1,"rotated lower edge must stay on the floor")
		# Verify the contact line against actual opaque pixels in the rendered pose.
		var solid:=false
		for x in range(floori(b.box.position.x),ceili(b.box.end.x)):
			if stage._solid(b,b.to_pixel*Vector2(x+.5,stage._ground-1.25)):
				solid=true
				break
		_check(solid,"rotated art floats above its shadow")
	_check(absf(absf(turn)-TAU)<.02,"roll must turn exactly once")
	_check(b.idle_age<0 and absf(b.roll)<.001 and absf(b.lean)<.04,"return upright")

func _open_jump(width:int,side:int,dt:float) -> void:
	_arrange([16],width)
	var b=stage._buddies[0]
	b.x=52. if side>0 else stage._right-52.
	b.target=b.x
	stage._pose(b)
	var start:float=b.x
	var previous:float=b.x
	_check(stage._start_idle(b),"open takeoff")
	var flight:float=b.idle_span-stage.LEAP_PREP-stage.LEAP_SETTLE
	var crouched:=false
	var landed:=false
	var frames_in_flight:=0
	for i in 360:
		_step(dt)
		_inside(b)
		if b.idle_age<0.: break
		if b.idle_age<stage.LEAP_PREP:
			crouched=crouched or b.squish.y<.9
			_check(absf(b.box.end.y-stage._ground)<.1,"feet must stay planted during wind-up")
		elif b.y>.001:
			frames_in_flight+=1
			var u:float=(b.idle_age-stage.LEAP_PREP)/flight
			_check((b.x-previous)*side>0. and b.vx*side>0.,"airborne without forward motion")
			_check(absf(b.x-lerpf(start,b.trick_destination,u))<.02,"uneven horizontal speed in clear air")
			_check(absf(b.y-4.*stage._leap_apex(b)*u*(1.-u))<.02,"wrong height")
			_check(not landed,"vertical bounce after touchdown")
		elif b.idle_age>=stage.LEAP_PREP+flight:
			landed=true
			_check(absf(b.box.end.y-stage._ground)<.1,"landing absorption above floor")
		previous=b.x
	_check(crouched and landed and frames_in_flight>8,"missing phase in long jump")
	_check(absf(b.x-b.trick_destination)<.01 and b.squish==Vector2.ONE,"not settled at destination")
	b.target=b.x-side*120.
	b.wait=10.
	_step(dt)
	_check(b.vy>0. and (previous-b.x)*side>0. and -b.vx*side>=90.,"short hop must push forwards on frame one")

func _leap(width:int,side:int,dt:float) -> void:
	_arrange([16,6,2,9,7,0,11,5,1,3],width)
	var b=stage._buddies[0]
	var start:float=stage._fit_x(b,0. if side>0 else stage._right)
	b.x=start
	b.target=start
	stage._pose(b)
	for i in range(1,10):
		var other=stage._buddies[i]
		other.x=stage._right*(.12+(i-1)*.095)
		other.target=other.x
		stage._pose(other)
	for _i in 8: _step(1./60.)
	_check(stage._start_idle(b),"launch with ten pets")
	var peak:=0.
	var last:=start
	for i in 190:
		_check(stage._contact_steps(dt)<=12,"long leap exceeded the step budget")
		_step(dt)
		_inside(b)
		peak=maxf(peak,b.y)
		_check((b.x-last)*side>=-.01,"reversed mid-flight")
		_check(absf(b.x-last)<stage._right*2.55*dt+.05,"skipped a section of the arc")
		last=b.x
		if b.idle_age<0.: break
	_check(absf(b.x-start)>.87*stage._right,"did not reach the opposite end")
	_check(b.impact_count==0,"struck a neighbour at x=%.1f, y=%.1f on the %dpx strip heading %d"%[b.x,b.y,width,side])
	_check(peak>=139. and b.idle_age<0 and b.y<.01 and absf(b.vy)<.01,"clean takeoff and landing")

func _intercept() -> void:
	_arrange([16,2],980)
	var jumper=stage._buddies[0]
	var visitor=stage._buddies[1]
	jumper.x=28.
	jumper.target=28.
	stage._pose(jumper)
	_check(stage._start_idle(jumper),"launch for collision")
	for i in 180:
		_step(1./60.)
		if jumper.y>130.:
			visitor.x=jumper.trick_destination
			visitor.target=visitor.x
			stage._pose(visitor)
		if jumper.idle_age<0.: break
	_check(jumper.impact_count>0 and visitor.impact_count>0,"landing spot cannot be reserved")
	_check(jumper.idle_age<0. and jumper.y>15.,"collision interrupted the leap in midair")
	_check(stage._alpha_contact(jumper,visitor).x==0,"landing overlap")

func _run() -> void:
	stage=load("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.set_process(false)
	var atlas=load("res://scripts/atlas.gd").new()
	atlas.setup()
	stage.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	stage._rng.seed=826335
	stage.silent=true
	for id in [2,6]:
		for side in [0,-1,1]: _roll(id,side)
	for w in [864,1920,3840]:
		for side in [-1,1]:
			for dt in [1./30.,1./60.,1./144.]: _open_jump(w,side,dt)
			_leap(w,side,.075 if side==-1 else 1./60.)
	_intercept()
	stage.free()
	print("Roll and leap checks: %d, failures: %d"%[checks,failures])
	quit(1 if failures else 0)
