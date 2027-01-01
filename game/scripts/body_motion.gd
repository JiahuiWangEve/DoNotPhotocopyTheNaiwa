extends RefCounted
## Contact responses and ballistic integration operate on one body.
## The stage owns the floor, neighbouring actors and visual effects.
const Buddy=preload("res://scripts/buddy.gd")
const FALL_SPEED := [1.0, 0.81, 1.06, 0.92, 0.82, 1.0, 0.85, 1.24, 1.05, 0.90, 1.34, 0.96, 0.59, 0.89, 0.36, 0.40, 0.89, 1.50, 0.66, 1.14]

static func respond(_roam:bool,_rng:RandomNumberGenerator,b: Buddy, velocity: float, outward: int, speed: float, lively: bool) -> void:
	if _roam:
		b.goal_y=b.floor_y
		b.drift_y=0.
		b.pace_y=0.
	if b.inverse_mass <= 0.0:
		return
	b.nap_after_crawl=false
	if lively:b.fallen=0.
	if b.prop>=0 and b.use_time<=0: b.prop=-1
	b.target = b.x
	b.activity = 0
	b.vx = clampf(velocity, -345.0, 345.0)
	if not lively:
		b.motion = 0.16 if absf(b.vx) > 4.0 else 0.0
		b.wait = maxf(b.wait, 0.8)
		return
	# A little active kick is mixed into low-speed elastic impacts. A heavy
	# pet barely hops while a thrown egg makes a much bigger arc.
	var kick := (16.0 + minf(speed, 300.0) * 0.08) * clampf(b.inverse_mass, 0.72, 1.33)
	if b.vx * outward < kick:
		b.vx = kick * outward
	var spring := (105.0 + minf(speed, 500.0) * 0.20) * sqrt(float(FALL_SPEED[b.id]))
	if b.id in [7,17]:
		b.squeeze_speed=maxf(b.squeeze_speed,1.65+minf(speed*.008,1.45))
		spring*=.40
		b.vx*=.62
	if b.id==1 and speed>32.:
		b.topple=true
	b.vy = maxf(b.vy, spring * clampf(b.inverse_mass, 0.78, 1.25))
	b.spin = outward * (3.4 if b.id in [2, 6, 16] else (1.65 if b.topple else 0.68))
	b.motion = 0.34 + minf(speed * 0.0007, 0.23)
	b.wait = _rng.randf_range(1.3, 3.1)
	b.impact_cooldown = 0.60
	b.impact_count += 1

static func angry_hit(target:Buddy, outward:int, speed:float) -> void:
	if target.inverse_mass<=0.: return
	var strength:=clampf(target.inverse_mass,.76,1.24)
	target.vx=outward*minf(440.,absf(target.vx)*1.35+56.*strength)
	target.vy=maxf(target.vy, minf(295.,176.+speed*.32)*sqrt(float(FALL_SPEED[target.id]))*strength)
	target.spin*=1.55
	target.motion=maxf(.54,target.motion)
	target.hard_landing=true

static func jump(b:Buddy,dt:float,ai:int,ceiling:float,held:bool,_quiet:bool)->bool:
	var dust:=false
	if b.vy != 0.0 or b.y > 0.0:
		b.vy -= 810.0 * dt * FALL_SPEED[b.id]
		b.y += b.vy * dt
		if b.y > ceiling:
			b.y = ceiling
			b.vy = -absf(b.vy) * 0.42
		if b.y <= 0:
			b.y = 0
			b.landing = clampf(absf(b.vy) / 410.0, 0, 1)
			if b.hard_landing:
				b.hard_landing=false
				if not _quiet:
					b.landing=1.
					dust=true
			var bounce := 0.50 if b.id in [2, 6, 16] else 0.24
			if b.id==16 and b.next_hop>0. and b.motion<=0. and b.reaction<=0.: bounce=0.
			if b.id in [7,17] and not _quiet and b.vy< -85.:
				b.squeeze_speed=maxf(b.squeeze_speed,minf(2.85,-.011*b.vy))
				bounce=.08
			if b.id==1 and (b.topple or (b.motion>0. and absf(b.angle)>.45)) and not _quiet and ai<0 and b.prop<0:
				if not b.topple:
					b.direction=1 if b.angle>0. else -1
				b.topple=false
				b.fallen=1.42
				b.wait=.68
				b.vx=0.
				b.angle=0.
				b.spin=0.
				b.motion=0.
				b.reaction=0.
				b.target=b.x
				bounce=0.
			b.vy = -b.vy * bounce if b.vy < -127 else 0.0
			b.spin *= 0.48
	if absf(b.spin) > 0.04 and (b.y > 0 or b.motion > 0):
		b.angle = wrapf(b.angle + b.spin * dt, -PI, PI)
	else:
		b.spin = 0.0
		b.angle = move_toward(b.angle, 0.0, dt * 6.3)
	return dust
