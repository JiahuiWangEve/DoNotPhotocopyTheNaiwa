extends RefCounted
## Airborne encounters. Movement, landing and the actual hit masks stay with
## the stage. The droplets and transferred sparks are purely visual.
const Duets = preload("res://scripts/duets.gd")
const SLIP := 2.79

static func tick(s, e:Dictionary, dt:float) -> void:
	var a = e.cast[0]
	var b = e.cast[1]
	var t:float = e.age
	if not e.has("home"):
		e.gap = (a.size.x + b.size.x) * .5
		var edge := minf(s._right * .5, e.gap + 45.)
		e.home = clampf((a.x + b.x) * .5, edge, s._right - edge)
		var room := minf(s._ground, maxf(a.size.y, b.size.y) + 74.)
		e.lane = maxf(room, (s._floor_y(a) + s._floor_y(b)) * .5)
		if e.kind == "lift": s.social.front[a] = true
	match e.kind:
		"rain":
			if t < .86: Duets._pair(s, e, e.gap + 32., 202., dt)
		"charge":
			if t < .92: Duets._pair(s, e, e.gap + 42., 190., dt)
		"lift":
			# The angel's lower hand hooks under the frog's arm. Close the
			# gap in two steps, then let the floor solver handle both landings.
			if t < 1.03:
				Duets._pair(s, e, e.gap * (1.08 - .39 * smoothstep(.40, .98, t)), 172., dt)
			elif Duets._cue(e, "slipped", SLIP):
				for pet in e.cast:
					if pet.motion > 0.: continue
					pet.y = maxf(0., pet.above)
					pet.vy = -135. if pet == a else -95.
			elif t > 3.58:
				Duets._pair(s, e, e.gap + 6., 82., dt)
	a.direction = -e.dir if e.kind == "lift" else e.dir
	b.direction = -e.dir

static func _height(s, b, height:float, weight:float) -> void:
	var ceiling := maxf(0., s._floor_y(b) - b.size.y - 7.)
	b.above = lerpf(b.above, clampf(height, b.y, maxf(b.y, ceiling)), weight)

static func _charge(t:float) -> float:
	return smoothstep(.86, 3.34, t) * (1. - smoothstep(4.08, 5.30, t))

static func pose(s, e:Dictionary, b) -> void:
	if b.motion > 0.: return
	var first:bool = b == e.cast[0]
	var t:float = e.age
	var d:int = e.dir
	var weight := smoothstep(.25, .94, t) * (1. - smoothstep(e.duration - .62, e.duration, t))
	match e.kind:
		"rain":
			if first:
				var inhale := smoothstep(.48, .89, t) * (1. - smoothstep(.89, 1.18, t))
				var spray := smoothstep(.93, 1.23, t) * (1. - smoothstep(3.15, 3.65, t))
				_height(s, b, 14. + 17. * spray + 1.65 * sin(13. * t), weight)
				b.squish = Vector2(1. + inhale * .08, 1. - inhale * .14)
				b.lean = lerpf(b.lean, d * (-.20 * inhale + .27 * spray), weight)
				b.icon = ""
			else:
				var swell := smoothstep(1.39, 3.47, t)
				var u := maxf(0., t - 3.58)
				var recoil := exp(-3.5 * u) * cos(10. * u)
				var size := 1. + .45 * swell * recoil
				var pulse := .044 * sin(20. * t) * swell * (1. - smoothstep(3.39, 3.68, t))
				var press := pulse + .20 * sin(10. * u) * exp(-2.95 * u)
				b.squish *= Vector2(size / sqrt(1. - press), size * (1. - press))
				if t > 3.78 and t < 4.72: b.icon = "?"
		"lift":
			var pull := smoothstep(1., 1.59, t) * .48 - smoothstep(1.59, 1.90, t) * .28
			pull += smoothstep(1.90, 2.46, t) * .80
			var strain := sin(t * 36.) * pull
			var grip := smoothstep(.65, 1., t) * (1. - smoothstep(SLIP, SLIP + .31, t))
			if first:
				var flight:float = 21. + 48. * pull + strain * 2. if t < SLIP else b.y
				_height(s, b, flight, weight)
				b.lean = lerpf(b.lean, d * (-.25 + .06 * strain), grip)
				if t > 2.49 and t < 3.: b.icon = "!"
			elif t < SLIP:
				_height(s, b, 48. * pull + strain * 1.5, weight)
				b.lean = lerpf(b.lean, d * (.13 + .027 * strain), grip)
			if t >= SLIP:
				var impact:float = b.landing
				b.squish = Vector2(1. + .16 * impact, 1. - .29 * impact)
				if first: b.lean += d * .31 * smoothstep(3.15, 3.38, t) * weight
		"charge":
			var amount := _charge(t)
			var wave := sin(t * 4.)
			if first:
				b.tint = Color.WHITE.lerp(Color(.65, .66, .73), amount)
				_height(s, b, (26. + 5. * wave) * (1. - amount), weight)
				b.lean += d * .28 * amount
				b.squish = Vector2(1. + .08 * amount, 1. - .20 * amount)
				if t > 3.28 and t < 4.23: b.icon = "?"
			else:
				b.tint = Color.WHITE.lerp(Color(1.28, 1.18, 1.08), amount)
				_height(s, b, 10. + 49. * amount + wave * 4., weight)
				b.lean -= d * amount * .21

