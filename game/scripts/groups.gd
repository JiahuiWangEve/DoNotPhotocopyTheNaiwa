extends RefCounted
## Keep a local formation for each encounter. All live instances keep their
## own floor, velocity, sprite, hit mask, mood and collision response.
const Duets = preload("res://scripts/duets.gd")
const Meals = preload("res://scripts/meals.gd")
const Chase = preload("res://scripts/chase.gd")
const TAKEOFF := 3.28
const LAND := 4.69
const BITE := 5.39
const RELEASE := 6.34


static func _formation(s, e:Dictionary) -> void:
	var row:Array = e.cast.duplicate()
	var mid:=0.
	var lane:=0.
	var top:=0.
	for pet in row:
		mid += pet.x
		lane += s._floor_y(pet)
		top = maxf(top, s._top_edge(pet))
	mid /= row.size()
	lane /= row.size()
	var school:bool = e.kind == "nursery"
	if e.kind == "loaf":
		row.sort_custom(func(a,b): return a.x < b.x)
	elif school:
		# Put the future straggler and the jumper at the tail without
		# changing the cast order used by the album.
		e.jumper = null
		e.lag = null
		for pet in row:
			if pet.id == 16 and e.jumper == null: e.jumper = pet
			if pet.id == 6 and e.lag == null: e.lag = pet
		if e.jumper != null: row.erase(e.jumper)
		if e.lag == null: e.lag = row.back()
		row.erase(e.lag)
		row.append(e.lag)
		if e.jumper != null:
			row.append(e.jumper)
			s.social.front[e.jumper] = true
			top = maxf(top, row[0].size.y + e.jumper.size.y + 33.)
	e.row = row
	e.lane = minf(s._ground, maxf(lane, top))
	e.turn = {}
	var gaps:=[0.]
	var length:=0.
	for i in range(1,row.size()):
		length += (row[i-1].size.x + row[i].size.x) * .5 + (6. if school else 10.)
		gaps.append(length)
	# Leave a runway on the side towards which the group is already facing.
	var lead = row[0]
	var tail = row.back()
	var heading:=1 if lead.x > tail.x else -1
	if absf(lead.x - tail.x) < 10.: heading = 1 if mid < s._right * .5 else -1
	if e.kind == "loaf": heading = -1
	var reserve:float = (lead.size.x + tail.size.x) * .5 + 12.
	var free:=maxf(0., s._right - reserve)
	var extra:=0.
	if school and e.jumper != null: extra = (lead.size.x + tail.size.x) * .5 + 10.
	var max_run:=0. if e.kind == "loaf" else (168. if school else 288.)
	var run:=minf(max_run, maxf(free * .16, free - length - extra))
	var scale:=minf(1., maxf(.1, free - run) / maxf(1., length + extra))
	for i in gaps.size(): gaps[i] *= scale
	e.gaps = gaps
	e.heading = heading
	e.run = run
	e.ahead = extra * scale
	var left:float = gaps.back() + tail.size.x * .5 + 5.
	var right:float = s._right - lead.size.x * .5 - 5. - run - e.ahead
	var origin:float = mid if heading > 0 else s._right - mid
	var start:=clampf(origin + gaps.back() * .5, left, maxf(left, right))
	e.lead = start if heading > 0 else s._right - start
	if e.kind == "loaf":
		for i in range(1,row.size()-1,2): s.social.front[row[i]] = true


static func _move(s, e:Dictionary, i:int, advance:float, speed:float, dt:float) -> void:
	var pet = e.row[i]
	if pet.motion > 0.: return
	var prev:float = pet.x
	Duets._walk(s, pet, e.lead + e.heading * (advance - e.gaps[i]), e.lane, speed, dt)
	if pet.id in [2,6]:
		var roll:float = e.turn.get(pet,0.) + (pet.x - prev) / maxf(1., pet.size.y * .46)
		e.turn[pet] = wrapf(roll,-PI,PI)


