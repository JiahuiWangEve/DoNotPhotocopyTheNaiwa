extends RefCounted
## Temporary choreography belongs to live instances, never to species or the save.
const Duets = preload("res://scripts/duets.gd")
const Chase = preload("res://scripts/chase.gd")
const Meals = preload("res://scripts/meals.gd")
const TITLES := {
	"snack":["很稳定，能吃","Stable diet"], "gold":["这口太硬了","Solid gold"],
	"gulp":["生吞奶蛋","Egg gulp"], "nest":["孵了个寂寞","Empty nest"],
	"hunt":["鼠呢？","Where'd it go?"], "carry":["搬豆回家","Bean delivery"],
	"copy":["有样学样","Copycat"], "twins":["双双碰瓷","Double flop"],
	"bowling":["奶豆保龄球","Bean bowling"], "spring":["很稳定的弹簧","Spring loaded"],
	"gild":["点屎成金","Midas touch"], "oracle":["信号不太好","Poor reception"],
	"crow":["贴耳叫早","Wake-up call"], "parade":["奶神出巡","Divine parade"],
	"buffet":["两狗一屎","Table for two"], "chain":["都在追谁？","Hot pursuit"]
}
# First two IDs define the order of the actors independent of drag direction.
const PAIRS := {
	"snack":[5,7], "gold":[5,17], "gulp":[0,2], "nest":[9,2],
	"hunt":[11,3], "carry":[3,6], "copy":[0,1], "twins":[1,1],
	"bowling":[2,6], "spring":[16,7], "gild":[15,7], "oracle":[14,0],
	"crow":[9,13], "parade":[14,15]
}
# Total seconds and the photo / first discovery cue.
const TIMING := {
	"snack":[5.35,1.87], "gold":[3.85,1.89], "gulp":[4.95,1.83], "nest":[4.9,2.70],
	"hunt":[5.2,2.33], "carry":[5.1,2.75], "chain":[6.4,3.40], "buffet":[4.,1.68],
	"copy":[5.6,3.55], "twins":[3.5,1.72], "bowling":[3.,1.04], "spring":[3.2,1.34],
	"gild":[4.8,2.36], "oracle":[5.2,3.6], "crow":[3.8,1.51], "parade":[6.,3.45]
}
var enabled := false
var events:Array[Dictionary] = []
var active := {}
var front := {}
var hidden := {}
var _until := {}
var _scan := 6.
var _pairs := {}

func _init() -> void:
	for name in PAIRS:
		var ids:Array=PAIRS[name]
		_pairs[ids[0]*100+ids[1]]=name
		_pairs[ids[1]*100+ids[0]]=name
	# The hen also mistakes a bean or a tiny jumper for her egg. All
	# three endings share the nest's discovery, photo and cooldown.
	for round_pet in [6,16]:
		_pairs[900+round_pet]="nest"
		_pairs[round_pet*100+9]="nest"

func _eligible(s,b,manual:bool) -> bool:
	if b==s._held or active.has(b) or b.prop>=0 or b.use_time>0. or b.laugh_time>=0. or b.celebrating>0.:return false
	if manual:return true
	return b.motion<=0. and b.mood.mode=="calm" and b.reaction<=0. and b.fallen<=0. and b.idle_age<0. and b.y<2.

func _extra(s, actors:Array, id:int, near, radius:float) -> void:
	var best=null
	for b in s._buddies:
		if b in actors or (b.id!=id if id>=0 else b.id in [7,14,15,17]):continue
		if not _eligible(s,b,false):continue
		var gap:float=s._gap(near,b)
		if gap<=radius:
			best=b
			radius=gap
	if best!=null:actors.append(best)

func drop(s, b, pos:Vector2) -> bool:
	if not enabled:return false
	for i in range(s._buddies.size()-1,-1,-1):
		var other=s._buddies[i]
		if other!=b and other.collider.has_point(pos) and s._solid(other,other.to_pixel*pos):
			return start(s,b,other,true)
	return false

