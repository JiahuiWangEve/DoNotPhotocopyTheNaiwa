extends SceneTree

var stage
var bank
var checks:=0
var failures:=0

func _init() -> void:
	_run.call_deferred()

func check(ok:bool, detail:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<15: printerr("POSE FAIL: ",detail)

func arrange(ids:Array,xs:Array) -> Array:
	stage.reset_session()
	stage.configure(864,200,"zh",false,false,0,0.)
	stage.sync_cast(ids,[])
	for i in ids.size():
		var b=stage._buddies[i]
		b.x=xs[i]
		b.target=b.x
		b.wait=80.
		stage._pose(b)
	return stage._buddies

func tick(n:=1):
	for i in n:
		var dt:=1./60.
		stage._clock+=dt
		stage._update_moods(dt)
		stage._advance_scene(dt)
		var steps:int=stage._contact_steps(dt)
		for j in steps: stage._simulate(dt/steps,dt/steps)

func verify_frame(b,texture):
	check(b.frame==texture,"wrong frame id %d"%b.id)
	check(b.alpha==stage._bitmap(texture),"wrong collision mask id %d"%b.id)
	check(b.box.is_equal_approx(b.collider),"visual bounds vs click bounds")
	check(stage._actor_at(b.center)==b,"opaque center should be clickable")

func check_mini_walk():
	for direction in [-1,1]:
		var b=arrange([1],[300.])[0]
		b.target=b.x+direction*180.
		var landings:=0
		for i in 300:
			var x:float=b.x
			var airborne:bool=b.y>0.
			tick()
			if (b.x-x)*direction>0.:
				if airborne and b.y==0.: landings+=1
				check(b.frame==bank.poses_by_name.mini_air,"mini walk pose flicker at frame %d, direction %d"%[i,direction])
		check(landings>=2,"mini must land repeatedly while still travelling")
		check(absf(b.target-b.x)<=1. and b.vx==0. and b.y==0.,"mini stopped on the floor")
		verify_frame(b,bank.pets[1])

func check_mini_falls():
	for direction in [-1,1]:
		for cause in ["impact","throw","wall"]:
			var b
			if cause=="impact":
				var pair:=arrange([6,1],[306.-direction*120.,306.])
				b=pair[1]
				b.direction=-direction
				pair[0].vx=direction*315.
				pair[0].motion=.95
			else:
				b=arrange([1],[306.])[0]
				b.direction=direction if cause=="wall" else -direction
				if cause=="wall":
					b.x=stage._fit_x(b,0. if direction<0 else stage._right)-direction*10.
				b.y=50.
				stage._pose(b)
				stage._held=b
				stage._dragging=true
				stage._thrown=Vector2(direction*560.,0.)
				stage._last_move_ms=Time.get_ticks_msec()
				stage._release(b.center)
			var expected:int=-direction if cause=="wall" else direction
			var frames:=0
			var travelled:=false
			for i in 165:
				tick()
				if b.vx*expected>1.: travelled=true
				if b.frame==bank.poses_by_name.mini_fall:
					frames+=1
					check(b.flip==(expected<0),"mini fall heading changed during %s toward %d"%[cause,expected])
				elif frames>0: break
			check(travelled and frames>30,"missing sustained %s fall toward %d"%[cause,expected])

func _run():
	bank=load("res://scripts/atlas.gd").new()
	bank.setup()
	stage=load("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.set_process(false)
	stage.expressions=bank.expressions
	stage.setup(bank.pets,bank.props,bank.printer,ThemeDB.fallback_font)
	stage.silent=true
	stage._rng.seed=9058
	var poses:Dictionary=bank.poses_by_name
	for i in [0,1,6]:
		var actor=arrange([i],[280.])[0]
		verify_frame(actor,bank.pets[i])
		actor.mood.set_mode("angry")
		tick(42)
		verify_frame(actor,poses[{0:"frog_fury",1:"mini_fury",6:"bean_fury"}[i]])
		check(actor.mood.shown=="angry" and actor.mood.intensity==1.,"full colour")
		actor.mood.set_mode("calm")
		tick(35)
		verify_frame(actor,bank.pets[i])
	for id in [0,1,2,6,16]:
		var actor=arrange([id],[250.])[0]
		actor.wait=0.
		actor.next_idle=0.
		tick()
		check(actor.idle_age>=0.,"automatic idle %d"%id)
		tick(21)
		if id==1: verify_frame(actor,poses.mini_heart)
		if id==0: verify_frame(actor,poses.screen)
		stage.configure(864,200,"zh",true,false,0,0.)
		tick()
		check(actor.idle_age<0. and actor.frame==bank.pets[id],"quiet cancellation")
	var junior=arrange([1],[210.])[0]
	stage.replay(0)
	tick(87)
	check(junior.jump_offset>10.,"family jump")
	verify_frame(junior,poses.mini_air)
	var pair:=arrange([6,1],[136.,306.])
	junior=pair[1]
	pair[0].vx=315.
	pair[0].motion=.95
	pair[0].spin=4.
	var saw_air:=false
	var saw_fall:=false
	for i in 170:
		tick()
		if junior.frame==poses.mini_air: saw_air=true
		if junior.frame==poses.mini_fall:
			saw_fall=true
			check(junior.box.size.x>junior.box.size.y and junior.y==0.,"lying flat on ground")
			check(junior.alpha==stage._bitmap(poses.mini_fall),"lying hitbox")
	check(saw_air and saw_fall,"collision transitions")
	verify_frame(junior,bank.pets[1])
	for id in [7,17]:
		var slime=arrange([id],[286.])[0]
		stage._wander(slime)
		check(absf(slime.target-slime.x)<=72. and slime.wait>=10.,"short relaxed crawl")
		tick(60)
		check(absf(slime.x-286.)<17.,"travel speed")
		slime.target=slime.x
		slime.wait=4.
		stage._collision_response(slime,60.,1,176.,true)
		tick(11)
		check(slime.squish.y<.86 and slime.squish.x>1.08,"elastic deformation")
		check(slime.collider.is_equal_approx(slime.box),"deformed mask")
		tick(12)
		check(slime.squish.y<.96,"slow release")
		tick(70)
		check(absf(slime.squish.y-1.)<.006,"settled")
	var pets:=arrange([14,0,1,6],[78.,174.,240.,544.])
	check(stage._bless(pets[0]),"nearby blessing")
	tick(1)
	var happy:=0
	for pet in pets:
		if pet.mood.mode=="happy":
			happy+=1
			check(not pet.mood.can_share,"no chain after blessing")
			if pet.id==0: check(pet.joy_laugh,"laughter connected")
	check(happy==1 and pets[3].mood.mode=="calm","one nearby recipient")
	stage.configure(864,200,"zh",true,false,0,0.)
	check(not stage._bless(pets[0]),"no blessings in focus")
	check_mini_walk()
	check_mini_falls()
	stage.free()
	print("Pose checks: %d, failures: %d"%[checks,failures])
	quit(1 if failures else 0)
