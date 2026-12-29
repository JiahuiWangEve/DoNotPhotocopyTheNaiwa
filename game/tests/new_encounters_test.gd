extends "res://tests/social_test.gd"
## Reuse the same stage, contact solver and signal recorder as the original
## encounter suite. No mouse, user profile, album or network access is needed.
const SHOW := [
	["swat",11,2], ["slap",11,5], ["fake",3,17], ["toilet",9,7],
	["quantum",6,6], ["rain",18,7], ["lift",15,0], ["charge",14,15],
	["loading",0,18], ["stare",0,0], ["online",18], ["fountain",18,1],
	["nursery",9,2,6,16], ["foodchain",6,3,11,5,7], ["loaf",9,1,3], ["stack",7,17,7],
	["bounce",7,1,6,16], ["sofa",0,7], ["glance",0,6,5,1], ["caught",0],
	["crack",0,5], ["duel",0,1], ["purify",14,0], ["bounce",17,6,16,1],
]
var completed := 0
var interrupted := 0
var via_rules := 0


func _fixture(data:Array, roam:bool) -> Array:
	var actors:=_arrange(data.slice(1),roam)
	# Suppress independent ambient rolls while stepping these fixed scenes.
	s.social._scan = 1000.
	for i in actors.size():
		var b = actors[i]
		var spacing:=54. if actors.size() >= 3 else 95.
		if data[0] in ["stack","fountain"]: spacing = 14.
		b.x = 348. + (-1. if roam else 1.) * spacing * (i - (actors.size()-1)*.5)
		b.previous_x = b.x
		b.target = b.x
		var mode:="calm"
		match data[0]:
			"loaf": mode = "lazy"
			"sofa":
				if i == 0: mode = "lazy"
			"crack": mode = "angry" if i == 0 else "happy"
			"purify":
				if i == 1: mode = "angry"
			"duel": b.trait_id = s.Temper.Trait.HOTHEADED
		if mode != "calm":
			b.mood.set_mode(mode,20.,false)
			b.mood.shown = mode
			b.mood.intensity = 1.
		s._pose(b)
	return actors


func _restored(label:String) -> void:
	_check(s.social.events.is_empty() and s.social.active.is_empty(),label+" still active")
	_check(s.social.front.is_empty() and s.social.hidden.is_empty(),label+" stale layers")
	for pet in s._buddies:
		_check(pet.collider.has_area() and pet.alpha != null and pet.pixel_region.has_area(),label+" missing hit mask")
		_check(pet.to_pixel.is_finite() and pet.center.is_finite() and pet.collider.is_finite(),label+" broken transform")
		_check(pet.zoom > .85 and pet.zoom < 1.15,label+" leaked size change")


func _begin(data:Array, actors:Array) -> bool:
	var ok:bool = s.social.begin(s,data[0],actors.duplicate(),true)
	_check(ok and s.social.events.size()==1,str(data)+" refused begin()")
	if not ok or s.social.events.is_empty(): return false
	var e:Dictionary = s.social.events[0]
	_check(e.shot>0. and e.shot<e.duration,str(data)+" invalid album cue")
	_check(e.cast==actors and s.social.active.size()==actors.size(),str(data)+" unexpected participants")
	_check(not s.social.begin(s,data[0],actors.duplicate(),true),str(data)+" reused busy actors")
	return true


func _preview_cases() -> void:
	for roam in [false,true]:
		for data in SHOW:
			var actors:=_fixture(data,roam)
			if not _begin(data,actors): continue
			# Includes bounds, reference identity, one signal, and the full
			# multiset of species IDs (two of one kind must both be recorded).
			_check_event(data[0],actors)
			_restored(str(data))
			completed += 1


func _interrupt_cases() -> void:
	for i in SHOW.size():
		var data:Array = SHOW[i]
		var roam:bool = i % 2 == 0
		var actors:=_fixture(data,roam)
		if not _begin(data,actors): continue
		var e:Dictionary = s.social.events[0]
		var stop:float = e.shot * .65
		for frame in ceili(stop/DT): _step()
		_check(rewards.is_empty(),str(data)+" early photo")
		match i % 5:
			0: s.social.cancel(s,actors.back())
			1: s.configure(s._width,s._height,"zh",true,false,0,.2,roam)
			2: s.configure(864 if roam else 1280,200 if roam else 800,"zh",false,false,0,.2,not roam)
			3: s.sync_cast(data.slice(1,data.size()-1),[])
			4: s.reset_session()
		_step()
		_restored(str(data)+" interrupted")
		_check(rewards.is_empty(),str(data)+" rewarded cancellation")
		interrupted += 1

	# Cancel after a photo has been recorded and the snack is invisible.
	var pets:=_fixture(["foodchain",6,3,11,5,7],true)
	if not _begin(["foodchain"],pets): return
	for frame in 172: _step()
	var snack = pets.back()
	_check(s.social.hidden.has(snack) and not snack.collider.has_area() and snack.alpha==null,"swallowed snack still clickable")
	s.social.cancel(s,pets[3])
	_step()
	_restored("cancel during meal")
	_check(snack in s._buddies and rewards.size()==1,"late interruption lost snack or repeated photo")


func _expect_start(label:String, actors:Array, first:int, second:int) -> bool:
	var ok:bool = s.social.start(s,actors[first],actors[second],true)
	_check(ok and s.social.events.size()==1,label+" refused start()")
	if not ok or s.social.events.is_empty(): return false
	var e:Dictionary = s.social.events[0]
	_check(e.kind==label,label+" yielded "+e.kind)
	if e.kind!=label: return false
	via_rules += 1
	return true


