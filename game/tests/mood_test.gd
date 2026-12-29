extends SceneTree
## Headless behaviour regression. With a GPU, also compare the actual
## rendered colours of four instances of the same species side-by-side.
var stage
var errors := 0
var checks := 0
var bank=load("res://scripts/atlas.gd").new()
var zone:SubViewport
const MODES:=["calm","happy","angry","lazy"]

func _init()->void:
	_run.call_deferred()

func _check(ok:bool, label:String):
	checks+=1
	if not ok:
		errors+=1
		printerr("MOOD FAIL ",label)

func _tick(frames:int):
	for n in frames: stage._process(1./30.)

func _cast(ids:Array,xs:Array,props:=[],traits:=[]):
	stage._end_scene()
	stage.configure(1100,200,"zh",false,false,0,0.)
	stage.sync_cast([],[])
	stage.sync_cast(ids,props,traits)
	stage._puffs.clear()
	stage._next_story=1000.
	for i in ids.size():
		var b=stage._buddies[i]
		b.x=xs[i]
		b.target=b.x
		b.wait=100.
		b.direction=-1
		stage._pose(b)

func _tap(i:int,speed:=0.):
	var b=stage._buddies[i]
	stage._held=b
	stage._dragging=speed>0.
	stage._thrown=Vector2(speed,0.)
	stage._last_move_ms=Time.get_ticks_msec()
	stage._release(b.center)

func _roll(joy:bool) -> void:
	var sample:=RandomNumberGenerator.new()
	for value in 100:
		sample.seed=value
		if (sample.randf()<.20)==joy:
			stage._rng.seed=value
			return
	_check(false,"missing seed")

func _test_taps():
	var old_state:int=stage._rng.state
	for id in preload("res://scripts/model.gd").ACTIVE:
		_cast([id],[280.])
		var pet=stage._buddies[0]
		# Consecutive misses still lift the pet, with no third-tap fallback.
		for i in 4:
			_roll(false)
			_tap(0)
			_check(pet.mood.mode=="calm" and pet.vy>140.,"full jump without mood change %d"%id)
			if id in [0,5]:
				_check(pet.laugh_time>=0. and not pet.joy_laugh,"tap laugh on missed roll %d"%id)
			else:
				_check(pet.reaction>1.6,"tap reaction on missed roll %d"%id)
			if id!=0:
				_check(pet.message_time>1.4 and pet.message==stage.VOICES[id][0],"always speaks %d"%id)
		_tick(4)
		_check(pet.y>10.,"visible tap jump %d"%id)
		if id==18:
			_roll(true)
			_tap(0)
			_check(pet.message=="服务器繁忙" and pet.mood.mode=="happy","deepmilk first click precedes mood change")
			_tap(0)
			_check(pet.message=="我会稳稳地接住你~","deepmilk happy quote")
			pet.mood.set_mode("calm")
			_roll(false)
			_tap(0)
			_check(pet.message=="服务器繁忙","deepmilk calm again")
	_cast([9],[270.])
	var b=stage._buddies[0]
	var sample:=RandomNumberGenerator.new()
	stage._rng.seed=254
	var happy:=0
	for n in 1024:
		b.mood.set_mode("calm")
		sample.state=stage._rng.state
		var expected:=sample.randf()<.20
		_tap(0)
		_check((b.mood.mode=="happy")==expected,"independent 20 percent roll")
		if b.mood.mode=="happy": happy+=1
	_check(happy>150 and happy<265,"tap distribution")
	print("Seeded happy taps: ",happy,"/1024")
	b.mood.set_mode("calm")
	stage.configure(1100,200,"zh",true,false,0,0.)
	_roll(true)
	_tap(0)
	_check(b.mood.mode=="calm" and b.vy<100.,"quiet tap stays gentle")
	stage.configure(1100,200,"zh",false,false,0,0.)
	_roll(true)
	_tap(0,380.)
	_check(b.mood.mode=="calm","drag release cannot roll happy")
	stage._rng.state=old_state

