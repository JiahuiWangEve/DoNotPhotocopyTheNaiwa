extends RefCounted
## Stack, queue and seat use the real, draggable pets. Only pose() offsets
## their illustrated height while supported. Gravity owns each release.
const Duets = preload("res://scripts/duets.gd")
const DROP := 3.85
const SPRING := 4.38


static func _lane(s, e:Dictionary, ref, clearance:float, margin:float) -> void:
	var pad := minf(s._right * .5, margin)
	e.anchor = clampf(ref.x, pad, s._right - pad)
	e.lane = maxf(s._floor_y(ref), clearance)
	for pet in e.cast: e.lane = maxf(e.lane, s._top_edge(pet))
	e.lane = minf(e.lane, s._ground)


static func added(s, e:Dictionary) -> void:
	# Extend the balancing act, retaining the original first-photo flag.
	# Snapshot support and scale once, even if a third pet joins mid-hop.
	e.age = 0.
	e.crashed = false
	e.old = []
	e.sizes = []
	e.heights = []
	var extent := 0.
	for i in e.cast.size():
		var pet = e.cast[i]
		s.social.front[pet] = true
		e.old.append(Vector3(pet.above, pet.zoom, pet.squish.y))
		var taper:float = 1. - .051 * i
		e.sizes.append(taper)
		e.heights.append(extent)
		extent += pet.size.y * taper * (.76 if i < e.cast.size() - 1 else 1.)
	_lane(s, e, e.cast[0], extent + 20., 76.)
	var scale := minf(1., (e.lane - 15.) / maxf(extent, 1.))
	for i in e.cast.size():
		e.sizes[i] *= scale
		e.heights[i] *= scale


static func _release(s, b, x_speed:float, up:float, spin:float) -> void:
	if b.motion > 0.: return
	b.y = clampf(b.above, 0., maxf(0., s._floor_y(b) - b.size.y - 4.))
	var room := maxf(0., s._floor_y(b) - b.size.y - b.y - 4.)
	var gravity:float = 810. * s.FALL_SPEED[b.id]
	s.social.launch(s, b, x_speed, minf(up, sqrt(2. * gravity * room)))
	b.direction = 1 if x_speed > 0. else -1
	b.spin = spin


static func _stack(s, e:Dictionary, dt:float) -> void:
	var t:float = e.age
	if not e.has("old"):
		added(s, e)
		e.age = t
	if e.crashed: return
	if t >= DROP:
		e.crashed = true
		for i in e.cast.size():
			var b = e.cast[i]
			var sign_x:int = e.dir if i % 2 == 1 else -e.dir
			_release(s, b, sign_x * (125. + 68. * i), 89. + i * 20., sign_x * (1. + i * 1.9))
			b.squeeze_speed = 1.22
		s._burst(e.cast[0].center, s.MAPLE, 6)
		return
	var wobble:float = sin(t * (3.3 + .41 * e.cast.size()) + .53 * t * t)
	e.tilt = wobble * (.047 + .17 * smoothstep(1.34, DROP, t)) * smoothstep(.42, 1.06, t)
	for i in e.cast.size():
		var pet = e.cast[i]
		var drift:float = e.heights[i] * e.tilt
		Duets._walk(s, pet, e.anchor + drift, e.lane, 314., dt)
		pet.direction = -e.dir if i % 2 else e.dir


static func _stack_pose(s, e:Dictionary, b) -> void:
	var i:int = e.cast.find(b)
	var t:float = e.age
	var old:Vector3 = e.old[i]
	if e.crashed:
		b.zoom = lerpf(e.sizes[i], 1., smoothstep(DROP, DROP + .46, t))
		return
	if b.motion > 0.: return
	var settle := smoothstep(.02, .64, t)
	var hop := sin(PI * settle) if i == e.cast.size() - 1 else 0.
	var height := lerpf(old.x, e.heights[i], settle) + hop * 36.
	b.zoom = lerpf(old.y, e.sizes[i], settle)
	var force := 1. - smoothstep(.0, .21, absf(t - .64))
	var weight:float = .027 * (e.cast.size() - 1 - i)
	var press := lerpf(old.z, 1. - weight - .128 * force, settle)
	b.squish = Vector2(1. / sqrt(press), press)
	b.above = clampf(height - 5. * force * i, 0., maxf(0., s._floor_y(b) - b.size.y * b.zoom - 5.))
	b.lean = e.get("tilt", 0.) * (.55 + .24 * i) + e.dir * .16 * hop
	if t > 3.29 and i == e.cast.size() - 1: b.icon = "!"


static func _start(i:int, count:int) -> float:
	return .48 + 2.40 * (i - 1) / maxf(1., count - 1.)


