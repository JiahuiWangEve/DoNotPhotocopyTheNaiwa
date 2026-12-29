extends SceneTree

const CASES := [
	["snack",5,7], ["gold",5,17], ["gulp",0,2], ["nest",9,2],
	["hunt",11,3], ["carry",3,6], ["copy",0,1], ["twins",1,1],
	["bowling",2,6], ["spring",16,7], ["gild",15,7], ["oracle",14,0],
	["crow",9,13], ["parade",14,15], ["buffet",5,7,5], ["chain",3,6,11],
]
const DT := 1.0 / 30.0
var s
var failures := 0
var rewards := []

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		if failures < 12:
			printerr("FAIL: ", what)
		failures += 1

func _on_encounter(kind: String, ids: Array) -> void:
	rewards.append({"kind":kind, "ids":ids.duplicate()})

func _arrange(ids: Array, roam := false, props := []) -> Array:
	s.reset_session()
	s.social.enabled = true
	s._rng.seed = 24680
	s.configure(1280 if roam else 864, 800 if roam else 200, "zh", false, false, 0, 0.2, roam)
	s.sync_cast(ids, props)
	s._next_story = 1000.0
	for i in ids.size():
		var b = s._buddies[i]
		b.x = 280.0 + 95.0 * i
		b.target = b.x
		b.wait = 60.0
		b.next_idle = 60.0
		if roam:
			b.floor_y = 420.0
			b.goal_y = b.floor_y
		s._pose(b)
	rewards.clear()
	return s._buddies.duplicate()

func _step() -> void:
	# Headless windows can be hidden, which would make _process return early.
	s._clock += DT
	s._update_moods(DT)
	var steps: int = s._contact_steps(DT)
	for i in steps:
		s._simulate(DT / steps, DT / steps)

func _check_event(kind: String, actors: Array) -> void:
	_check(s.social.events.size() == 1, kind + " should start exactly one event")
	if s.social.events.size() != 1:
		return
	var event = s.social.events[0]
	_check(event.kind == kind, "%s started %s" % [kind, event.kind])
	_check(event.cast.size() == actors.size(), kind + " cast size")
	var expected := []
	for b in actors:
		expected.append(b.id)
		_check(event.cast.has(b), kind + " missed actor %d" % b.id)
	var age: float = event.age
	_step()
	_check(event.age > age, kind + " did not advance")
	var in_bounds := true
	for frame in 240:
		for b in actors:
			var point := Vector2(b.x, s._floor_y(b) - b.y)
			if not point.is_finite() or point.x < -0.1 or point.x > s._right + 0.1 or point.y < -0.1 or point.y > s._ground + 0.1:
				in_bounds = false
		if s.social.events.is_empty():
			break
		_step()
	_check(in_bounds, kind + " actor left the stage")
	_check(s.social.events.is_empty(), kind + " did not finish")
	_step()
	_check(s._buddies == actors, kind + " lost or replaced an actor")
	for i in actors.size():
		var b = actors[i]
		_check(b.id == expected[i] and b.collider.has_area() and b.alpha != null, kind + " did not restore actor %d" % i)
	_check(rewards.size() == 1, "%s sent %d encounter signals" % [kind, rewards.size()])
	if rewards.size() == 1:
		var actual: Array = rewards[0].ids
		actual.sort()
		expected.sort()
		_check(rewards[0].kind == kind and actual == expected, "%s wrong signal payload %s" % [kind, rewards])

func _performances() -> void:
	for data in CASES:
		var actors := _arrange(data.slice(1))
		if data[0]=="parade":s.social.rules.charge_next=false
		_check(s.social.start(s, actors[0], actors[1], true), data[0] + " refused manual start")
		_check_event(data[0], actors)
	# A hunt can turn into the same chase, with an optional fourth participant.
	var chase := _arrange([3,6,11,5], true)
	_check(s.social.start(s, chase[2], chase[0], true), "four-way chase refused")
	_check_event("chain", chase)
	# Exercise opposite directions at both sides of the desktop, including the top edge.
	for side in [-1, 1]:
		var actors := _arrange([16,7], true)
		for i in actors.size():
			var b = actors[i]
			var inset := 110.0 * i
			b.x = s._fit_x(b, inset if side < 0 else s._right - inset)
			b.target = b.x
			b.floor_y = maxf(s._top_edge(actors[0]), s._top_edge(actors[1])) if side < 0 else s._ground
			b.goal_y = b.floor_y
			s._pose(b)
		_check(s.social.start(s, actors[0], actors[1], true), "edge spring refused")
		_check_event("spring", actors)