static func _nursery(s, e:Dictionary, dt:float) -> void:
	var t:float = e.age
	var hen = e.row[0]
	var d:int = e.heading
	for i in e.row.size():
		var pet = e.row[i]
		var clock:float = t - .10 * i
		var travel:float = e.run * smoothstep(.83,4.58,clock)
		if pet == e.lag:
			# One child stops to look at the scenery and misses roll call.
			var delay:=.53 * smoothstep(2.05,3.87,clock) * (1. - smoothstep(5.95,7.17,t))
			travel -= e.run * delay
		elif pet == e.jumper and t >= TAKEOFF:
			var u:=clampf((t - TAKEOFF) / (LAND - TAKEOFF), 0., 1.)
			var launch:float = e.run * smoothstep(.83,4.58,TAKEOFF - .10 * i)
			travel = lerpf(launch, e.run + e.gaps[i] + e.ahead, u * (2. - u))
		_move(s,e,i,travel,760. if pet == e.jumper and t >= TAKEOFF else 229.,dt)
		pet.direction = d
		if pet == e.lag and 3.19 < t and t < 5.02: pet.direction = -d
		if pet == e.jumper and t > LAND + .16: pet.direction = -d
	if t > 4.70: hen.direction = -d
	if Duets._cue(e,"count",5.72):
		hen.mood.set_mode("angry",9.,false)
		hen.vy = 155.
		s._say(hen,"少了一只！","One missing!",1.25)
		e.lag.vy = 136.
	if t > 6.98 and e.jumper != null: hen.direction = d


static func _foodchain(s, e:Dictionary, dt:float) -> void:
	var t:float = e.age
	var d:int = e.heading
	var dog = e.row[3]
	var snack = e.row[4]
	for i in 4:
		var pet = e.row[i]
		var clock:float = t - i * .14
		if i == 3 and t >= 3.03: break
		_move(s,e,i,e.run * smoothstep(.63,4.21,clock),275.,dt)
		pet.direction = d if t < 4.59 + (2 - i) * .28 else -d
		if i < 3 and Duets._cue(e,"brake"+str(i),4.43 + (2 - i) * .28):
			pet.vy = 98. + i * 13.
	if t < 1.9: _move(s,e,4,0.,66.,dt)
	if t < 3.03: return
	if Duets._cue(e,"notice",3.03):
		dog.vy = 143.
		s.social.front[snack] = true
	dog.direction = -d
	if t >= 3.38 and t < BITE:
		var approach:float = (dog.size.x + snack.size.x) * .5
		# Keep the snack just outside the open jaws through the photo, then
		# take the bite in one short motion. The dog's mouth faces sideways.
		var gap:=lerpf(approach, dog.size.y * .44, smoothstep(5.05,BITE,t))
		Duets._walk(s, dog, snack.x + d * gap, s._floor_y(snack), 320., dt)
		if t >= 4.60 and s._gap(dog,snack) < approach + 9.: e.near = true
	if Duets._cue(e,"taste",BITE):
		e.ate = e.get("near",false) and s._gap(dog,snack) <= dog.size.y * .83 and snack.motion <= 0. and dog.motion <= 0.
		if e.ate: s.social.hidden[snack] = true
	if e.get("ate",false) and t < RELEASE:
		Duets._walk(s, snack, dog.x + d * dog.size.x * .43, s._floor_y(dog), 248., dt)
		if Duets._cue(e,"burp",5.75): s._say(dog,"嗝。","Burp.",.75)
	if e.get("ate",false) and Duets._cue(e,"pop",RELEASE):
		Meals._expel(s, {"cast":[dog,snack]}, d, 222., 188., 21.)
		dog.vy = 92.


static func _rest(t:float, i:int) -> float:
	var delay:=.14 * i
	return smoothstep(.90 + delay, 2.03 + delay,t) * (1. - smoothstep(4.13 + delay,5.06 + delay,t))


static func _loaf(s, e:Dictionary, dt:float) -> void:
	var n:int = e.row.size()
	var span:float = e.gaps.back()
	for i in n:
		var pet = e.row[i]
		if pet.mood.mode != "lazy" or pet.motion > 0.: continue
		var stack:=_rest(e.age, i)
		# Fold odd members up onto the shoulders of the two beside them.
		var mark:float = e.gaps[i]
		if i % 2 and i + 1 < n: mark = (e.gaps[i-1] + e.gaps[i+1]) * .5
		var compressed:=lerpf(mark, span * .5, .57)
		_move(s,e,i,(e.gaps[i] - compressed) * stack,135.,dt)
		pet.direction = 1 if i < (n - 1) * .5 else -1


