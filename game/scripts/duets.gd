extends RefCounted
## Short, interruptible encounters. Only the simulation advances cues or launches
## a buddy. The stage may ask for the same pose several times in one frame.

static func _cue(e:Dictionary, key:String, at:float) -> bool:
	if e.age < at or e.has(key): return false
	e[key] = true
	return true


static func _walk(s, b, x:float, floor_y:float, speed:float, dt:float) -> void:
	if b.motion <= 0.:
		s.social.move(s, b, s._fit_x(b, x), maxf(s._top_edge(b), floor_y), speed, dt)


static func _pair(s, e:Dictionary, gap:float, speed:float, dt:float) -> void:
	var a = e.cast[0]
	var b = e.cast[1]
	var offset:float = gap * e.dir * .5
	# Shift both marks together at an edge to preserve the gap.
	var mid:float = s._fit_x(a, e.home - offset) + offset
	mid = s._fit_x(b, mid + offset) - offset
	_walk(s, a, mid - offset, e.lane, speed, dt)
	_walk(s, b, mid + offset, e.lane, speed, dt)


static func _open_side(s, b, preferred:int, space:float) -> int:
	var room:float = s._right - b.x if preferred > 0 else b.x
	return -preferred if room < minf(space, s._right * .5) else preferred


static func tick(s, e:Dictionary, dt:float) -> void:
	var a = e.cast[0]
	var b = e.cast[1]
	var t:float = e.age
	var d:int = e.dir
	if not e.has("home"):
		e.home = (a.x + b.x) * .5
		e.lane = maxf(maxf(s._top_edge(a), s._top_edge(b)), (s._floor_y(a) + s._floor_y(b)) * .5)
		e.gap = (a.size.x + b.size.x) * .5
	match e.kind:
		"copy":
			if _cue(e, "trail", 0.):
				e.lead = s._fit_x(a, a.x - d * 57.)
				e.tail = s._fit_x(b, e.lead + d * (e.gap + 10.))
				e.lead = s._fit_x(a, e.tail - d * (e.gap + 10.))
			for i in 2:
				var who = e.cast[i]
				var u:float = t - i * .5
				if u < 0.: continue
				if u < 1.32: _walk(s, who, e.lead if i == 0 else e.tail, e.lane, 109., dt)
				who.direction = -d
				if _cue(e, "hop" + str(i), .34 + i * .5):
					who.vy = 211. if i == 0 else 179.
		"twins":
			if t < .72:
				_pair(s, e, e.gap * (1.28 - .48 * smoothstep(.33, .72, t)), 190., dt)
			elif t < 1.14:
				_pair(s, e, a.size.y * 1.22, 150., dt)
			a.direction = d
			b.direction = -d
			if _cue(e, "bonk", .72):
				a.vy = 83.
				b.vy = 83.
				s._burst((a.center + b.center) * .5, s.MAPLE, 5)
			if _cue(e, "up", 2.84):
				a.vy = 110.
				b.vy = 110.
		"bowling":
			if _cue(e, "runup", 0.):
				var edge:float = minf(s._right * .5, e.gap + 67.)
				e.home = clampf(e.home, edge, s._right - edge)
			if t < .87:
				_pair(s, e, e.gap + 38. - 43. * smoothstep(.44, .87, t), 210., dt)
			if _cue(e, "strike", .87) and s._gap(a, b) <= e.gap + 12.:
				s._burst((a.center + b.center) * .5, s.CORAL, 8)
				s.social.launch(s, b, d * 571., 202.)
				b.spin = d * 17.
				s.social.launch(s, a, -d * 93., 119.)
				a.spin = -d * 3.
		"spring":
			if t < 1.16:
				if t >= .20:
					var speed := minf(330., s._gap(a, b) / maxf(.82 - t, dt))
					_walk(s, a, b.x, s._floor_y(b), speed, dt)
				if _cue(e, "landed", .82):
					e.contact = s._gap(a, b) < b.size.x * .47
					if e.contact: s._burst(a.center, s.MAPLE, 4)
			elif _cue(e, "boing", 1.16) and e.get("contact", false) and s._gap(a, b) < b.size.x * .47:
				# Continue the take-off from the top of the spring. From here on
				# gravity, collisions with bystanders and wall rebounds are real.
				a.y = minf(b.size.y * .94, s._floor_y(a) - a.size.y - 4.)
				var room:float = maxf(0., s._floor_y(a) - a.size.y - a.y - 5.)
				var side := _open_side(s, a, d, 302.)
				s.social.launch(s, a, side * 656., minf(436., sqrt(1340. * room)))
				a.spin = side * 13.
				b.squeeze_speed = 1.24
				s._say(b, "很稳定。", "Very stable.", 1.3)
		"gild", "oracle", "crow":
			if t < .70: _pair(s, e, e.gap + 14., 149., dt)
			a.direction = d
			b.direction = -d
			if e.kind == "gild" and _cue(e, "bless", 1.88):
				s._burst(b.center, s.MAPLE, 12)
				b.vy = 202.
			if e.kind == "oracle":
				if _cue(e, "call", 1.07): s._say(a, "听见了吗？", "Can you hear me?", 1.42)
				if _cue(e, "reply", 3.31): s._say(b, "没信号。", "No signal.", 1.28)
			if e.kind == "crow" and _cue(e, "alarm", 1.08):
				s._say(a, "喔——！", "Cock-a-doodle-doo!", 1.28)
				b.vy = 175.
				b.mood.set_mode("angry", 9., false)
		"parade":
			if _cue(e, "march", 0.): e.heading = _open_side(s, a, -d, 286.)
			var heading:int = e.heading
			for i in e.cast.size():
				var member = e.cast[i]
				if t < i * .15: continue
				if i == 0:
					_walk(s, a, s._right if heading > 0 else 0., e.lane, 44., dt)
				else:
					var prev = e.cast[i - 1]
					var gap:float = (prev.size.x + member.size.x) * .5 + 9.
					_walk(s, member, prev.x - heading * gap, e.lane, 147., dt)
				member.direction = heading
				if _cue(e, "bless" + str(i), 1.04 + .42 * i):
					s._burst(member.center, s.MAPLE, 6)
					if member.id not in [7, 14, 15, 17]: member.mood.set_mode("happy", 15., false)


