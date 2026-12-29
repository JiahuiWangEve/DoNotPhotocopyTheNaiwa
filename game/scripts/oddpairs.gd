extends RefCounted
## Every mark is relative to the encounter. Other pets can still bump a
## performer, and all three routines hand the landing back to the stage.
const Duets = preload("res://scripts/duets.gd")
const SITS := [.48, 1.94, 3.28]
const BITES := [1.05, 1.48, 2.17]


static func _setup(s, e:Dictionary) -> void:
	var a = e.cast[0]
	var b = e.cast[1]
	e.home = (a.x + b.x) * .5
	e.gap = (a.size.x + b.size.x) * .5
	e.lane = maxf(maxf(s._top_edge(a), s._top_edge(b)), (s._floor_y(a) + s._floor_y(b)) * .5)
	match e.kind:
		"quantum":
			var pad := minf(e.gap + 11., s._right * .5)
			e.origin = clampf(e.home, pad, s._right - pad)
			e.heading = 1 if e.origin <= s._right * .5 else -1
			e.lane = minf(s._ground, maxf(e.lane, a.size.y + 53.))
			e.stride = minf(TAU * a.size.y * .45, maxf(e.origin, s._right - e.origin) - pad)
		"toilet":
			# Leave a runway on the open side. The hen misses three times.
			var pad := minf(a.size.x * .54 + 6., s._right * .5)
			e.origin = clampf(b.x, pad, s._right - pad)
			e.heading = 1 if e.origin <= s._right * .5 else -1
			e.stride = minf(b.size.x * .99, (maxf(e.origin, s._right - e.origin) - pad) / 3.35)
			e.lane = minf(s._ground, maxf(e.lane, a.size.y + b.size.y + 13.))
			s.social.front[a] = true
		"fake":
			var pad := minf(141., s._right * .5)
			e.home = clampf(e.home, pad, s._right - pad)
			s.social.front[a] = true


static func _quantum(s, e:Dictionary, dt:float) -> void:
	var a = e.cast[0]
	var b = e.cast[1]
	var t:float = e.age
	if t >= 3.94:
		if Duets._cue(e, "break_link", 3.94):
			s._burst((a.center + b.center) * .5, s.MINT, 6)
			for pet in e.cast:
				if pet.motion > 0.: continue
				var side:int = -e.dir if pet == a else e.dir
				s.social.launch(s, pet, side * 342., 195.)
				pet.spin = side * 14.
				pet.direction = side
		return
	var link := smoothstep(.48, .77, t) * (1. - smoothstep(3.60, 3.94, t))
	var distance:float = e.heading * e.stride * (smoothstep(.94, 1.93, t) - smoothstep(2.42, 3.43, t))
	e.home = e.origin + distance
	Duets._pair(s, e, e.gap - 3. + 19. * link, 301., dt)
	if Duets._cue(e, "paired", .48): s._burst((a.center + b.center) * .5, s.MINT, 4)
	if Duets._cue(e, "skip", 2.58):
		for pet in e.cast:
			if pet.motion <= 0.: pet.vy = 222.
	for pet in e.cast:
		if pet.motion > 0.: continue
		pet.direction = e.heading if t > .48 else (e.dir if pet == a else -e.dir)
		# Use one phase for both, even when the desktop scales their bodies.
		pet.roll = wrapf(distance / maxf(1., a.size.y * .45), -PI, PI)


static func _toilet(s, e:Dictionary, dt:float) -> void:
	var hen = e.cast[0]
	var seat = e.cast[1]
	var t:float = e.age
	var approach := smoothstep(SITS[0], SITS[0] + .51, t)
	var x:float = e.origin - e.dir * e.gap * (1. - approach)
	var dest:float = e.origin
	for i in SITS.size():
		var u:float = t - SITS[i]
		var stride:float = e.stride * e.heading * (1.35 if i == 2 else 1.)
		# The seat starts slipping just as the hen settles, one beat earlier
		# each time. Only the next hop catches up with its new position.
		dest += stride * smoothstep(.59 - .07 * i, 1.07 - .07 * i, u)
		if i + 1 < SITS.size(): x += stride * smoothstep(SITS[i+1], SITS[i+1] + .51, t)
		if Duets._cue(e, "sit" + str(i), SITS[i] + .51):
			if s._gap(hen, seat) < seat.size.x * .62: seat.squeeze_speed = 2.54
	Duets._walk(s, hen, x, e.lane, 310., dt)
	Duets._walk(s, seat, dest, e.lane, 365., dt)
	hen.direction = e.dir if t < 1.48 else e.heading
	seat.direction = e.heading
	if Duets._cue(e, "look", 4.50):
		hen.vy = 102.
		s._say(hen, "？", "?", .92)