func _test_single_tap_feedback():
	for id in [0,5,7]:
		_cast([id],[330.])
		var b=stage._buddies[0]
		_tick(20)
		_roll(false)
		for down in [true,false]:
			var e:=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=b.box.get_center()
			e.pressed=down
			stage._input(e)
		_tick(10)
		_check(b.mood.mode=="calm" and b.y>0.,"ordinary input starts feedback without happiness %d"%id)
		if id==7:
			_check(b.message=="很稳定" and b.message_time>1. and b.reaction>0.,"poop responds on the first tap")
			_tick(42)
			_check(b.message_time<=0. and b.reaction<=0.,"single tap bubble fades")
			continue
		var start:float=b.laugh_time
		_check(start>.30 and not b.joy_laugh,"single tap starts standalone laugh %d"%id)
		_roll(false)
		_tap(0)
		_check(b.laugh_time==start and b.mood.mode=="calm","second missed roll keeps the frame")
		var duration:float=stage.LAUGH_DURATION if id==0 else stage.PUP_DURATION
		_tick(floori(duration*30.)-12)
		_check(b.laugh_time>duration-.15 and not b.joy_laugh,"standalone laugh completes round trip")
		_tick(5)
		_check(b.laugh_time<0. and b.mood.mode=="calm","single tap returns to standing")
		_roll(false)
		_tap(0)
		_tick(38)
		start=b.laugh_time
		_roll(true)
		_tap(0)
		_check(b.joy_laugh and b.mood.mode=="happy" and is_equal_approx(start,b.laugh_time),"promotion to happy preserves frame")
		_tick(2)
		_check(absf(b.laugh_time-start-2./30.)<.001,"laugh keeps moving after promotion")
		_cast([id],[330.])
		stage.configure(1100,200,"zh",true,false,0,0.)
		_tap(0)
		b=stage._buddies[0]
		_check(b.laugh_time<0. and b.message_time<=0.,"quiet focus stays quiet")

func _test_cheerful_contagion():
	var saved:int=stage._rng.state
	_cast([9,9],[200.,310.],[],[0,1])
	var source=stage._buddies[0]
	var guest=stage._buddies[1]
	var sample:=RandomNumberGenerator.new()
	stage._rng.seed=185
	var caught:=0
	for n in 1000:
		# Independent happy episodes of the same individual, including
		# secondary happiness that cannot use the normal one-hop spread.
		source.mood.set_mode("calm")
		guest.mood.set_mode("calm")
		guest.mood.quiet_time=0.
		stage._update_moods(.02)
		source.mood.set_mode("happy",18.,n%2==0)
		sample.state=stage._rng.state
		var expected:=sample.randf()<.5
		stage._update_moods(.02)
		_check((guest.mood.mode=="happy")==expected,"50 percent chance per happy episode")
		if guest.mood.mode=="happy":
			caught+=1
			continue
		# Stay close, leave, then return during the ordinary 1.6–6s window.
		stage._update_moods(.1)
		guest.x=620.
		stage._update_moods(1.5)
		guest.x=310.
		stage._update_moods(.1)
		_check(stage._rng.state==sample.state and guest.mood.mode=="calm","a miss gets neither a reroll nor ordinary guaranteed spread")
	_check(caught>440 and caught<560,"seeded cheerful contagion distribution")
	print("Cheerful contagion in seeded run: ",caught,"/1000")

	# Two twins are separate sources. Force a miss from the first, then
	# move the other into range vertically while the first is still happy.
	_cast([9,9,0],[200.,200.,310.],[],[0,0,1])
	stage.configure(1100,800,"zh",true,false,0,0.,true)
	source=stage._buddies[0]
	var twin=stage._buddies[1]
	guest=stage._buddies[2]
	# Entering the desktop layout assigned new home positions.
	source.x=200.
	twin.x=200.
	guest.x=310.
	source.floor_y=300.
	twin.floor_y=650.
	guest.floor_y=300.
	source.mood.set_mode("happy",18.,false)
	twin.mood.set_mode("happy",18.,false)
	_roll(true)
	var before:int=stage._rng.state
	stage._update_moods(.1)
	_check(stage._rng.state==before and guest.mood.mode=="calm","quiet focus pauses social rolls")
	stage.configure(1100,800,"zh",false,false,0,0.,true)
	for seed_value in 100:
		sample.seed=seed_value
		if sample.randf()>=.5:
			stage._rng.seed=seed_value
			break
	stage._update_moods(.02)
	_check(stage._rng.state==sample.state and guest.mood.mode=="calm","distant twin cannot trigger a second roll")
	twin.floor_y=350.
	_roll(true)
	stage._update_moods(.02)
	_check(guest.mood.mode=="happy","a second nearby happy individual can trigger a fresh roll")
	stage._simulate(.02,.02)
	_check(guest.joy_laugh,"a cheerful frog starts its own laugh")
	stage._rng.state=saved

