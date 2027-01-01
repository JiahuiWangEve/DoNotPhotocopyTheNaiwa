extends SceneTree

# Headless. Exercise the actual stage with no save, desktop helper or window input.
const Model := preload("res://scripts/model.gd")
const LIMIT := Model.MAX_ROAM_CAST
const FRAMES := 120
const STEP := 1.0 / 30.0
var stage
var failures := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok:bool, reason:String) -> void:
	if not ok:
		if failures < 8: printerr("FLOCK FAIL ", reason)
		failures += 1

func _populate(screen:Vector2i, ids:Array, count:int=LIMIT) -> bool:
	stage.reset_session()
	stage._rng.seed = 182
	stage.configure(screen.x, screen.y, "zh", false, false, 0, 0., true)
	stage.sync_cast(ids, [])
	var pets:Array = stage._buddies
	_check(pets.size() == count, "expected %d roaming pets, got %d" % [count, pets.size()])
	if pets.size() != count: return false
	var instances := {}
	var moods := {}
	for pet in pets:
		instances[pet] = true
		moods[pet.mood] = true
	_check(instances.size() == count and moods.size() == count, "every copy needs its own body and mood")
	return true

func _chain(count:int) -> void:
	# The last three identical eggs are isolated from the rest of the flock.
	var eggs := []
	eggs.resize(count + 1 if count==LIMIT else count)
	eggs.fill(2)
	if not _populate(Vector2i(1920, 1080), eggs, count): return
	var pets:Array = stage._buddies
	for i in count:
		var egg = pets[i]
		var p := Vector2(90 + 130*(i%10), 180 + 125*floori(i/10.))
		if i >= count-3:
			p = Vector2(1430 + 95*(i-(count-3)), 540)
		egg.x = p.x
		egg.target = p.x
		egg.floor_y = p.y
		egg.goal_y = p.y
		egg.wait = 60.
		stage._pose(egg)
	_check(stage._actor_at(pets[-1].center) == pets[-1], "last egg can be picked independently")
	var end_x:float = pets[-1].x
	pets[-3].vx = 340.
	pets[-3].motion = .9
	for tick in 18:
		stage._process(STEP)
		if pets[-1].x > end_x + 3.: break
	_check(pets[-2].impact_count > 0 and pets[-1].impact_count > 0 and pets[-1].x > end_x,
		"an impact transfers through the last three copies")
	_check(pets[0].impact_count == 0 and pets[0].x == 90., "distant copy stayed put")

func _sample(screen:Vector2i) -> void:
	var ids := []
	for i in LIMIT: ids.append(Model.ACTIVE[i % Model.ACTIVE.size()])
	if not _populate(screen, ids): return
	var starts:Array[Vector2] = []
	for i in LIMIT:
		var pet = stage._buddies[i]
		starts.append(Vector2(pet.x, pet.floor_y))
		pet.wait = .1
		if i % 7 == 0: stage.set_mood(i, "angry")
	var times:Array[int] = []
	var canvas := Rect2(Vector2.ZERO, Vector2(screen))
	var active := {}
	var impacts := 0
	var start := Time.get_ticks_usec()
	for tick in FRAMES:
		var t := Time.get_ticks_usec()
		stage._process(STEP)
		times.append(Time.get_ticks_usec() - t)
		if stage._buddies.size() != LIMIT:
			_check(false, "lost a pet while roaming")
			return
		for i in LIMIT:
			var pet = stage._buddies[i]
			var foot := Vector2(pet.x, pet.floor_y)
			_check(foot.is_finite() and pet.box.is_finite() and pet.box.has_area() and canvas.intersects(pet.box) and
				foot.x >= 0. and foot.x <= screen.x and foot.y >= 0. and foot.y <= screen.y,
				"invalid roaming bounds")
			if starts[i].distance_squared_to(foot) > 25.: active[i] = true
	for pet in stage._buddies: impacts += pet.impact_count
	_check(active.size() >= LIMIT/2. and impacts > 0, "crowd moves and collides")
	var elapsed := Time.get_ticks_usec() - start
	times.sort()
	# Diagnostic only. Renderer, hardware and background load differ across machines.
	print("FLOCK %s %d pets, %d moving, %d impact responses, %d ticks. Stage CPU ms median %.2f, p95 %.2f, max %.2f. Total %.2f s" %
		[screen, LIMIT, active.size(), impacts, times.size(), times[floori(FRAMES*.5)]/1000.,
		times[ceili(FRAMES*.95)-1]/1000., times[-1]/1000., elapsed/1e6])

func _run() -> void:
	stage = preload("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.set_process(false)
	var atlas = preload("res://scripts/atlas.gd").new()
	atlas.setup()
	stage.expressions = atlas.expressions
	stage.setup(atlas.pets, atlas.props, atlas.printer, ThemeDB.fallback_font)
	stage.silent = true
	await process_frame
	for n in [63,64,65,LIMIT]: _chain(n)
	_sample(Vector2i(1280, 720))
	_sample(Vector2i(1920, 1080))
	print("FLOCK failures: ", failures)
	stage.free()
	quit(1 if failures else 0)
