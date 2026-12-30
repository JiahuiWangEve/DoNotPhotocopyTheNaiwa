extends SceneTree
## Run from the project with --headless --script res://tests/motion_test.gd.
var s
var failures := 0
var stories := 0

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		if failures < 12:
			printerr("FAIL: ", what)
		failures += 1

func _frame(n: int = 1) -> void:
	for k in n:
		s._process(1.0 / 30.0)

func _park() -> void:
	s._end_scene()
	for b in s._buddies:
		b.prop = -1
		b.use_time = 0.0
		b.laugh_time = -1.0
		b.target = b.x
		b.vx = 0.0
		b.motion = 0.0
		b.celebrating = 0.0
		b.reaction = 0.0
		b.y = 0.0
		b.vy = 0.0
		b.wait = 99.0
		s._pose(b)

func _run() -> void:
	s = load("res://scripts/stage.gd").new()
	root.add_child(s)
	s.set_process(false)
	var atlas = load("res://scripts/atlas.gd").new()
	atlas.setup()
	s.setup(atlas.pets, atlas.props, atlas.printer, ThemeDB.fallback_font)
	s.story.connect(func(_title, ids): stories += 1; _check(ids.size()==s._buddies.size() if s.last_story==0 else ids.size() in [1,2,3], "invalid number of actors"))
	s.configure(1220,200,"zh",false,false,0,0.2)
	s.sync_cast([0,2,7,9,15],[0])
	s._rng.seed = 123456
	await process_frame
	var old = s._buddies.duplicate()
	var before := {}
	for i in old.size():
		var b = old[i]
		b.x = 80.0 + 157.0 * i
		b.target = b.x
		before[b] = b.x
	var guest = old[0]
	guest.prop = 0
	guest.use_time = 10.0
	var sofa: Rect2 = s._prop_boxes[0]
	s.sync_cast([11,0,2,7,9,15],[0])
	s.celebrate(2)
	s.celebrate(11)
	for b in old:
		_check(b.x == before[b], "existing pet moved when printing")
	_check(guest.prop == 0 and guest.use_time == 10.0 and sofa == s._prop_boxes[0], "the sofa visitor was reset")
	s.configure(1220,200,"zh",true,false,0,0.2)
	_frame(30)
	for b in old:
		_check(b.x == before[b], "quiet mode forced a return home")
	_check(guest.prop == 0 and guest.use_time > 0.0, "quiet mode cancelled visit")
	s.configure(1220,200,"zh",false,false,0,0.2)
	_park()
	guest.prop = 0
	guest.use_time = 10.0
	var walker = old[1]
	walker.target = walker.x + 52.0
	walker.celebrating = 2.0
	s.replay(17)
	_check(guest not in s._actors and walker not in s._actors, "unavailable cast")
	_frame(35)
	_check(walker.x > before[walker] + 10, "bystander stopped walking")
	_check(guest.x == before[guest] and guest.prop == 0 and guest.use_time > 8, "skit displaced visitor")
	s._end_scene()
	for i in 20:
		_park()
		var spots := {}
		for b in s._buddies: spots[b] = b.x
		s.replay(i)
		_check(s._actors.size()==s._buddies.size() if i==0 else s._actors.size() in [1,2,3], "bad cast size")
		var airborne:={}
		for k in 162:
			_frame()
			for b in s._buddies:
				if b.jump_offset>25:airborne[b]=true
				_check(absf(b.x - spots[b]) <= 27.1, "long movement in skit %d" % i)
		if i==0:_check(airborne.size()==s._buddies.size(), "not every pet jumped")
		_check(s._scene == -1 and s.last_story == i, "skit did not finish")
	_check(stories == 20, "wrong album count")
	_park()
	s.replay(7)
	_frame(78)
	var jumper = s._actors[0]
	var height: float = jumper.above
	s._end_scene()
	_frame()
	_check(absf(height - jumper.above) < 12.0, "abrupt interrupted jump")
	_park()
	guest.laugh_time = 0.0
	s.replay(17)
	_check(guest not in s._actors, "laughing pet selected to perform")
	s._visit_prop(0,guest)
	_check(guest.prop < 0, "laughing pet invited to furniture")
	_park()
	s.sync_cast([],[])
	s.sync_cast([2,0,3,7,6,9,11,16],[])
	s.configure(864,200,"zh",false,false,0,0.2)
	_park()
	for i in 8:
		var b = s._buddies[i]
		b.target = 0.0 if i%2 else s._right
		b.wait = 0.0
	s._buddies[0].motion = 0.8
	s._buddies[0].vx = 640.0
	for tick in 2200:
		if tick%185 == 60: s.replay((tick/185)%20)
		_frame()
		for i in 7:
			for j in range(i+1,8):
				var a = s._buddies[i]
				var b = s._buddies[j]
				if s._passing(a,b):continue
				var hit:Vector3=s._alpha_contact(a,b)
				_check(hit.x==0,"opaque intersection at tick %d id %d/%d depth=%d scene=%d"%[tick,a.id,b.id,hit.x,s._scene])
	s.sync_cast([],[])
	var roster := []
	for id in [5,3,7,9,10,11,15,17]:
		var saved := {}
		for b in s._buddies: saved[b] = b.x
		roster.push_front(id)
		s.sync_cast(roster,[])
		s.celebrate(id)
		for b in saved:
			_check(saved[b] == b.x, "crowded print rearranged old cast")
		for b in s._buddies:
			for other in s._buddies:
				if other == b: continue
				var depth:float=s._alpha_contact(b,other).x
				_check(depth==0,"overlap after adding %d, ids %d/%d depth=%d"%[id,b.id,other.id,depth])
		_frame(140)
	# Another copy arrives before the angel can grow into the space at the edge.
	s.sync_cast([],[])
	s.sync_cast([7,15],[])
	var neighbour=s._buddies[0]
	var growing=s._buddies[1]
	neighbour.x=525.
	growing.x=580.
	growing.size*=0.4
	var old_size:Vector2=growing.size
	s.sync_cast([17,7,15],[])
	_check(growing.size==old_size and growing.x==580.,"resync enlarged or moved a growing arrival")
	_check(s._alpha_contact(neighbour,growing).x==0.,"new print pushed a growing arrival through its neighbour")
	_check(growing.size.x < growing.get_meta("natural_size").x,"lost the final size of a growing arrival")
	print("MOTION TEST: 20 skits, cast, printing, focus, interruption, laughter, furniture and 2200 crowd frames. Failures: ",failures)
	s.free()
	quit(1 if failures else 0)