func _test_hot_contacts():
	var saved:int=stage._rng.state
	var sample:=RandomNumberGenerator.new()
	_cast([2,9],[240.,294.],[],[0,2])
	var normal=stage._buddies[0]
	var hot=stage._buddies[1]
	var count:=0
	var normal_count:=0
	for n in 1024:
		var initial:String=["calm","happy","lazy","angry"][n%4]
		normal.mood.set_mode("calm")
		hot.mood.set_mode(initial)
		hot.mood.remaining=7.
		sample.seed=n
		stage._rng.seed=n
		var ordinary:=sample.randf()<.03
		var expected:=initial=="angry" or sample.randf()<(.90 if initial=="lazy" else .10)
		# Simulate a pressed pair, including extra solver iterations, at zero speed.
		for rep in 3:
			normal.x=240.
			hot.x=294.
			for b in [normal,hot]:
				b.previous_x=b.x
				stage._pose(b)
			stage._resolve_contacts(1./120.)
			_check(stage._rng.state==sample.state,"exactly one roll per new contact and none when already angry")
			_check((hot.mood.mode=="angry")==expected and (normal.mood.mode=="angry")==ordinary,"independent contact reaction")
		if ordinary:
			normal_count+=1
			_check(normal.mood.remaining==11. and not normal.mood.can_share,"ordinary bump anger is local")
		if initial=="angry": _check(hot.mood.remaining==7.,"ongoing anger not refreshed")
		elif expected:
			_check(hot.mood.remaining==18. and not hot.mood.can_share,"hot contact is local")
			if initial!="lazy":count+=1
		elif initial=="lazy":_check(hot.mood.mode=="calm","wake miss doesn't also roll for awake anger")
		else:_check(hot.mood.mode==initial,"ordinary contact miss preserves the mood")
		hot.x=520.
		stage._pose(hot)
		stage._resolve_contacts(1./120.)
	_check(count>24 and count<80,"awake hothead distribution")
	_check(normal_count>10 and normal_count<55,"normal contact distribution")
	print("Bump anger in seeded run: normal ",normal_count,"/1024, hotheaded ",count,"/512")
	# Only physical contact counts. Neither a direct wake nor an excluded pair can roll.
	_cast([2,2],[150.,160.],[],[2,2])
	var a=stage._buddies[0]
	var b=stage._buddies[1]
	var before:int=stage._rng.state
	a.use_time=2.
	stage._resolve_contacts(.03)
	_check(stage._rng.state==before,"furniture has no bump rolls")
	a.use_time=0.
	stage._resolve_contacts(.03)
	_check(stage._rng.state==before,"finish passing through without anger")
	_cast([2,2],[150.,160.],[],[2,2])
	before=stage._rng.state
	sample.state=before
	var first:=sample.randf()<.10
	var second:=sample.randf()<.10
	stage._resolve_contacts(.03)
	_check(stage._rng.state==sample.state and (stage.mood_of(0)=="angry")==first and (stage.mood_of(1)=="angry")==second,"two hotheads of one species roll independently")
	stage._rng.state=saved