static func _fake(s, e:Dictionary, dt:float) -> void:
	var mouse = e.cast[0]
	var gold = e.cast[1]
	var t:float = e.age
	if t < 2.66:
		# The incisors are a quarter of one body height ahead of the
		# mouse's pivot, level with the left edge of the top coil.
		var reach:float = mouse.size.y * .24 + gold.size.x * .25
		var gap := lerpf(e.gap + 5., reach, smoothstep(.42, .91, t))
		for i in BITES.size():
			var at:float = BITES[i]
			gap += 8. * smoothstep(at - .24, at - .12, t) * (1. - smoothstep(at - .12, at, t))
			if Duets._cue(e, "bite" + str(i), at) and s._gap(mouse, gold) < reach + 16.:
				gold.squeeze_speed = .73
				if i == 2: s._burst(gold.center + Vector2(-e.dir * gold.size.x * .1, gold.size.y * .04), s.MAPLE, 3)
		Duets._pair(s, e, gap, 246., dt)
		mouse.direction = e.dir
		gold.direction = -e.dir
	elif Duets._cue(e, "ouch", 2.66):
		if mouse.motion <= 0.: s.social.launch(s, mouse, -e.dir * 112., 171.)
		s._say(mouse, "假的！", "Fake!", 1.05)
	elif t > 3.38:
		mouse.direction = -e.dir
		Duets._walk(s, mouse, mouse.x - e.dir * 104., e.lane, 155., dt)
		if Duets._cue(e, "flee", 3.43): mouse.vy = 118.


static func tick(s, e:Dictionary, dt:float) -> void:
	if not e.has("lane"): _setup(s, e)
	match e.kind:
		"quantum": _quantum(s, e, dt)
		"toilet": _toilet(s, e, dt)
		"fake": _fake(s, e, dt)


static func _seat_pose(s, e:Dictionary, b) -> void:
	var t:float = e.age
	var seat = e.cast[1]
	for i in SITS.size():
		var u:float = t - SITS[i]
		if u <= 0. or u >= 1.28: continue
		var slip := smoothstep(.44, .62, u) * (1. - smoothstep(.79, 1.04, u))
		if b == seat:
			var wriggle := sin(TAU * (u - .55) * 2.) * slip
			b.squish.y = clampf(1. - b.squeeze - .24 * slip + .10 * wriggle, .49, 1.12)
			b.squish.x = 1. / sqrt(b.squish.y)
			b.lean = .14 * e.heading * wriggle
			return
		var hop := clampf(u / .51, 0., 1.)
		var slide := smoothstep(.60 - i * .055, 1.02 - i * .055, u)
		var rise:float = seat.size.y * (.81 - .25 * slip) * hop * (1. - slide)
		rise += 40. * 4. * hop * (1. - hop)
		b.above = minf(rise, s._floor_y(b) - b.size.y - 3.)
		b.lean = b.direction * (.21 * sin(hop * TAU) - .24 * slip)
		if u > .25 and u < 1.15:
			b.frame = s._poses.nest
			b.flip = b.direction < 0
			b.zoom = .77 - .10 * slip
		return


static func pose(s, e:Dictionary, b) -> void:
	var t:float = e.age
	match e.kind:
		"quantum":
			if t >= 3.94 or b.motion > 0.: return
			var squeeze := .18 * (1. - smoothstep(0., .17, absf(t - .48))) + .23 * smoothstep(3.73, 3.94, t)
			b.squish = Vector2(1. - squeeze, 1. + squeeze * .6)
			b.lean = b.roll
		"toilet":
			if b.motion <= 0.: _seat_pose(s, e, b)
		"fake":
			if b != e.cast[0] or t < .54: return
			if t < 2.48:
				if s._poses.has("mouse_bite"):
					b.frame = s._poses.mouse_bite
					b.flip = b.direction < 0
				var lean := .18 * smoothstep(.61, .94, t)
				for at in BITES:
					lean += .18 * (1. - smoothstep(.0, .14, absf(t - at)))
				b.lean = e.dir * lean
			elif t < 4.53 and s._poses.has("mouse_ouch"):
				b.frame = s._poses.mouse_ouch
				b.flip = b.direction < 0
			if t >= 2.17 and t < 3.28:
				var shake := sin(57. * (t - 2.17)) * (1. - smoothstep(2.70, 3.28, t))
				b.lean += .09 * shake
				b.squish.y += .047 * shake


static func draw(s, e:Dictionary) -> void:
	var a = e.cast[0]
	var b = e.cast[1]
	var t:float = e.age
	if e.kind == "quantum" and .49 < t and t < 3.91 and s._gap(a, b) < e.gap + 34.:
		var glow := smoothstep(.49, .77, t) * (1. - smoothstep(3.61, 3.91, t))
		for i in 2:
			var angle:float = PI * i + t * 8.
			var p:Vector2 = (a.center + b.center) * .5 + Vector2(6. * cos(angle), 9. * sin(angle))
			s.draw_circle(p, 4. * glow, Color(.41, .93, .86, .31), true, -1., true)
			s._star(p, 2.8 * glow, Color("dcfffa"))
	elif e.kind == "fake" and t > .80 and t < 2.52 and s._gap(a, b) < e.gap:
		var tip:Vector2 = b.center + Vector2(-e.dir * b.size.x * .25, -b.size.y * .22)
		for i in BITES.size():
			var u:float = (t - BITES[i]) / (.31 if i == 2 else .17)
			if u <= 0. or u >= 1.: continue
			for j in 3:
				var ray := Vector2.from_angle(-PI * .5 + (j - 1) * .92)
				var spark := tip + ray * (4. + 21. * u)
				var r := sin(u * PI) * (6. if i == 2 else 3.)
				s._star(spark, r, Color("ffb336"))
				s._star(spark, r * .61, Color("fffbd3"))
