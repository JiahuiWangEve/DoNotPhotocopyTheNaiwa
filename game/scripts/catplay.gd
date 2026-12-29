extends RefCounted
## A cautious paw, a pause, and then a decision the cat won't take back.
const Duets = preload("res://scripts/duets.gd")
const TAPS := [.93, 2.20, 3.86]
const SLAP := .82
# The dog takes two seconds to process the insult. It gets the next strike.
const FLURRY := [3.08, 3.29, 3.46, 3.62, 3.77, 3.91, 4.04, 4.16, 4.28, 4.40, 4.52]
const BREAK := 4.71


static func _reach(s, b) -> float:
	var pose:Texture2D = s._poses.get("cat_swat" if b.id == 11 else "dog_swat")
	if not pose: return b.size.x * .5
	return b.size.y * .5 * pose.get_width() / pose.get_height()


static func _setup(s, e:Dictionary) -> void:
	var cat = e.cast[0]
	var other = e.cast[1]
	e.lane = maxf(maxf(s._top_edge(cat), s._top_edge(other)), (s._floor_y(cat) + s._floor_y(other)) * .5)
	e.gap = maxf((cat.size.x + other.size.x) * .44, _reach(s, cat) + other.size.x * (.39 if e.kind == "swat" else .27))
	e.unit = minf(cat.size.y, other.size.y) / 78.
	# Leave room for the two nudges. Move to these marks gradually even if
	# the pair was dropped in a corner or directly on top of each other.
	var margin:float = e.gap * .5 + maxf(_reach(s, cat), other.size.x * .5) + 8.
	var extra:float = (82. if e.kind == "swat" else 20.) * e.unit
	var lo:=minf(s._right * .5, margin + (extra if e.dir < 0 else 0.))
	var hi:=maxf(s._right * .5, s._right - margin - (extra if e.dir > 0 else 0.))
	e.home = clampf((cat.x + other.x) * .5, lo, hi)
	s.social.front[cat] = true


static func _touching(s, e:Dictionary) -> bool:
	var a = e.cast[0]
	var b = e.cast[1]
	return a.motion <= 0. and b.motion <= 0. and s._gap(a, b) <= e.gap + 9. and absf(a.y - b.y) < .46 * a.size.y


static func _impact(s, e:Dictionary, striker:int, strength:float) -> void:
	var attacker = e.cast[striker]
	var target = e.cast[1-striker]
	s.social.front.erase(target)
	s.social.front[attacker] = true
	var egg:bool = target.id == 2
	var offset:=Vector2(-attacker.direction * target.size.x * (.43 if egg else .29), -target.size.y * (.03 if egg else .17))
	e.hit = target.center + offset
	e.flash = e.age
	e.strength = strength * e.unit
	if strength >= 1.: s._burst(e.hit, s.MAPLE, 5)


static func _pulse(t:float, peak:float, before:float, after:float) -> float:
	return smoothstep(peak - before, peak, t) * (1. - smoothstep(peak, peak + after, t))


static func _swat(s, e:Dictionary, dt:float) -> void:
	var cat = e.cast[0]
	var egg = e.cast[1]
	var t:float = e.age
	var d:int = e.dir
	if e.has("sent"):
		cat.direction = 1 if egg.x >= cat.x else -1
		return
	var follow:=0.
	var push:=0.
	var ready:=0.
	for i in 3:
		var u:float = t - TAPS[i]
		ready += _pulse(u, -.15, .22, .15) * (16. if i == 2 else 5.)
		if i == 2 or not e.get("tap"+str(i),false): continue
		var length:=15. if i == 0 else 29.
		# The egg coasts to a stop before the cat takes another step.
		push += length * (1. - pow(1. - clampf(u / .42, 0., 1.), 3.))
		follow += length * smoothstep(.66, 1.04, u)
	var old:float = egg.x
	Duets._walk(s, cat, e.home + d * ((follow - ready) * e.unit - e.gap * .5), e.lane, 253., dt)
	Duets._walk(s, egg, e.home + d * (push * e.unit + e.gap * .5), e.lane, 253., dt)
	cat.direction = d
	egg.direction = -d
	if t >= TAPS[0] and egg.motion <= 0.:
		e.turn = e.get("turn",0.) + (egg.x - old) / maxf(1., egg.size.y * .46)
	for i in 3:
		if not Duets._cue(e, "beat"+str(i), TAPS[i]): continue
		if i == 2: e.sent = true
		if not _touching(s, e): continue
		e["tap"+str(i)] = true
		_impact(s, e, 0, [.38,.55,1.18][i])
		if i < 2:
			egg.vy = 43. + 28. * i
		else:
			egg.angle = e.get("turn", 0.)
			egg.spin = d * 18.
			s.social.launch(s, egg, d * 621., 271.)