func _test_traits():
	var old_state:int=stage._rng.state
	_cast([9,9,9,9],[120.,320.,520.,720.],[],[0,1,2,3])
	var original:Array=stage._buddies.duplicate()
	stage.sync_cast([9,9,9,9],[],[2,3,0,1])
	for i in 4:
		_check(stage._buddies[i]==original[(i+2)%4],"same species follows the matching personality")
	stage.sync_cast([9,9],[],[99])
	_check(stage._buddies[0]==original[0] and stage._buddies[1].trait_id==0,"missing or unknown personality")
	var sample:=RandomNumberGenerator.new()
	_cast([9],[300.],[],[1])
	var happy=stage._buddies[0]
	for n in 256:
		happy.mood.set_mode("calm")
		sample.seed=n
		stage._rng.seed=n
		_tap(0)
		var expected:=sample.randf()<.60
		_check((happy.mood.mode=="happy")==expected and happy.vy>140.,"cheerful tap")
		if expected: _check(happy.mood.remaining==27.,"cheerful joy length")
	_cast([9],[300.],[],[2])
	var hot=stage._buddies[0]
	for n in 256:
		sample.seed=n
		stage._rng.seed=n
		hot.mood.set_mode("lazy")
		stage._wake(hot,true)
		var expected:=sample.randf()<.90
		_check((hot.mood.mode=="angry")==expected,"hotheaded contact")
		if expected: _check(hot.mood.remaining==18. and not hot.mood.can_share,"hotheaded anger length")
		hot.mood.set_mode("lazy")
		stage._wake(hot)
		_check(hot.mood.mode=="calm","hotheaded pet woken directly")
	for nature in [0,3]:
		_cast([9],[300.],[],[nature])
		var pet=stage._buddies[0]
		for n in 256:
			sample.seed=n
			stage._rng.seed=n
			pet.mood.set_mode("calm")
			pet.mood.quiet_time=0.
			pet.target=pet.x
			stage._wander(pet)
			var chose_idle:=sample.randf()<(.56 if nature==3 else .28)
			var nap:=chose_idle and sample.randf()<(.75 if nature==3 else .5)
			_check((pet.mood.mode=="lazy")==nap,"14 or 42 percent nap")
			if nap: _check(pet.mood.remaining==(16. if nature==3 else 8.),"nap length")
	for id in [7,17]:
		_cast([id],[300.],[],[3])
		var slug=stage._buddies[0]
		for n in 64:
			slug.mood.set_mode("calm")
			slug.mood.quiet_time=0.
			stage._wander(slug)
			_check(slug.nap_after_crawl and slug.mood.mode=="calm","nap deferred until crawl ends")
			slug.x=slug.target
			sample.seed=n
			stage._rng.seed=n
			stage._live(slug,.01)
			_check((slug.mood.mode=="lazy")==(sample.randf()<.42) and not slug.nap_after_crawl,"one nap roll per crawl")
	_cast([0],[310.],[],[1])
	var frog=stage._buddies[0]
	_roll(true)
	_tap(0)
	_check(frog.mood.remaining==42.5,"extended frog laugh")
	var last:=0
	var still:=0
	for frame in 1274:
		_tick(1)
		var now:int=stage._laugh_frame(frog.laugh_time)
		still=still+1 if now==last else 0
		_check(frog.joy_laugh and absi(now-last)<=1 and still<3,"smooth extended laugh at %d"%frame)
		last=now
	_tick(2)
	_check(last<=1 and frog.laugh_time<0.,"extended laugh returns upright")
	stage._rng.state=old_state

func _test_wake():
	_cast([9,2],[160,389])
	var sleepy=stage._buddies[0]
	stage.set_mood(0,"lazy")
	_tick(18)
	_check(sleepy.sleep and sleepy.mood.intensity>.98,"asleep before tap")
	_roll(false)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=sleepy.center
		stage._input(e)
		_check(not sleepy.sleep and sleepy.mood.mode!="lazy" and sleepy.mood.shown!="lazy","tap wakes on press")
	_check(sleepy.mood.mode=="calm" and sleepy.vy>150.,"one tap wakes and jumps without forcing happiness")
	for action in ["walk","throw","sofa","both"]:
		_cast([2,9],[133,293],[0] if action=="sofa" else [])
		var mover=stage._buddies[0]
		sleepy=stage._buddies[1]
		if action=="sofa":
			stage._walk_to_prop(sleepy,0)
			sleepy.x=sleepy.target
			mover.x=sleepy.x-145
			mover.target=mover.x
		else: stage.set_mood(1,"lazy")
		_tick(15)
		_check(sleepy.mood.mode=="lazy" and sleepy.sleep,action+" stays asleep without contact")
		if action=="both":
			stage.set_mood(0,"lazy")
			mover.x=sleepy.x-15
		elif action=="throw": _tap(0,745.)
		else: mover.target=sleepy.x
		for frame in 100:
			_tick(1)
			if sleepy.mood.mode!="lazy":break
		if action=="sofa":
			_check(sleepy.sleep and sleepy.mood.mode=="lazy" and sleepy.use_time>0. and sleepy.prop==0,"passer woke sofa guest")
			_check(mover.impact_count==0 and absf(mover.x-sleepy.x)<2.,"sofa blocked a walker")
			continue
		_check(sleepy.mood.mode in ["calm","angry"] and not sleepy.sleep and sleepy.mood.shown==sleepy.mood.mode,action+" woke sleeper")
		if action=="both":_check(mover.mood.mode in ["calm","angry"],"both touched sleepers wake")
		_tick(6)
		_check(not sleepy.sleep and sleepy.prop==-1 and sleepy.use_time<=0.,action+" cannot immediately fall asleep again")

