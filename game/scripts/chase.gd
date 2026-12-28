extends RefCounted
## The cat's sprint uses the same rotating views as its solo idle. A bean
## stays a real actor even on the mouse's hands, so a hit can knock it off.

static func _run(s, b, x:float, lane:float, speed:float, dt:float) -> void:
	if b.motion <= 0.:
		s.social.move(s, b, s._fit_x(b, x), maxf(s._top_edge(b), lane), speed, dt)


static func _room(s, b, d:int, needed:float) -> int:
	var space:float = s._right - b.x if d > 0 else b.x
	return -d if space < minf(needed, s._right * .5) else d


static func _spin(s, cat, age:float) -> void:
	if cat.motion > 0. or age < 0. or age > 1.85: return
	var turn:int = s._cat_view(age)
	if turn >= 0 and s._poses.has("cat_turn"):
		cat.frame = s._poses.cat_turn[mini(turn, 10 - turn)]
		cat.flip = (turn > 5) != (cat.direction < 0)
	var lift := smoothstep(.06, .24, age) * (1. - smoothstep(1.57, 1.77, age))
	cat.squish.y = 1. - .24 * lift
	cat.above = minf(s._floor_y(cat) - cat.size.y - 4., cat.size.y * .60 * lift)
	cat.lean *= 1. - lift


static func _hunt(s, e:Dictionary, dt:float) -> void:
	var cat = e.cast[0]
	var mouse = e.cast[1]
	var t:float = e.age
	var d:int = e.dir
	if t < 2.89:
		var gap:float = (cat.size.x + mouse.size.x) * .5
		# A moment of eye contact, then a sprint and a last-second dodge.
		var lead := gap + 13. + 48. * smoothstep(.69, 1.42, t) - 55. * smoothstep(1.94, 2.88, t)
		var pace := 154. * smoothstep(.65, 1.16, t)
		_run(s, mouse, mouse.x + d * pace * dt, e.lane, 193., dt)
		_run(s, cat, mouse.x - d * lead, e.lane, 247., dt)
		cat.direction = d
		mouse.direction = -d if t < .65 else d
		if t >= .65 and not e.has("startled"):
			e.startled = true
			mouse.vy = 140.
	elif not e.has("dodge"):
		e.dodge = true
		s._burst(mouse.center, s.MAPLE, 5)
		# The mouse ducks under the spinning cat. Both keep their momentum.
		s.social.launch(s, mouse, -d * 525., 0.)
		mouse.direction = -d
	elif t < 3.58:
		_run(s, cat, cat.x + d * 85., e.lane, 172. * (1. - smoothstep(3.08, 3.57, t)), dt)
	elif t > 3.85:
		cat.direction = 1 if mouse.x > cat.x else -1
		if not e.has("lost"):
			e.lost = true
			s._say(cat, "鼠呢？", "Where'd it go?", 1.21)


static func _carry(s, e:Dictionary, dt:float) -> void:
	var mouse = e.cast[0]
	var bean = e.cast[1]
	var t:float = e.age
	var d:int = e.heading
	if t < .79:
		var gap:float = (mouse.size.x + bean.size.x) * .5
		_run(s, mouse, bean.x - gap * e.dir, e.lane, 232., dt)
		_run(s, bean, bean.x, e.lane, 180., dt)
		mouse.direction = e.dir
	elif t < e.release:
		var stride := smoothstep(1.28, 1.62, t) * (1. - smoothstep(e.release - .40, e.release, t))
		_run(s, mouse, mouse.x + d * 96. * stride * dt, e.lane, 160., dt)
		mouse.direction = d
		if not e.has("dropped"):
			if bean.motion > 0. or mouse.motion > 0. or s._gap(mouse, bean) > mouse.size.x * 1.19:
				e.dropped = true
				bean.y = maxf(bean.y, bean.above)
			else:
				_run(s, bean, mouse.x, s._floor_y(mouse), 218., dt)
				bean.direction = d
				if t >= 1.32 and not e.has("lifted"):
					e.lifted = true
					s._burst(bean.center, s.MAPLE, 5)
	elif not e.has("thrown") and not e.has("dropped"):
		e.thrown = true
		var side := _room(s, mouse, d, 140.)
		mouse.direction = side
		bean.y = maxf(bean.y, bean.above)
		s.social.launch(s, bean, side * 341., 184.)
		bean.spin = side * 10.
		s._say(bean, "我自己会滚！", "I can roll!", 1.12)

	# Stagger the pursuit so each new animal joins at its actual position.
	for i in range(2, e.cast.size()):
		if t < .86 + (i - 2) * .46: continue
		var runner = e.cast[i]
		var lead = mouse if i == 2 else e.cast[i - 1]
		var gap:float = (lead.size.x + runner.size.x) * .5 + 17.
		_run(s, runner, lead.x - d * gap, e.lane, 164. + i * 14., dt)
		if t >= 2.35: runner.direction = d


static func tick(s, e:Dictionary, dt:float) -> void:
	if not e.has("lane"):
		var a = e.cast[0]
		var b = e.cast[1]
		e.lane = (s._floor_y(a) + s._floor_y(b)) * .5
		for pet in e.cast: e.lane = maxf(e.lane, s._top_edge(pet))
		if e.kind != "hunt":
			# Reserve room above the arms when starting at the top of a desktop.
			e.lane = minf(s._ground, maxf(e.lane, a.size.y + b.size.y + 14.))
			var preferred:int = e.dir
			if e.cast.size() > 2: preferred = -1 if e.cast[2].x > a.x else 1
			e.heading = _room(s, a, preferred, 257.)
			e.release = e.duration - 1.26
	if e.kind == "hunt": _hunt(s, e, dt)
	else: _carry(s, e, dt)


static func pose(s, e:Dictionary, b) -> void:
	var t:float = e.age
	if e.kind == "hunt":
		if b == e.cast[0]:
			if t < 1.14: b.squish.y -= .16 * sin(PI * t / 1.14)
			_spin(s, b, t - 1.66)
		elif t > .29 and t < 1.08: b.icon = "!"
		elif t >= 2.79 and t < 3.37:
			var duck := smoothstep(2.79, 2.98, t) * (1. - smoothstep(3.22, 3.37, t))
			b.squish = Vector2(1. + .14 * duck, 1. - .53 * duck)
			b.lean *= 1. - duck
		return
	if b.id == 11:
		_spin(s, b, t - 2.48)
		return
	if not e.has("release") or e.has("dropped") or b.motion > 0.: return
	var mouse = e.cast[0]
	if b == mouse:
		if t < .90:
			b.squish.y -= .19 * smoothstep(.45, .76, t) * (1. - smoothstep(.76, .90, t))
		elif t < e.release + .19:
			b.frame = s._poses.lift
			b.flip = b.direction < 0
			b.lean *= .43
	elif b == e.cast[1] and t >= .79 and t < e.release:
		var u := smoothstep(.79, 1.27, t)
		var lift:float = (.94 * mouse.size.y + 4. * absf(sin(mouse.step))) * u
		b.above = minf(s._floor_y(b) - b.size.y - 4., lift + 31. * sin(PI * u))
		b.lean = e.dir * TAU * u + .14 * sin(t * 10.) * u