static func tick(s, e:Dictionary, dt:float) -> void:
	if not e.has("row"): _formation(s,e)
	match e.kind:
		"nursery": _nursery(s,e,dt)
		"foodchain": _foodchain(s,e,dt)
		"loaf": _loaf(s,e,dt)


static func _nursery_pose(s, e:Dictionary, b, i:int) -> void:
	var t:float = e.age
	if i == 0:
		if 4.70 <= t and t < 5.72:
			b.lean += b.direction * .22 * absf(sin((t - 4.70) * PI * 3.))
			b.icon = "?"
		return
	if b == e.jumper and t >= TAKEOFF:
		var u:=clampf((t - TAKEOFF) / (LAND - TAKEOFF),0.,1.)
		var arc:float = minf(s._floor_y(b) - b.size.y - 5., e.row[0].size.y + 24.)
		b.above = arc * 4. * u * (1. - u)
		b.lean += e.heading * .51 * sin(TAU * u)
		var land:=smoothstep(LAND - .05,LAND,t) * (1. - smoothstep(LAND,LAND + .16,t))
		b.squish = Vector2(1. + .24 * land,1. - .24 * land)
	elif b.id == 16:
		b.above += 9. * absf(sin(8. * t)) * smoothstep(0.,.8,t) * (1. - smoothstep(2.8,TAKEOFF,t))
	if b == e.lag and 5.6 < t and t < 6.6: b.icon = "!"


static func _meal_pose(s, e:Dictionary, b, i:int) -> void:
	var t:float = e.age
	if i < 3:
		if i == 2: Chase._spin(s,b,t - 1.31)
		var look:float = 4.59 + (2 - i) * .28
		if look < t and t < look + 1.17: b.icon = "?"
		return
	if i == 3:
		if 3.03 <= t and t < 3.67: b.icon = "!"
		if 4.07 <= t and t < 4.70: b.frame = s._poses.sniff
		if 4.70 <= t and t < BITE: b.frame = s._poses.chomp
		if e.get("ate",false) and BITE <= t and t < RELEASE + .16:
			b.frame = s._poses.full
			b.zoom = 1. + .08 * sin(PI * clampf((t - BITE) / (RELEASE - BITE),0.,1.))
		return
	if e.get("near",false) and t < BITE:
		var u:=smoothstep(4.98,BITE,t)
		b.zoom = 1. - .93 * u
		b.above = 21. * u
	elif e.get("ate",false) and RELEASE <= t and t < RELEASE + .29:
		b.zoom = .10 + .90 * smoothstep(RELEASE,RELEASE + .29,t)


static func _loaf_pose(s, e:Dictionary, b, i:int) -> void:
	if b.mood.mode != "lazy": return
	var settle:=_rest(e.age, i)
	b.sleep = true
	b.lean = b.direction * (.14 + settle * (.88 + .05 * sin(e.age * 3. + i)))
	b.squish.y -= .12 * settle
	if i % 2 and i + 1 < e.row.size():
		var h:float = (e.row[i-1].size.y + e.row[i+1].size.y) * .32
		var room:=maxf(0., s._floor_y(b) - maxf(b.size.x,b.size.y) - 5.)
		b.above = minf(room, settle * h + 10. * sin(PI * settle))


static func pose(s, e:Dictionary, b) -> void:
	if not e.has("row"): return
	if b.motion > 0. and not (e.kind == "foodchain" and b.id == 7 and e.has("pop")): return
	var i:int = e.row.find(b)
	if b.id in [2,6]:
		b.lean += e.turn.get(b,0.) * smoothstep(0.,.62,e.duration - e.age)
	match e.kind:
		"nursery": _nursery_pose(s,e,b,i)
		"foodchain": _meal_pose(s,e,b,i)
		"loaf": _loaf_pose(s,e,b,i)


static func draw(_s, _e:Dictionary) -> void:
	pass