func _test_wake_chance():
	_cast([2,9],[240.,294.])
	var mover=stage._buddies[0]
	var sleeper=stage._buddies[1]
	var before:int=stage._rng.state
	stage._rng.seed=9318
	var angry:=0
	for i in 256:
		sleeper.mood.set_mode("lazy")
		mover.x=240.
		sleeper.x=294.
		for b in [mover,sleeper]:
			b.previous_x=b.x
			stage._pose(b)
		stage._resolve_contacts(1./60.)
		_check(sleeper.mood.mode in ["calm","angry"],"physical contact wakes on first touch")
		if sleeper.mood.mode=="angry": angry+=1
		var after:int=stage._rng.state
		stage._wake(sleeper,true)
		_check(stage._rng.state==after,"repeated contact cannot roll twice")
		sleeper.mood.set_mode("lazy")
		stage._wake(sleeper)
		_check(stage._rng.state==after and sleeper.mood.mode=="calm","direct wake is always calm")
	_check(angry>48 and angry<107,"seeded wake distribution %d/256"%angry)
	print("Angry wake-ups in seeded run: ",angry,"/256")
	stage._rng.state=before

func _test_pup_loop():
	_cast([5],[280.])
	var dog=stage._buddies[0]
	dog.mood.set_mode("happy")
	var indices:Array[int]=[]
	var holds:={}
	for i in range(stage.PUP_LOOP_CS*2):
		dog.mood.elapsed=stage.PUP_SETTLE+(i+.25)/(100.*stage.PUP_SPEED)
		dog.mood.remaining=18.-dog.mood.elapsed
		stage._sync_joy_laugh(dog)
		var n:int=stage._pup_frame(dog.laugh_time)
		if indices.is_empty() or indices.back()!=n: indices.append(n)
		holds[n]=holds.get(n,0)+1
	var sequence:=range(28)+range(26,0,-1)
	_check(indices==sequence+sequence,"two seamless forward/reverse cycles")
	for n in 28:
		var end:int=stage.PUP_TIMES[n+1] if n<27 else stage.PUP_CLIP_CS
		_check(holds.get(n,0)==(end-stage.PUP_TIMES[n])*(2 if n in [0,27] else 4),"preserve GIF delay at %d"%n)
	_check(stage.PUP_LOOP>3.5 and stage.PUP_LOOP<3.6,"faster dog laugh cycle")

func _test_joy():
	for id in [0,5]:
		_cast([id,id],[235,590])
		var b=stage._buddies[0]
		_roll(true)
		_tap(0)
		_check(b.joy_laugh and b.mood.mode=="happy" and stage.mood_of(1)=="calm","first tap may start one twin laughing")
		_tick(4)
		_check(b.y>12. and b.joy_laugh,"first tap jumps even while starting laugh")
		_tick(23)
		var pos:float=b.laugh_time
		var remaining:float=b.mood.remaining
		for i in 4:
			for down in [true,false]:
				var e:=InputEventMouseButton.new()
				e.button_index=MOUSE_BUTTON_LEFT
				e.pressed=down
				e.position=b.box.get_center()
				stage._input(e)
				_check((stage._held==b)==down,"tap received on laughing body")
		_check(b.laugh_time==pos and b.mood.remaining==remaining,"repeated taps keep position and duration")
		_tick(4)
		_check(b.y>12. and absf(b.laugh_time-pos-4./30.)<.0001,"tap during laughter jumps without resetting frames")
		pos=b.laugh_time
		remaining=b.mood.remaining
		stage.configure(1100,200,"zh",true,false,0,0.)
		_tick(15)
		_check(b.laugh_time<0 and b.mood.remaining==remaining,"focus suspends laughter")
		stage.configure(1100,200,"zh",false,false,0,0.)
		_tick(1)
		_check(absf(b.laugh_time-pos-1./30.)<.0001,"focus resumes same point")
		var frames:={}
		var elapsed_frames:=0
		while b.mood.mode=="happy" and elapsed_frames<900:
			_check(b.joy_laugh and b.laugh_time>=0.,"continuous happy playback")
			if id==5:
				var n:int=stage._pup_frame(b.laugh_time)
				if n>=0:
					frames[n]=true
					_check(b.pixel_region==stage._pup_uv(n) and stage._actor_at(b.box.get_center())==b,"current dog frame and collider")
			_tick(1)
			elapsed_frames+=1
		if id==5:_check(frames.size()==28,"all variable-delay GIF frames")
		_check(not b.joy_laugh and b.laugh_time<0. and b.mood.mode=="calm","standing on mood exit")
	_cast([0,5],[230,365])
	_roll(true)
	_tap(0)
	_tick(53)
	_check(stage._buddies[1].joy_laugh,"shared happiness also starts laughing")
	_cast([5],[450],[10])
	var guest=stage._buddies[0]
	stage._walk_to_prop(guest,0)
	guest.x=guest.target
	_tick(3)
	_check(guest.joy_laugh,"record player also starts laughing")