static func _phone(s, b, t:float) -> void:
	if t < 0. or t >= 2.30: return
	b.flip = b.direction > 0
	if t < .21 or t >= 2.04:
		b.frame = s._poses.lower
	elif t < 1.59:
		b.frame = s._poses.screen
		b.lean += b.direction * (.075 + .023 * sin(t * 10.))
	else:
		b.frame = s._poses.glance
		b.lean -= b.direction * .062


static func _press(t:float) -> float:
	return .58 * smoothstep(.82, 1.01, t) * (1. - smoothstep(1.01, 1.16, t))


static func pose(s, e:Dictionary, b) -> void:
	var t:float = e.age
	var first:bool = b == e.cast[0]
	var d:int = e.dir if first else -e.dir
	match e.kind:
		"copy":
			var u:float = t if first else t - .5
			b.lean += b.direction * .27 * smoothstep(1.24, 1.49, u) * (1. - smoothstep(1.88, 2.23, u))
			_phone(s, b, u - 2.50)
		"twins":
			if t < 1.:
				b.lean += d * .82 * smoothstep(.76, 1., t)
			elif t < 2.84:
				b.frame = s._poses.mini_fall
				b.flip = d < 0
				# mini_fall is landscape. Match the standing height to its width.
				b.zoom = 1.19 * b.frame.get_height() / b.frame.get_width()
				b.lean = -.055 * d * smoothstep(1.24, 1.5, t) * (1. - smoothstep(2.52, 2.82, t))
				if 1.44 + (0. if first else .21) < t and t < 2.49: b.icon = "?"
			else:
				b.lean += d * .36 * (1. - smoothstep(2.84, 3.03, t))
		"bowling":
			if first and t < .87:
				b.lean += d * (-.39 * smoothstep(0., .41, t) + .96 * smoothstep(.43, .87, t))
			if not first and .87 <= t and t < 1.47: b.icon = "!"
		"spring":
			if t >= 1.16: return
			if first:
				if b.motion > 0. or (t >= .82 and not e.get("contact", false)): return
				var u := clampf((t - .20) / .62, 0., 1.)
				var base:float = e.cast[1].size.y * .94 * (1. - _press(t))
				var jump := u * base + 278. * u * (1. - u)
				b.above = minf(jump, s._floor_y(b) - b.size.y - 4.)
				b.lean += d * .52 * sin(u * TAU)
			elif e.get("contact", false):
				var height := 1. - _press(t)
				b.squish = Vector2(1. / sqrt(height), height)
		"gild", "oracle":
			if first:
				var lift := smoothstep(.45, 1.41, t) * (1. - smoothstep(3.32, 4.49, t))
				# The stage eases from the previous frame's lift. Set a minimum
				# here so several pose queries cannot accumulate upward drift.
				b.above = minf(maxf(b.above, 43. * lift), s._floor_y(b) - b.size.y - 5.)
				b.lean += d * .15 * lift
				if lift > .82: b.icon = "star"
			elif e.kind == "oracle":
				b.lean += d * .21 * smoothstep(.98, 1.48, t) * (1. - smoothstep(1.69, 2.20, t))
				_phone(s, b, t - 2.34)
			elif t >= 1.88:
				b.frame = s._tex[17]
				b.icon = "star"
		"crow":
			if first:
				var inhale := smoothstep(.41, 1.04, t) * (1. - smoothstep(1.04, 1.21, t))
				var call := smoothstep(1.04, 1.21, t) * (1. - smoothstep(2.23, 2.68, t))
				b.lean += d * (.19 * inhale - .24 * call)
				b.squish.y += -.18 * inhale + (.08 + .031 * sin(t * 33.)) * call
			elif t >= 1.08:
				var shake := sin((t - 1.08) * 39.) * (1. - smoothstep(1.83, 2.84, t))
				b.lean += .11 * shake
				b.squish += Vector2(-.047, .09) * shake
				if t < 2.34: b.icon = "!"
		"parade":
			var i:int = e.cast.find(b)
			var u := t - .15 * i
			if u < 0.: return
			b.above += 8. * absf(sin(u * 5.)) * smoothstep(0., .31, u) * smoothstep(0., .36, e.duration - t)
			if t >= 1.04 + .42 * i:
				if b.id == 7: b.frame = s._tex[17]
				if b.id in [7, 14, 15, 17]: b.icon = "star"
