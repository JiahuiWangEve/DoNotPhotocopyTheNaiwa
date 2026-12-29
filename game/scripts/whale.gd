extends RefCounted
## deepmilk keeps its normal hit mask even during the spinning wait.
const Duets = preload("res://scripts/duets.gd")
const RELEASE := 2.86

static func tick(s, e:Dictionary, dt:float) -> void:
	var t:float = e.age
	var a = e.cast[0]
	match e.kind:
		"fountain":
			var rider = e.cast[1]
			if not e.has("lane"):
				# Leave horizontal room to dismount, whichever direction the
				# rider was dragged from. Approach gradually even near a wall.
				e.side = Duets._open_side(s, a, e.dir, 160.)
				e.lane = maxf(s._floor_y(a), minf(s._ground, rider.size.y + 151.))
				e.home = a.x
				e.seat = s._fit_x(rider, a.x + e.side * a.size.x * .13)
				s.social.front[rider] = true
			if t < RELEASE:
				a.direction = e.side
				rider.direction = e.side
				s.social.move(s, a, e.home, e.lane, 163., dt)
				var arc:float = e.side * (7. * sin((t - 1.18) * 4.) + 12.) * smoothstep(.92, 1.86, t)
				s.social.move(s, rider, e.seat + arc, e.lane, 268., dt)
			elif Duets._cue(e, "dismount", RELEASE) and rider.motion <= 0.:
				# The last jet lends a gentle horizontal push. Preserve the
				# actual height so gravity and collisions take over continuously.
				rider.y = maxf(0., rider.above)
				var spare := maxf(0., s._floor_y(rider) - rider.size.y - rider.y - 6.)
				var up := minf(105., sqrt(1380. * spare * s.FALL_SPEED[rider.id]))
				s.social.launch(s, rider, e.side * 206., up)
				if rider.id in [2, 6]: rider.spin = e.side * 8.5
		"loading":
			var whale = e.cast[1]
			if not e.has("home"):
				e.home = (a.x + whale.x) * .5
				e.lane = maxf(maxf(s._top_edge(a), s._top_edge(whale)), (s._floor_y(a) + s._floor_y(whale)) * .5)
			if t < .8: Duets._pair(s, e, (a.size.x + whale.size.x) * .5 + 38., 195., dt)
			a.direction = e.dir
			whale.direction = -e.dir
			if Duets._cue(e, "busy", 2.98):
				s._say(whale, "服务器繁忙", "Server busy", 1.98)
			if Duets._cue(e, "timeout", 3.2):
				a.mood.set_mode("angry", 11., false)
				a.vy = 181.
		"online":
			if Duets._cue(e, "offline", .08):
				for whale in e.cast: s._say(whale, "服务器繁忙", "Server busy", 1.21)
			if Duets._cue(e, "restart", 3.80):
				for whale in e.cast:
					whale.mood.set_mode("happy", 18., false)
					s._say(whale, "服务器恢复正常", "Back online", 1.88)
					whale.vy = 159.

static func _turn(t:float, online:bool) -> float:
	return smoothstep(1.26, 3.63, t) if online else smoothstep(.97, 2.97, t)