func _impact(mode:String) -> Vector2:
	_cast([2,2],[225,273])
	var a=stage._buddies[0]
	var b=stage._buddies[1]
	if mode=="charge":a.mood.set_mode("angry")
	if mode=="passive":b.mood.set_mode("angry")
	a.previous_x=a.x
	b.previous_x=b.x
	a.vx=100.
	stage._resolve_contacts(.0333)
	_check(b.impact_count==1 and b.hard_landing==(mode=="charge"),"one impact "+mode)
	return Vector2(b.vx,b.vy)

func _run():
	bank.setup()
	zone=SubViewport.new()
	zone.size=Vector2i(1024,540)
	root.add_child(zone)
	var backdrop:=ColorRect.new()
	backdrop.size=zone.size
	backdrop.color=Color("f3eadb")
	zone.add_child(backdrop)
	stage=load("res://scripts/stage.gd").new()
	zone.add_child(stage)
	stage.silent=true
	stage.set_process(false)
	stage.expressions=bank.expressions
	stage.setup(bank.pets,bank.props,bank.printer,ThemeDB.fallback_font)
	stage._rng.seed=516
	await process_frame
	_cast([9,9,9,9],[90,214,350,466])
	_check(not stage.set_mood(-1,"lazy") and not stage.set_mood(4,"lazy"),"invalid slots")
	_check(not stage.set_mood(0,"bad-key") and stage.mood_of(4)=="calm","invalid mode")
	_roll(true)
	_tap(0)
	_check(stage.mood_of(0)=="happy" and stage.mood_of(1)=="calm","independent taps")
	_tick(60)
	_check(stage.mood_of(1)=="happy" and stage.mood_of(2)=="calm","local cheer")
	_tick(60)
	_check(stage.mood_of(2)=="calm" and stage.mood_of(3)=="calm","do not recursively infect")
	_check(not stage._buddies[1].mood.can_share,"one hop only")
	_cast([9],[200])
	_tap(0,370.)
	_check(stage.mood_of(0)=="calm","one toss only")
	_tick(15)
	_tap(0,400.)
	_check(stage.mood_of(0)=="angry","second strong toss")
	_cast([2,9,9],[140,264,510])
	stage.set_mood(0,"angry")
	_tick(30)
	_check(stage._buddies[0].x>155.,"angry pursuit")
	_tick(16)
	_check(stage.mood_of(1)=="angry" and stage.mood_of(2)=="calm","real impact passes anger")
	_check(not stage._buddies[1].mood.can_share,"anger limited")
	for prop in 12:
		_cast([0],[180],[prop])
		var b=stage._buddies[0]
		stage.set_mood(0,"angry")
		stage._walk_to_prop(b,0)
		b.x=b.target
		_tick(2)
		if prop==7:
			_check(stage.mood_of(0)=="angry" and b.use_time>0.,"desk preserves previous mood until done")
			b.use_time=.005
			_tick(2)
			_check(stage.mood_of(0) in ["lazy","happy","angry"] and b.prop<0,"desk result only on completion")
			continue
		var expected: String="lazy" if prop in [0,9] else ("happy" if prop in [1,4,10,11] else "calm")
		_check(stage.mood_of(0)==expected or (prop==2 and stage.mood_of(0)=="angry"),"furniture "+str(prop))
	_cast([7],[180],[6])
	var guest=stage._buddies[0]
	stage._walk_to_prop(guest,0)
	guest.x=guest.target
	_tick(3)
	stage.set_mood(0,"angry")
	_tick(25)
	_check(stage._seat_index(guest)==0 and guest.use_time>0,"box guest not interrupted")
	_cast([0],[490])
	var frog=stage._buddies[0]
	_roll(true)
	_tap(0)
	_tick(30)
	_tick(395)
	_check(stage._laugh_frame(frog.laugh_time)==423 and frog.x==490.,"laugh uninterrupted")
	_tick(426)
	_check(frog.laugh_time<0.,"laugh ended")
	_cast([16,6],[310,610])
	stage.set_mood(0,"lazy")
	stage.set_mood(1,"happy")
	# Isolate the mood timers from random walks and incidental wake-ups.
	for pet in stage._buddies: pet.wait=100.
	_tick(30)
	_check(stage._buddies[0].sleep and stage._buddies[1].y>0.,"sleep vs. skipping")
	var left:float=stage._buddies[1].mood.remaining
	stage.configure(1100,200,"zh",true,false,0,0.)
	_tick(120)
	_check(stage._buddies[1].mood.remaining==left and stage._buddies[1].mood.intensity==0.,"quiet fades and pauses")
	stage.configure(1100,200,"zh",false,false,0,0.)
	_tick(18)
	_check(stage._buddies[1].mood.intensity>.95,"quiet resume")
	_tick(735)
	_check(stage.mood_of(0)=="calm" and stage.mood_of(1)=="calm","natural expiry")
	_test_taps()
	_test_single_tap_feedback()
	_test_cheerful_contagion()
	_test_hot_contacts()
	_test_wake()
	_test_wake_chance()
	_test_pup_loop()
	_test_joy()
	_test_traits()
	var base:=_impact("calm")
	var angry:=_impact("charge")
	var passive:=_impact("passive")
	_check(angry.x>base.x*1.3 and angry.y>base.y*1.2 and base==passive,"angry attacker only")
	print("Impact velocity normal ",base," charge ",angry)
	if DisplayServer.get_name()!="headless":
		await _render()
	print("MOOD TEST: ",checks," checks, ",errors," failures")
	zone.free()
	quit(errors)

