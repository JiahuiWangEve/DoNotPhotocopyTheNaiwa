extends "res://tests/social_test.gd"
## Test the actual selection paths. No calls to begin(), forced casts or timers
## on a live act. Each discovery must reach report_encounter with the right IDs.
var discoveries:Dictionary={}

func _cast(ids:Array, roam:=true, props:=[]) -> Array:
	var pets:=_arrange(ids,roam,props)
	s.social._scan=1000. # Isolate the intended trigger from unrelated nearby rolls.
	return pets

func _scan_once() -> void:
	s.social._scan=0.
	_step()
	s.social._scan=1000.

func _expect(kind:String,pets:Array,slot:=-1) -> bool:
	_check(s.social.events.size()==1,kind+" needs one active event")
	if s.social.events.size()!=1:return false
	var e:Dictionary=s.social.events[0]
	_check(e.kind==kind,kind+" selected "+e.kind)
	if e.kind!=kind:return false
	_check(e.prop_index==slot,kind+" chose the wrong furniture")
	_check(e.cast.size()==pets.size(),kind+" cast size")
	var expected:=[]
	for b in pets:
		_check(e.cast.has(b) and s.social.active.has(b),kind+" missed actor "+str(b.id))
		expected.append(b.id)
	var before:=rewards.size()
	for frame in 360:
		if e.snapped or s.social.events.is_empty():break
		_step()
	_check(e.snapped and rewards.size()==before+1,kind+" missing discovery cue")
	if rewards.size()<=before:return false
	var actual:Array=rewards.back().ids.duplicate()
	actual.sort()
	expected.sort()
	_check(rewards.back().kind==kind and actual==expected,kind+" wrong album payload")
	discoveries[kind]=true
	return true

func _pairs_and_variants() -> void:
	var retired:=_cast([13,6],false)
	for i in 2:
		for manual in [true,false]:
			_check(not s.social.start(s,retired[i],retired[1-i],manual),"retired bunny and bean encounter")
	# Drag direction is significant for the older alternate endings.
	for row in [
		["wings",1,0,9],["shadow",1,11,15],["context",1,18,9],
		["mute",0,13,9],["crow",0,9,13],["forgery",1,7,0],
		["shell",1,17,3,5],["fake",0,3,17],["dad",1,9,2,0],["nest",1,9,2],
		["swallow",0,7,5],["snack",0,5,7],["stop",1,18,11],["fountain",0,18,11]
	]:
		var pets:=_cast(row.slice(2),false)
		var first:int=row[1]
		_check(s.social.start(s,pets[first],pets[1-first],true),row[0]+" rejected")
		if _expect(row[0],pets):
			_check(s.social.events[0].cast==pets,row[0]+" roles reversed")
	var seat:=_cast([0,7])
	seat[0].mood.set_mode("lazy",15.)
	s.social.start(s,seat[0],seat[1])
	_expect("sofa",seat)
	var duo:=_cast([0,18])
	for kind in ["loading","distill","loading"]:
		s.social.start(s,duo[0],duo[1])
		_expect(kind,duo)
		s.social.cancel(s,duo[0])

func _props() -> void:
	for row in [["coffee",11,6,0],["liquid",6,11,11]]:
		var pets:=_cast(row.slice(2))
		_check(not s.social.start(s,pets[0],pets[1]),row[0]+" started without furniture")
		pets=_cast(row.slice(2),true,[row[1]])
		var point:Vector2=s._prop_rect(0).get_center()
		for i in pets.size():
			var b=pets[i]
			b.x=s._fit_x(b,point.x+(-60. if i==0 else 60.))
			b.target=b.x
			b.floor_y=clampf(point.y+b.size.y*.5,s._top_edge(b),s._ground)
			b.goal_y=b.floor_y
			s._pose(b)
		s.drag_prop_index=0
		_scan_once()
		_check(s.social.events.is_empty(),row[0]+" reserved dragged furniture")
		s.drag_prop_index=-1
		_scan_once()
		_expect(row[0],pets,0)

func _moods() -> void:
	var pets:=_cast([0,5,6])
	for i in 2:pets[i].mood.set_mode("happy",18.)
	_step()
	_check(pets[0].laugh_time>=0. and pets[1].laugh_time>=0.,"both must already be laughing")
	_scan_once()
	_expect("belly",pets)
	pets=_cast([14,9])
	pets[1].mood.set_mode("lazy",18.)
	_scan_once()
	_expect("blackout",pets)
	pets=_cast([18,16])
	pets[0].mood.set_mode("happy",18.)
	pets[1].next_idle=0.
	pets[1].wait=0.
	_step()
	_expect("catch",pets)

func _failed_purification() -> void:
	# A second roll on failed healing can convert a running purification.
	for trial in 80:
		var pets:=_cast([14,9])
		s._rng.seed=trial
		pets[1].trait_id=s.Temper.Trait.HOTHEADED
		pets[1].mood.set_mode("angry",18.)
		if not s.social.start(s,pets[0],pets[1]):break
		var e:Dictionary=s.social.events[0]
		_check(e.kind=="purify","angry target must trigger purify first")
		for frame in 160:
			_step()
			if s.social.events.is_empty():break
			if e.kind=="reverse":
				_check(not e.heal and rewards.size()==1 and rewards[0].kind=="purify","reverse must follow a failed purify")
				_expect("reverse",pets)
				return
	_check(false,"no failed purification led to reverse")

func _thinking() -> void:
	var whales:=_cast([18,18,18])
	_scan_once()
	_expect("overload",whales)
	var dots:=_cast([18,6,6,6])
	_scan_once()
	if not _expect("think",dots):return
	# Drag an actual, visible dot out of the in-progress animation.
	var bean=dots.pop_back()
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=s.get_global_transform_with_canvas()*bean.center
	s._input(press)
	_check(s._held==bean,"could not grab a dot")
	var motion:=InputEventMouseMotion.new()
	motion.position=press.position+Vector2(130,20)
	s._input(motion)
	_expect("missing",dots)
	press.position=motion.position
	press.pressed=false
	s._input(press)

func _roaming_shows() -> void:
	for row in [
		["march",9,0,3,13,7],["storm",11,6,6,6],
		["miracle",14,14,0,2,7],["jailbreak",16,16,16],["photobomb",0,9,1,16]
	]:
		var pets:=_cast(row.slice(1))
		s._clock=s.social.rules.spectacle_due
		_scan_once()
		_expect(row[0],pets)
	# The first collision, not the periodic scan, must start the chain.
	var line:=_cast([0,9,13,11])
	line[0].mood.set_mode("angry",18.)
	line[1].trait_id=s.Temper.Trait.HOTHEADED
	for frame in 75:
		_step()
		if not s.social.events.is_empty():break
	if _expect("pileup",line):
		_check(s.social.events[0].cast==line,"pileup did not follow the collision order")

func _run() -> void:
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
	_pairs_and_variants()
	_props()
	_moods()
	_failed_purification()
	_thinking()
	_roaming_shows()
	var checked:=0
	for kind in s.social.ACTS:
		if s.social.ACTS[kind] in [s.social.Comedy,s.social.Sequels,s.social.Spectacle]:
			_check(discoveries.has(kind),"no discovery for "+kind)
			if discoveries.has(kind):checked+=1
	_check(checked==25,"expected 25 discoveries")
	print("ANTICS RULES: ",checked," new acts, ",discoveries.size()-checked," alternate endings, ",failures," failures")
	quit(1 if failures else 0)