static func pose(s, e:Dictionary, b) -> void:
	if b.motion > 0.: return
	var t:float = e.age
	if e.kind == "fountain":
		if not e.has("side"): return
		var pressure := smoothstep(.54, 1.27, t) * (1. - smoothstep(RELEASE - .08, RELEASE + .45, t))
		if b == e.cast[0]:
			var inhale := smoothstep(.16, .53, t) * (1. - smoothstep(.53, .81, t))
			var press := .15 * inhale + pressure * (.16 + .022 * sin(t * 12.))
			b.squish = Vector2(1. + press * .34, 1. - press)
			b.above = lerpf(b.above, 2., pressure)
			b.lean *= 1. - pressure
			b.icon = ""
		elif t < RELEASE:
			var board := smoothstep(.0, .45, t)
			var roof := maxf(0., s._floor_y(b) - b.size.y - 9.)
			var seat := 67. - 10. * smoothstep(.27, .56, t)
			var peak := minf(roof, 144.) - 4.
			var jet := lerpf(seat, peak + 4. * sin(8. * t), pressure)
			b.above = lerpf(b.above, clampf(jet, 0., roof), board)
			b.lean = e.side * pressure * (.15 * sin(t * 4.4) - .12)
			if b.id == 1 and t > .27: b.frame = s._poses.mini_air
			if t > 1.05 and t < 1.78 and roof - b.above > 15.: b.icon = "!"
		return
	if e.kind == "loading" and b == e.cast[0]:
		# A long scroll, one sideways glance and a hurried pocketing.
		Duets._phone(s, b, (t - .51) * .87)
		return
	var u := _turn(t, e.kind == "online")
	if u <= 0. or u >= 1.: return
	var weight := smoothstep(0., .10, u) * (1. - smoothstep(.90, 1., u))
	var angle := TAU * 2. * u
	b.icon = ""
	b.lean = b.lean * (1. - weight) + angle
	# Counter the automatic foot pivot. The whale spins around its middle.
	var size:Vector2 = s._art_size(b)
	var half := Vector2(size.x * sin(b.lean), size.y * cos(b.lean)).length() * .5
	var orbit := minf(s._floor_y(b) - half - 4., size.length() * .5 + 9.)
	b.above = lerpf(b.above, maxf(0., orbit - half), weight)

static func _jet(s, e:Dictionary) -> void:
	var t:float = e.age
	if t < .55 or t > RELEASE + .47 or not e.has("side"): return
	var a = e.cast[0]
	var b = e.cast[1]
	var from:Vector2 = a.center + (s._art_size(a) * Vector2(.13 * e.side, -.34)).rotated(a.lean)
	var top:Vector2 = b.center + Vector2(0., s._art_size(b).y * .48)
	var fade := 1. - smoothstep(RELEASE, RELEASE + .42, t)
	var tip := from.lerp(top, fade)
	var strength := smoothstep(.55, .91, t) * fade
	if tip.y >= from.y or strength < .01: return
	var points := PackedVector2Array()
	for i in 11:
		var u := .1 * i
		var pos := from.lerp(tip, u)
		pos.x += sin(u * PI) * (sin(u * 7. - t * 11.) * 2. - e.side * 4.)
		points.append(pos)
	s.draw_polyline(points, Color(.26, .73, 1., .77 * strength), 9. * strength, true)
	s.draw_polyline(points, Color(.78, .99, 1., .94 * strength), 3.5 * strength, true)
	for i in 15:
		var u := fposmod(t * 1.78 + i * .183, 1.)
		var side := -1. if i % 2 else 1.
		var pos := tip + Vector2(side * u * (19. + 1.53 * i), u * (52. * u - 18.))
		var r := (1. - u) * strength * (2.7 + .75 * sin(i * 7.))
		s.draw_circle(pos, r, Color(.36, .82, 1., .87), true, -1., true)
		s.draw_circle(pos - Vector2(.22, .25) * r, .48 * r, Color(.89, 1., 1., .96), true, -1., true)

static func draw(s, e:Dictionary) -> void:
	if e.kind == "fountain":
		_jet(s, e)
		return
	var u := _turn(e.age, e.kind == "online")
	if u <= .005 or u >= .995: return
	var weight := smoothstep(0., .12, u) * (1. - smoothstep(.88, 1., u))
	for whale in e.cast:
		if whale.id != 18 or whale.motion > 0.: continue
		for i in 8:
			var angle := (u * 3. - i * .041) * TAU
			var pos:Vector2 = whale.center + Vector2.from_angle(angle) * whale.size.length() * .46
			var radius := (3.8 - i * .36) * weight
			s.draw_circle(pos, radius, Color(.21, .65, .98, .87 - .070 * i), true, -1., true)
			s.draw_circle(pos, radius * .52, Color(.86, .96, 1., .90), true, -1., true)
