extends "res://tests/social_test.gd"

func _joy_wave():
	var members:=_arrange([9,6,0])
	# The third listener is outside the original radius. A single source
	# can't reach it, even if the scene happens to update from left to right.
	for i in 3:
		var b=members[i]
		b.x=80.+135.*i
		b.target=b.x
		b.trait_id=s.Temper.Trait.CHEERFUL
		s._pose(b)
	var source=members[0]
	source.mood.set_mode("happy",14.)
	for i in 100:
		var state:int=s._rng.state
		var one:float=s._rng.randf()
		var two:float=s._rng.randf()
		if one<.5 and two<.5:
			s._rng.state=state
			break
	s._update_moods(.02)
	_check(members[1].mood.mode=="happy" and members[2].mood.mode=="calm","joy propagated in a single step")
	s._update_moods(.60)
	_check(members[2].mood.mode=="happy","second hop outside source radius")
	_check(rewards.size()==1 and rewards[0].kind=="giggles" and rewards[0].ids==[9,6,0],"giggles discovery")
	for i in 40:_step()
	_check(rewards.size()==1 and members[2].joy_laugh,"second link laughs once")

func _wake_race(roam:bool):
	var cast:=_arrange([9,1,6],roam)
	for i in 3:
		var b=cast[i]
		b.x=80.+i*175.
		b.target=b.x
		if roam:
			b.floor_y=270.+i*80.
			b.goal_y=b.floor_y
		b.mood.set_mode("lazy",25.)
		s._pose(b)
	for j in 100:
		var state:int=s._rng.state
		if s._rng.randf()<.30:
			s._rng.state=state
			break
	s._wake(cast[0],true)
	_check(s._is_runner(cast[0]),"woken sleeper starts running")
	for frame in 149:
		_step()
		if cast[2].relay_hops==2:break
	_check(cast[2].relay_hops==2 and cast[2].mood.mode=="angry","two actual wake-up contacts in roam="+str(roam))
	_check(rewards.size()==1 and rewards[0].kind=="relay","one relay reward")
	_check(not s._is_runner(cast[1]),"baton handed on")

func _active_god():
	var actors:=_arrange([14,9,6],true)
	actors[0].x=50.
	actors[1].x=1180.
	actors[2].x=865.
	for b in actors:
		b.target=b.x
		if b.id!=14:b.mood.set_mode("angry",18.)
		s._pose(b)
	for j in 50:
		var state:int=s._rng.state
		if s._rng.randf()<.48:
			s._rng.state=state
			break
	_scan_at(8.,true)
	_check(s.social.events.size()==1 and s.social.events[0].kind=="purify","god spots distant angry guest")
	if s.social.events.is_empty():return
	var e=s.social.events[0]
	_check(e.cast[1]==actors[2],"god chooses nearest angry guest")
	var distance:float=s._gap(actors[0],actors[2])
	_step()
	_check(s._gap(actors[0],actors[2])<distance and actors[0].x<120.,"approach, no teleport")
	for j in 200:
		_step()
		if e.snapped:break
	_check(e.has("resolve") and actors[0].message_time>0. and rewards.size()==1 and rewards[0].kind=="purify","photograph the response after arrival")

func _purify_pass(roam:bool,heal:bool):
	var group:=_arrange([14,6,6,6,6,9],roam)
	s.social._scan=100.
	var god=group[0]
	var target=group[-1]
	for i in group.size():
		var pet=group[i]
		pet.x=82.+125.*i
		pet.target=pet.x
		s._pose(pet)
	target.mood.set_mode("angry",18.)
	_check(s.social.begin(s,"purify",[god,target],true),"begin purify through crowd")
	if s.social.events.is_empty():return
	_step()
	var e=s.social.events[0]
	e.heal=heal
	var crossed:=false
	for frame in 225:
		if e.has("resolve"):break
		_check(s._passing(god,group[1]) and s._passing(group[1],god),"pass in both directions")
		_check(s._passing(target,group[1]) and s._passing(group[1],target),"both purify participants pass bystanders")
		_step()
		if s._alpha_contact(god,group[2]).x>0.:crossed=true
	_check(crossed and e.has("resolve"),"passed through a body and reached the guest")
	_check(god.message_time>0. and god.message==("消消气" if heal else "劝不动"),"purify response")
	_check(target.mood.mode==("calm" if heal else "angry"),"purify result")
	for i in range(1,5):
		_check(group[i].impact_count==0 and absf(group[i].x-(82.+125.*i))<1.,"no bystander displaced")
	_check(god.impact_count==0,"god never bounced during the approach")
	if not heal:s.social.cancel(s,god)
	for frame in 70:
		_step()
		if not s.social.active.has(god):break
	_check(not s._passing(god,group[1]) and not s._passing(target,group[1]),"restore contacts after finish or cancel")

func _manual_interactions():
	for data in [["stack",7,17],["fountain",18,1],["slap",5,11],["swat",2,11],["lift",0,15],["fake",17,3],["quantum",6,6],["rain",7,18],["stare",0,0],["loading",18,0]]:
		var actors:=_arrange(data.slice(1))
		var point:Vector2=actors[0].collider.get_center()
		if not s._solid(actors[0],actors[0].to_pixel*point):
			point=Vector2.INF
			for x in range(ceili(actors[0].collider.position.x),floori(actors[0].collider.end.x)):
				var p:=Vector2(x,actors[0].collider.get_center().y)
				if s._solid(actors[0],actors[0].to_pixel*p):
					point=p
					break
		_check(point.is_finite(),data[0]+" has no solid drop point")
		if not point.is_finite():continue
		_drop(actors[1],point)
		_check_event(data[0],actors)
	var whales:=_arrange([18,18,18])
	s.social.rules.online_due=0.
	_scan_at(8.,true)
	_check_event("online",whales)
	_check(whales[0].mood.mode=="happy","online finale")
	_check(s.social.TITLES.size()==87,"all current encounters registered")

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
	await process_frame
	_joy_wave()
	_wake_race(false)
	_wake_race(true)
	_active_god()
	for roam in [false,true]:
		_purify_pass(roam,true)
		_purify_pass(roam,false)
	_manual_interactions()
	print("CHAIN TEST: joy, waking, pursuit, manual placement and whale chorus, failures: ",failures)
	quit(1 if failures else 0)