func _rebound() -> void:
	for roam in [false,true]:
		var pets:=_arrange([16,7],roam)
		var jumper=pets[0]
		# Clear runway. At .68 s the old shove timer used to zero X velocity
		# even when the jumper was still more than a body height off the ground.
		jumper.x=67.
		pets[1].x=156.
		_check(s.social.start(s,jumper,pets[1]),"spring startup")
		var descending:=0
		for i in 84:
			var x:float=jumper.x
			_step()
			if s._clock>1.93 and jumper.vy<0. and jumper.y>3.:
				_check(jumper.x>x+.5 and jumper.vx>0.,"spring stopped in midair t %.2f x %.2f y %.2f vx %.2f wall %.2f"%[s._clock,jumper.x,jumper.y,jumper.vx,s._right])
				descending+=1
			if s._clock>1.93 and (jumper.y<.01 or jumper.landing>.01):break
		_check(descending>=4,"need a long unobstructed descent")
	for id in [6,16]:
		var actors:=_arrange([id,9])
		_check(s.social.start(s,actors[0],actors[1]),"hen rejected round pet")
		_check_event("nest",actors)

func _interruptions() -> void:
	for reason in ["focus", "layout", "remove", "reset"]:
		var actors := _arrange([5,7])
		_check(s.social.start(s, actors[0], actors[1], true), reason + " setup")
		_step()
		match reason:
			"focus": s.configure(864, 200, "zh", true, false, 0, 0.2)
			"layout": s.configure(1280, 800, "zh", false, false, 0, 0.2, true)
			"remove": s.sync_cast([5], [])
			"reset": s.reset_session()
		_step()
		_check(s.social.events.is_empty(), reason + " failed to cancel")
		_check(rewards.is_empty(), reason + " rewarded a cancelled event")
		for b in s._buddies:
			_check(b.collider.has_area() and b.alpha != null, reason + " left an invisible actor")
		if reason == "focus":
			_check(not s.social.start(s, actors[0], actors[1], true), "manual encounter while focusing")

func _swallowed() -> void:
	for reason in ["focus", "remove", "cancel"]:
		var actors := _arrange([5,7])
		var dog = actors[0]
		var food = actors[1]
		_check(s.social.start(s, dog, food), reason + " meal setup")
		for frame in 84: _step()
		_check(s.social.hidden.has(food) and not food.collider.has_area() and food.alpha == null, reason + " swallowed actor still solid")
		_check(s.hit_rects().size() == 1, reason + " swallowed actor still intercepts clicks")
		match reason:
			"focus": s.configure(864, 200, "zh", true, false, 0, 0.2)
			"remove": s.sync_cast([7], [])
			"cancel": s.social.cancel(s, dog)
		_step()
		_check(s.social.events.is_empty() and s.social.active.is_empty() and s.social.front.is_empty() and s.social.hidden.is_empty(), reason + " left encounter state behind")
		_check(food in s._buddies and food.collider.has_area() and food.alpha != null and food.zoom > .90, reason + " failed to restore the same actor")
		_check(rewards.size() == 1, reason + " duplicated or lost an already reached photo cue")

func _scan_at(seconds: float, success: bool) -> void:
	# Select a deterministic roll on either side of the 15% threshold.
	# Using a saved generator state keeps this independent of the engine's seed mapping.
	for attempt in 200:
		var state: int = s._rng.state
		if (s._rng.randf() < .15) == success:
			s._rng.state = state
			break
	s._clock = seconds
	s.social._scan = 0.
	s.social.tick(s, DT)