static func _bounce(s, e:Dictionary, dt:float) -> void:
	var base = e.cast[0]
	var t:float = e.age
	var count:int = e.cast.size() - 1
	if not e.has("lane"):
		_lane(s, e, base, 206., 159.)
		e.hard = base.id == 17
		e.press = 0.
		for i in range(1, e.cast.size()): s.social.front[e.cast[i]] = true
	if t >= SPRING:
		if Duets._cue(e, "popped", SPRING):
			base.squeeze_speed = .3 if e.hard else -2.2
			s._burst(base.center, s.MAPLE if e.hard else s.MINT, 7)
			for i in range(1, e.cast.size()):
				var pet = e.cast[i]
				var side:int = e.dir if i % 2 else -e.dir
				var speed:float = 159. + 44. * i
				_release(s, pet, side * speed, 250. if e.hard else 410., side * (11. if e.hard else 5.))
		return
	Duets._walk(s, base, e.anchor, e.lane, 160., dt)
	var weight := 0.
	var kick := 0.
	for i in range(1, e.cast.size()):
		var pet = e.cast[i]
		var side:int = e.dir if i % 2 else -e.dir
		var u:float = t - _start(i, count)
		var leap := smoothstep(.0, .58, u)
		var waiting:float = (base.size.x + pet.size.x) * .5 + 7. + (58. if i > 2 else 0.)
		var mark:float = 25. if count <= 2 else (15. if i < 3 else 46.)
		if e.hard: mark *= .79
		var offset := lerpf(waiting, mark, leap)
		Duets._walk(s, pet, base.x + side * offset, e.lane, 369., dt)
		pet.direction = -side
		if Duets._cue(e, "tap" + str(i), _start(i, count) + .58):
			if e.hard: s._burst(pet.center, s.MAPLE, 4)
		weight += smoothstep(.48, .63, u)
		kick += 1. - smoothstep(0., .17, absf(.63 - u))
	var spring := smoothstep(4.19, SPRING, t)
	var dip := .47 * weight / count + .125 * kick + .14 * smoothstep(3.61, 4.16, t)
	e.press = .04 * kick if e.hard else dip * (1. - spring)


static func _bounce_pose(s, e:Dictionary, b) -> void:
	var i:int = e.cast.find(b)
	var t:float = e.age
	if b.motion > 0. and t < SPRING: return
	if i == 0:
		if t >= SPRING: return
		b.squish = Vector2(1. / sqrt(1. - e.press), 1. - e.press)
		b.lean = 0.
		return
	var count:int = e.cast.size() - 1
	var perched := minf(1., (51. if count <= 2 else 40.) / b.size.x)
	if t >= SPRING:
		b.zoom = lerpf(perched, 1., smoothstep(SPRING, SPRING + .40, t))
		return
	var u:float = t - _start(i, count)
	if u <= 0.: return
	var leap := clampf(u / .58, 0., 1.)
	var high := 4. * leap * (1. - leap)
	var surface:float = e.cast[0].size.y * (1. - e.press) * (.80 if i <= 2 else .58)
	var lift:float = surface * leap + high * 53.
	if e.hard and u >= .58:
		lift += 21. * absf(sin((u - .58) * 10.4)) * exp(-3.6 * (u - .58))
	var dip := .17 * (1. - smoothstep(.0, .14, absf(u - .61)))
	b.zoom = lerpf(1., perched, leap)
	b.above = minf(lift, s._floor_y(b) - b.size.y * b.zoom - 5.)
	b.squish = Vector2(1. + dip * .6, 1. - dip)
	b.lean += b.direction * (.24 * sin(leap * TAU) + .05 * sin(9. * u))
	if b.id == 1 and leap < 1.: b.frame = s._poses.mini_air
	if e.hard and .58 < u and u < 1.05: b.icon = "!"


static func _sofa(s, e:Dictionary, dt:float) -> void:
	var frog = e.cast[0]
	var seat = e.cast[1]
	var t:float = e.age
	if not e.has("lane"):
		_lane(s, e, seat, 178., 93.)
		s.social.front[frog] = true
	var sit := smoothstep(.48, 1.24, t) * (1. - smoothstep(4.85, 5.64, t))
	var sink := smoothstep(1.10, 1.40, t) * (1. - smoothstep(4.50, 5.06, t))
	e.press = sink * (.59 + .028 * sin(t * 3.5) + .073 * exp(-3. * absf(t - 1.41)) * cos(15. * (t - 1.41)))
	e.sit = sit
	Duets._walk(s, seat, e.anchor, e.lane, 105., dt)
	Duets._walk(s, frog, seat.x - e.dir * lerpf(78., 9., sit), e.lane, 175., dt)
	frog.direction = -e.dir
	seat.direction = e.dir


static func _sofa_pose(s, e:Dictionary, b) -> void:
	if b.motion > 0.: return
	if b == e.cast[1]:
		b.squish = Vector2(1. + .71 * e.press, 1. - e.press)
		b.lean = 0.
		return
	var t:float = e.age
	var arc:float = 4. * e.sit * (1. - e.sit)
	b.sleep = t > 1.36 and t < 4.67
	if e.sit > .70:
		b.frame = s._poses.seated
		b.flip = b.direction > 0
		b.zoom = .86
	b.lean = e.dir * (.09 + .043 * sin(3.5 * t)) * e.sit
	var support:float = e.cast[1].size.y * .79 * (1. - e.press) - 12.
	b.above = minf(e.sit * support + arc * 31., s._floor_y(b) - b.zoom * b.size.y - 4.)


static func tick(s, e:Dictionary, dt:float) -> void:
	match e.kind:
		"stack": _stack(s, e, dt)
		"bounce": _bounce(s, e, dt)
		"sofa": _sofa(s, e, dt)


static func pose(s, e:Dictionary, b) -> void:
	if not e.has("lane"): return
	match e.kind:
		"stack": _stack_pose(s, e, b)
		"bounce": _bounce_pose(s, e, b)
		"sofa": _sofa_pose(s, e, b)


static func draw(s, e:Dictionary) -> void:
	if e.kind == "bounce" and e.get("hard", false) and SPRING + .36 < e.age and e.age < e.duration - .22:
		for i in range(1, e.cast.size()):
			var b = e.cast[i]
			for j in 3:
				var a:float = e.age * 7. + j * TAU / 3.
				var p:Vector2 = b.center + Vector2(14. * sin(a), -b.box.size.y * .5 - 6. + 3. * cos(a))
				s._star(p, 3.1, Color("ffb135"))
				s._star(p, 1.7, s.PAPER)