static func _slap(s, e:Dictionary, dt:float) -> void:
	var cat = e.cast[0]
	var dog = e.cast[1]
	var t:float = e.age
	var d:int = e.dir
	if t >= BREAK:
		if Duets._cue(e, "apart", BREAK) and _touching(s, e):
			_impact(s, e, 0, 1.25)
			s.social.launch(s, cat, -d * 176., 152.)
			s.social.launch(s, dog, d * 151., 138.)
		if t > 5.21: cat.direction = -d
		if t > 5.43: dog.direction = d
		return
	var flurry:=smoothstep(2.77, 3.07, t)
	var stagger:=smoothstep(SLAP, 1.01, t) * (1. - flurry)
	var gap:float = e.gap + e.unit * (18. * stagger + 9. * _pulse(t, .65, .23, .17) - flurry * (5. + 4. * sin(t * 22.)))
	Duets._pair(s, e, gap, 245., dt)
	cat.direction = d
	dog.direction = -d
	if Duets._cue(e, "startled", SLAP) and _touching(s, e):
		_impact(s, e, 0, 1.)
		dog.vy = 133.
	for i in FLURRY.size():
		if not Duets._cue(e, "hit"+str(i), FLURRY[i]): continue
		if not _touching(s, e): continue
		var striker:=1 - (i % 2)
		_impact(s, e, striker, .72 if i % 3 else .94)
		e.cast[1-striker].vy = 66. + (i % 3) * 13.


static func tick(s, e:Dictionary, dt:float) -> void:
	if not e.has("lane"): _setup(s, e)
	if e.kind == "swat": _swat(s, e, dt)
	else: _slap(s, e, dt)


static func _paw(s, b, swing:float) -> void:
	var frame:Texture2D = s._poses.get("cat_swat" if b.id == 11 else "dog_swat")
	if frame:
		b.frame = frame
		b.flip = b.direction < 0
	b.lean = b.direction * (-.28 + .38 * swing)


static func pose(s, e:Dictionary, b) -> void:
	if b.motion > 0.: return
	var t:float = e.age
	var cat:bool = b == e.cast[0]
	if e.kind == "swat":
		if not cat:
			if not e.has("sent"): b.lean += e.get("turn", 0.)
			elif t < 4.67: b.icon = "!"
			return
		for i in 3:
			var u:float = t - TAPS[i]
			if u >= -.19 and u < .18:
				_paw(s, b, smoothstep(-.13, .015, u))
			elif u >= .18 and u < .91:
				b.lean += b.direction * .21 * _pulse(u, .48, .30, .43)
		b.squish.y -= .17 * _pulse(t, 3.64, .36, .16)
		return
	if t >= BREAK: return
	if t < 2.81:
		if cat:
			# The cat sits much lower. Lift the outstretched paw from
			# shoulder height to the dog's cheek, then plant the feet.
			var reach:=_pulse(t, SLAP, .16, .21)
			b.above = maxf(b.above,b.size.y * .19 * reach)
			if t >= .67 and t < 1.:
				_paw(s, b, smoothstep(.68, SLAP, t))
				b.lean -= b.direction * .13 * reach
		else:
			b.lean += e.dir * (.37 * _pulse(t, .97, .15, .23) + .13 * _pulse(t, 1.61, .46, 1.14))
			if t >= 1.31 and t < 2.53: b.icon = "?"
			b.squish.y -= .14 * _pulse(t, 2.78, .23, .19)
		return
	var swing:=0.
	var recoil:=0.
	for i in FLURRY.size():
		var beat:=_pulse(t, FLURRY[i], .115, .13)
		if cat == (i % 2 == 1): swing += beat
		else: recoil += beat
	if t > (3.16 if cat else 2.91):
		_paw(s, b, swing + _pulse(t, BREAK, .13, .1))
		b.squish.y -= .08 * recoil
		b.above = maxf(b.above, b.size.y * (.17 if cat else .09) * swing)


static func draw(s, e:Dictionary) -> void:
	if not e.has("hit"): return
	var age:float = (e.age - e.flash) / .17
	if age >= 1.: return
	var r:float = e.strength * (1. - age * age)
	var point:Vector2 = e.hit
	s._star(point, r * 12., s.CORAL)
	s._star(point, r * 8.5, s.PAPER)
	for i in 4:
		var ray:=Vector2.from_angle((i + .5) * PI * .5)
		var p:Vector2 = point + ray * (12. + age * 13.) * e.strength
		s.draw_line(p, p + ray * 7. * r, s.MAPLE, maxf(.4, 2.6 * r), true)