func _natural() -> void:
	var actors := _arrange([0,1])
	var b = actors[1]
	b.x = 610.
	_scan_at(7., true)
	_check(s.social.events.is_empty(), "distant actors started a natural encounter")
	b.x = 375.
	_scan_at(9., false)
	_check(s.social.events.is_empty(), "failed natural roll still started an encounter")
	_scan_at(10., true)
	_check(s.social.events.is_empty(), "standing together rerolled immediately")
	_scan_at(20., true)
	_check(s.social.events.size() == 1, "nearby pair never retried a failed roll")
	s.social.cancel_all(s)
	_scan_at(36., true)
	_check(s.social.events.is_empty(), "natural encounter ignored its cooldown")
	_scan_at(112., true)
	_check(s.social.events.size() == 1, "natural encounter never recovered from cooldown")
	s.social.cancel_all(s)
	_check(s.social.start(s, b, actors[0], true), "cooldown blocked intentional placement")

func _limits() -> void:
	for roam in [false, true]:
		var actors := _arrange([0,1,9,13,2,6,16,7], roam)
		var limit := 3 if roam else 1
		for i in 4:
			var accepted: bool = s.social.start(s, actors[i*2], actors[i*2+1])
			_check(accepted == (i < limit), "wrong simultaneous encounter limit %d" % limit)
		_check(s.social.events.size() == limit and s.social.active.size() == 2 * limit, "wrong active participant count")
		_step()
		s.social.cancel(s, actors[0])
		_check(s.social.start(s, actors[6], actors[7]), "cancel did not release an encounter slot")
		_check(s.social.events.size() == limit, "cancel interrupted unrelated encounters")
		s.social.cancel_all(s)

func _drop(b, point: Vector2) -> void:
	s._held = b
	s._dragging = true
	s._offset = Vector2(0, b.size.y * 0.5)
	s._last_move_ms = Time.get_ticks_msec()
	s._drag_to(point)
	s._thrown = Vector2.ZERO
	s._release(point)

func _overlap_pixel(target, rect: Rect2) -> Vector2:
	var area: Rect2 = target.collider.intersection(rect)
	for y in range(ceili(area.position.y), floori(area.end.y), 2):
		for x in range(ceili(area.position.x), floori(area.end.x), 2):
			var p := Vector2(x, y)
			if s._solid(target, target.to_pixel * p) and s._drop_target(p) == 0:
				return p
	return Vector2.INF

func _manual_drop() -> void:
	# Drop the frontmost sprite. Its own opaque pixels must not hide the target.
	var actors := _arrange([7,5])
	var point: Vector2 = actors[0].collider.get_center()
	_check(s._actor_at(point) == actors[0], "drop fixture needs an opaque pixel")
	_drop(actors[1], point)
	_check(s._held == null and not s._dragging, "encounter kept the mouse captured")
	_check_event("snack", actors)

	actors = _arrange([5,7], false, [8])
	var rect: Rect2 = s._prop_rect(0)
	var target = actors[1]
	target.x = rect.get_center().x
	target.target = target.x
	s._pose(target)
	point = _overlap_pixel(target, rect)
	_check(point.is_finite(), "no opaque pixel shared by furniture and actor")
	if not point.is_finite():
		return
	_check(s._actor_at(point) == target, "furniture and actor must overlap at the drop point")
	_drop(actors[0], point)
	_check(actors[0].prop == 8 and s.social.events.is_empty(), "furniture lost drop priority")
	actors[0].use_time = 4.0
	_check(not s.social.start(s, target, actors[0], true), "stole a furniture visitor")
	_check(actors[0].prop == 8 and actors[0].use_time > 0.0, "interrupted furniture use")

func _run() -> void:
	s = load("res://scripts/stage.gd").new()
	root.add_child(s)
	s.set_process(false)
	var atlas = load("res://scripts/atlas.gd").new()
	atlas.setup()
	s.expressions = atlas.expressions
	s.setup(atlas.pets, atlas.props, atlas.printer, ThemeDB.fallback_font)
	s.silent = true
	s.encounter.connect(_on_encounter)
	await process_frame
	_performances()
	_rebound()
	_interruptions()
	_swallowed()
	_natural()
	_limits()
	_manual_drop()
	print("SOCIAL TEST: ", CASES.size(), " encounters, failures: ", failures)
	quit(1 if failures else 0)