func _matches() -> void:
	for data in SHOW:
		if data[0] not in ["swat","slap","fake","toilet","quantum","rain","lift","charge","loading","stare","fountain","sofa","crack","duel","purify"]: continue
		var actors:=_fixture(data,false)
		if not _expect_start(data[0],actors,1,0): continue
		_check(s.social.events[0].cast==actors or actors[0].id==actors[1].id or data[0]=="duel",str(data)+" wrong lead")
		s.social.cancel_all(s)
		if data[0]=="charge":
			if _expect_start("parade",actors,0,1):
				s.social.cancel_all(s)
				_expect_start("charge",actors,1,0)
				s.social.cancel_all(s)

	for data in [["nursery",9,2,6,16],["foodchain",6,3,11,5,7],["bounce",7,1,6,16],["bounce",17,6,16,1]]:
		var actors:=_fixture(data,true)
		if _expect_start(data[0],actors,1,0):
			_check_event(data[0],actors)
			_restored(str(data)+" rule")


func _append_stack() -> void:
	var actors:=_fixture(["stack",7,17,7,17,7,17],true)
	# Start with a pair and add the others only after the first photo.
	if not _expect_start("stack",actors,1,0): return
	var e:Dictionary = s.social.events[0]
	for frame in ceili((e.shot+.14)/DT): _step()
	_check(rewards.size()==1 and e.snapped,"pair did not earn its photo")
	for i in range(2,5):
		_check(s.social.start(s,actors[i],actors[i-1],true),"stack refused extra actor "+str(i))
		_step()
		_check(e.cast.size()==i+1 and e.cast.back()==actors[i],"stack did not grow")
	_check(not s.social.start(s,actors[5],actors[4],true),"stack grew beyond five")
	for frame in 210:
		if s.social.events.is_empty(): break
		_step()
	_restored("stack after adding actors")
	_check(rewards.size()==1,"extending stack repeated its reward")


func _ambient() -> void:
	for data in [["loaf",6,9,1,3],["glance",0,1,11,6],["online",18],["crack",0,5],["sofa",0,7]]:
		var actors:=_fixture(data,true)
		var lead=actors[0]
		if data[0]=="glance":
			_check(s._start_idle(lead),"phone idle refused")
			lead.idle_age=lead.idle_span-s.PHONE_FINISH
			s._pose(lead)
		elif data[0]=="online":
			_check(not s.social.rules.special(s),"server restarted on first scan")
			s._clock=s.social.rules.online_due+.05
		elif data[0]=="crack":
			s._sync_joy_laugh(actors[1])
			_check(actors[1].joy_laugh,"dog did not start laughing")
		var selected:bool=s.social.rules.special(s)
		_check(selected,str(data)+" special scan missed live participants")
		if selected: _check_event(data[0],actors)
	var frog:=_fixture(["caught",0],false)
	_check(s._start_idle(frog[0]),"cannot scroll phone")
	frog[0].idle_age=1.
	s._pose(frog[0])
	_check(frog[0].frame==s._poses.screen,"need phone before click")
	var mouse:=InputEventMouseButton.new()
	mouse.position=s.get_global_transform_with_canvas()*frog[0].collider.get_center()
	mouse.button_index=MOUSE_BUTTON_LEFT
	for pressed in [true,false]:
		mouse.pressed=pressed
		s._input(mouse)
	_check_event("caught",frog)


func _keyframes() -> void:
	for roam in [false,true]:
		var pets:=_fixture(["swat",11,2],roam)
		if _expect_start("swat",pets,0,1):
			var prev:=0.
			for frame in 119:
				_step()
				if frame in [27,65,115]: _check(pets[0].frame==s._poses.cat_swat,"cat failed to raise paw")
				if frame in [36,74]:
					var egg_x:float=pets[1].x
					if prev!=0.: _check(absf(egg_x-prev)>10.,"second nudge missed egg")
					prev=egg_x
			_check(pets[1].y>5. and absf(pets[1].vx)>200.,"cat did not launch egg")
		pets=_fixture(["slap",11,5],roam)
		if _expect_start("slap",pets,0,1):
			for frame in 110:
				_step()
				if frame==60: _check(pets[1].icon=="?","missing dog's stunned pause")
			_check(pets[0].frame==s._poses.cat_swat and pets[1].frame==s._poses.dog_swat,"missing two-way paw fight")
		pets=_fixture(["nursery",9,2,6,16],roam)
		if _expect_start("nursery",pets,0,1):
			for frame in 179:
				_step()
				if frame==119: _check(pets[3].above>pets[0].size.y,"jumper failed to clear hen")
			_check(pets[0].mood.mode=="angry","missing child did not upset hen")
			_check((pets[3].x-pets[0].x)*(pets[2].x-pets[0].x)<0.,"jumper never passed hen")


func _run() -> void:
	s = load("res://scripts/stage.gd").new()
	root.add_child(s)
	s.set_process(false)
	var atlas = load("res://scripts/atlas.gd").new()
	atlas.setup()
	s.expressions = atlas.expressions
	s.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	s.silent = true
	s.encounter.connect(_on_encounter)
	await process_frame
	_preview_cases()
	_interrupt_cases()
	_matches()
	_append_stack()
	_ambient()
	_keyframes()
	_check(completed==SHOW.size()*2 and interrupted==SHOW.size(),"missing performances")
	print("NEW ENCOUNTERS: ",completed," performances, ",interrupted," interruptions, ",via_rules," rule matches, ",failures," failures")
	quit(1 if failures else 0)