func start(s,a,b,manual:=true) -> bool:
	if not enabled or s._quiet or s._scene>=0 or a==b or events.size()>=(3 if s._roam else 1):return false
	if a not in s._buddies or b not in s._buddies or not _eligible(s,a,manual) or not _eligible(s,b,manual):return false
	var kind:String=_pairs.get(a.id*100+b.id,"")
	if kind.is_empty():return false
	var cast: Array=[a,b] if PAIRS[kind][0]==a.id else [b,a]
	var base:=kind
	match kind:
		"snack":
			_extra(s,cast,5,cast[1],210.)
			if cast.size()==3:kind="buffet"
		"hunt","carry":
			if kind=="hunt":
				_extra(s,cast,6,cast[1],212.)
				if cast.size()==3:cast=[cast[1],cast[2],cast[0]]
			else:_extra(s,cast,11,cast[0],212.)
			if cast.size()==3:
				kind="chain"
				_extra(s,cast,5,cast[2],204.)
		"parade":
			_extra(s,cast,15,cast[1],188.)
			_extra(s,cast,-1,cast.back(),157.)
			_extra(s,cast,7,cast.back(),154.)
	if not manual and _until.get(kind,0.)>s._clock:return false
	var side:=1 if cast[1].x>=cast[0].x else -1
	if absf(cast[1].x-cast[0].x)<6.:side=1 if cast[0].x<s._right*.5 else -1
	var e:={"kind":kind,"cast":cast,"age":0.,"dir":side,"duration":TIMING[kind][0],
		"shot":TIMING[kind][1],"snapped":false,"watched":false}
	events.append(e)
	for pet in cast:
		active[pet]=e
		s._reset_pose(pet)
		if pet.mood.mode=="lazy":s._wake(pet)
		pet.previous_x=pet.x
		pet.motion=0.
		pet.vx=0.
		pet.pace_y=0.
		pet.drift_y=0.
		pet.target=pet.x
		pet.goal_y=pet.floor_y
		pet.roll=0.
		pet.angle=0.
		pet.spin=0.
		pet.reaction=0.
		pet.activity=0
		pet.message_time=0.
	if kind in ["snack","gold","gulp","buffet","carry","chain"]:front[cast[1]]=true
	if kind=="nest":front[cast[0]]=true
	_until[kind]=s._clock+s._rng.randf_range(45.,90.)
	_until[base]=_until[kind]
	return true

func _nearby(s) -> void:
	# One roll on approach, not one per simulation step. Cooldowns use only
	# numbers, so retired buddies aren't kept alive in a long desktop session.
	for key in _until.keys():
		if _until[key]<=s._clock:_until.erase(key)
	var pool: Array=[]
	for b in s._buddies:
		if _eligible(s,b,false):pool.append(b)
	for i in pool.size():
		var a=pool[i]
		for j in range(i+1,pool.size()):
			var b=pool[j]
			var kind:String=_pairs.get(a.id*100+b.id,"")
			if kind.is_empty() or _until.has(kind):continue
			if s._gap(a,b)>(a.size.x+b.size.x)*.5+58.:continue
			var pair:=Vector2i(mini(a.get_instance_id(),b.get_instance_id()) & 0x7fffffff,maxi(a.get_instance_id(),b.get_instance_id()) & 0x7fffffff)
			if _until.has(pair):continue
			_until[pair]=s._clock+10.
			if s._rng.randf()<.15 and start(s,a,b,false):return

func _watch(s,e:Dictionary) -> void:
	if e.kind not in ["snack","gold","gulp","buffet","spring","twins"]:return
	var count:=0
	for pet in s._buddies:
		if not _eligible(s,pet,false) or s._gap(pet,e.cast[0])>202.:continue
		pet.direction=1 if pet.x<e.cast[0].x else -1
		pet.target=pet.x
		pet.goal_y=pet.floor_y
		pet.wait=1.7
		if pet.trait_id==s.Temper.Trait.CHEERFUL:
			pet.mood.set_mode("happy",12.,false)
		elif count==0:s._say(pet,"……","...",1.25)
		count+=1
		if count>=2:return