static func backdrop(s, e:Dictionary) -> void:
	if e.kind != "charge": return
	var amount := _charge(e.age)
	var glow := smoothstep(.16, .86, e.age) * (1. - smoothstep(4.64, 5.32, e.age))
	for i in 2:
		var pet = e.cast[i]
		var light := glow * (1. - amount if i == 0 else amount)
		if light < .02: continue
		var radius:float = pet.size.y * (.51 + .36 * light + .025 * sin(e.age * 9.))
		for j in 12:
			s.draw_circle(pet.center, radius * (1. - .057 * j), Color(1., .73, .18, light * (.011 + .011 * j)), true, -1., true)

static func _water(s, e:Dictionary) -> void:
	var a = e.cast[0]
	var b = e.cast[1]
	var t:float = e.age
	if t < .94 or t > 3.98: return
	# A fountain from the blowhole. Each droplet follows the same gravity
	# curve with small changes in speed, then scatters on the rising surface.
	var source:Vector2 = a.center + (s._art_size(a) * Vector2(.13 * e.dir, -.34)).rotated(a.lean)
	var target:Vector2 = b.center - Vector2(0., s._art_size(b).y * .47)
	var arc := minf(61., minf(source.y, target.y) - 6.)
	for i in 18:
		var age := fposmod(t - .94 - i * .036, .648)
		var born := t - age
		if born < .94 or born > 3.23: continue
		var u := minf(1., age / .445)
		var pt := source.lerp(target, u)
		pt.y -= arc * (3.74 + .23 * sin(i * 3.)) * u * (1. - u)
		pt.x += 7. * sin(i * 4.1) * u
		var r := 2.5 + .67 * sin(i * 2.1)
		if age > .445:
			var v := (age - .445) / .203
			pt += Vector2((14. + i) * v * (-1. if i % 2 else 1.), 44. * v * v - 35. * v)
			r *= 1. - v
		s.draw_circle(pt, r, Color(.25, .74, .99, .90), true, -1., true)
		s.draw_circle(pt - Vector2(.23, .34) * r, r * .47, Color(.86, 1., 1., .93), true, -1., true)

static func draw(s, e:Dictionary) -> void:
	if e.kind == "rain":
		_water(s, e)
	elif e.kind == "charge":
		var a = e.cast[0]
		var b = e.cast[1]
		var t:float = e.age
		var hand:Vector2 = a.center + (s._art_size(a) * Vector2(.42 * e.dir, -.04)).rotated(a.lean)
		var palm:Vector2 = b.center + (s._art_size(b) * Vector2(-.43 * e.dir, -.41)).rotated(b.lean)
		for i in 9:
			var u := (t - .72 - .305 * i) / .72
			if u <= 0. or u >= 1.: continue
			var pt := hand.lerp(palm, u)
			pt.y -= (11. + 6. * sin(i * 2.)) * sin(PI * u)
			var r := 6.7 * sin(PI * u)
			s._star(pt, r, Color("ffbb29"))
			s._star(pt, .62 * r, Color("fffada"))
		for i in 6:
			var angle := t * 1.17 + i * TAU / 6.
			var pos:Vector2 = b.center + Vector2(cos(angle), sin(angle)) * b.size * .56
			var radius := _charge(t) * (4.25 + 2.8 * sin(9. * t + i * 2.1))
			if radius > .2: s._star(pos, radius, Color("fff7b4"))