func _render():
	zone.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var ui:=SystemFont.new()
	ui.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","DengXian"])
	ui.font_weight=700
	# One real press and release per character, all three mood rolls missed.
	var output:=OS.get_environment("MILKYFROG_VERIFY")
	zone.size=Vector2i(816,332)
	stage._font=ui
	_cast([0,7,5],[80.,240.,400.])
	stage.scale=Vector2(1.7,1.7)
	_tick(35)
	stage._laugh_voice.volume_db=-80.
	stage.silent=false
	for b in stage._buddies:
		_roll(false)
		for down in [true,false]:
			var e:=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=stage.get_global_transform_with_canvas()*b.box.get_center()
			e.pressed=down
			stage._input(e)
		_check(b.mood.mode=="calm" and b.vy>0.,"render ordinary first click")
	_check(stage._voice_owner==stage._buddies[0] and stage._laugh_voice.playing,"standalone click starts laugh audio after idle")
	stage.silent=true
	_tick(27)
	stage.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	if not output.is_empty():zone.get_texture().get_image().save_png(output.path_join("Milkyfrog-Tap.png"))
	zone.size=Vector2i(1024,540)
	for i in 4:
		var title:=Label.new()
		title.add_theme_font_override("font",ui)
		title.add_theme_font_size_override("font_size",24)
		title.add_theme_color_override("font_color",Color("504333"))
		title.text=["平静","快乐","愤怒","懒惰"][i]
		title.size=Vector2(256,50)
		title.position=Vector2(256*i,21)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		zone.add_child(title)
	for row in 2:
		if row==1:
			stage=load("res://scripts/stage.gd").new()
			zone.add_child(stage)
			stage.silent=true
			stage.set_process(false)
			stage.expressions=bank.expressions
			stage.setup(bank.pets,bank.props,bank.printer,ui)
		var id:=0 if row==0 else 9
		_cast([id,id,id,id],[80.,240.,400.,560.])
		stage.position=Vector2(0.,row*210.-34.)
		stage.scale=Vector2(1.6,1.6)
		for i in 4:
			stage.set_mood(i,MODES[i])
			stage._buddies[i].phase=1.
		_tick(31)
		for i in 4:
			var b=stage._buddies[i]
			b.direction=-1
			b.x=80.+160.*i
			stage._pose(b)
		stage.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var scene:=zone.get_texture().get_image()
	if not output.is_empty(): scene.save_png(output.path_join("Milkyfrog-Moods.png"))
	var angry:=scene.get_pixel(640,215)
	var lazy:=scene.get_pixel(896,439)
	_check(angry.r-angry.g>.3,"red palette")
	_check(lazy.b>lazy.r+.1,"blue palette")