func tick(s,dt:float) -> void:
	if not enabled or s._quiet or s._scene>=0:return
	_scan-=dt
	if _scan<=0.:
		_scan=.85
		if s._held==null and events.size()<(3 if s._roam else 1):_nearby(s)
	for i in range(events.size()-1,-1,-1):
		var e:=events[i]
		e.age+=dt
		if e.age>=e.duration:
			_finish(s,e,true)
			continue
		for b in e.cast:
			b.previous_x=b.x
			if b.motion<=0.:
				b.vx=0.
				b.pace_y=0.
		match e.kind:
			"snack","gold","gulp","buffet","nest":Meals.tick(s,e,dt)
			"hunt","carry","chain":Chase.tick(s,e,dt)
			_:Duets.tick(s,e,dt)
		if not e.watched and e.age>=e.shot-.32:
			e.watched=true
			_watch(s,e)
		if not e.snapped and e.age>=e.shot:
			e.snapped=true
			var ids: Array=[]
			for pet in e.cast:ids.append(pet.id)
			s.encounter.emit(e.kind,ids)

func pose(s,b) -> void:
	var e:Dictionary=active[b]
	match e.kind:
		"snack","gold","gulp","buffet","nest":Meals.pose(s,e,b)
		"hunt","carry","chain":Chase.pose(s,e,b)
		_:Duets.pose(s,e,b)

func move(s,b,x:float,floor_y:float,speed:float,dt:float) -> void:
	if b.motion>0. or dt<=0.:return
	var from:=Vector2(b.x,s._floor_y(b))
	var to:=Vector2(s._fit_x(b,x),clampf(floor_y,s._top_edge(b),s._ground) if s._roam else s._ground)
	var change:=from.move_toward(to,speed*dt)-from
	b.x+=change.x
	b.target=b.x
	if s._roam:
		b.floor_y+=change.y
		b.goal_y=b.floor_y
	b.vx=change.x/dt
	b.pace_y=change.y/dt
	if absf(b.vx)>.8:b.direction=1 if b.vx>0. else -1
	b.step+=change.length()*.12

func launch(_s,b,vx:float,vy:float,drift_y:=0.) -> void:
	b.motion=.68
	b.vx=vx
	b.vy=vy
	b.drift_y=drift_y
	b.target=b.x
	b.goal_y=b.floor_y

func _finish(s,e:Dictionary,completed:bool) -> void:
	events.erase(e)
	for b in e.cast:
		active.erase(b)
		front.erase(b)
		hidden.erase(b)
		b.zoom=1.
		b.above=b.y
		b.target=b.x
		b.goal_y=b.floor_y
		b.next_idle=s._clock+4.
		b.wait=1.25
		if not completed:b.message_time=0.
		if b.motion<=0.:
			b.vx=0.
			b.pace_y=0.
		if completed and b==e.cast[1] and e.kind in ["snack","nest","gulp","carry","chain","buffet"] and b.mood.mode=="calm":
			match b.trait_id:
				s.Temper.Trait.CHEERFUL:b.mood.set_mode("happy",16.,false)
				s.Temper.Trait.HOTHEADED:b.mood.set_mode("angry",9.,false)
				s.Temper.Trait.SLEEPY:b.mood.set_mode("lazy",19.,false)
		s._pose(b)

func cancel(s,b) -> void:
	if active.has(b):_finish(s,active[b],false)

func cancel_all(s) -> void:
	while not events.is_empty():_finish(s,events.back(),false)

func reset(s) -> void:
	cancel_all(s)
	_scan=6.
	_until.clear()
