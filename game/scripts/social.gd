extends RefCounted
## Temporary choreography belongs to live instances, never to species or the save.
const Catalog=preload("res://scripts/encounter_catalog.gd")
const Duets=Catalog.Duets
const Chase=Catalog.Chase
const Meals=Catalog.Meals
const Heaven=Catalog.Heaven
const Whale=Catalog.Whale
const CatPlay=Catalog.CatPlay
const OddPairs=Catalog.OddPairs
const Pile=Catalog.Pile
const Groups=Catalog.Groups
const Reactions=Catalog.Reactions
const Rules = preload("res://scripts/encounter_rules.gd")
const Comedy=Catalog.Comedy
const Sequels=Catalog.Sequels
const Spectacle=Catalog.Spectacle
const Gestures=Catalog.Gestures
const Snail=Catalog.Snail
static var TITLES:=Catalog.titles
static var ACTS:=Catalog.performers
static var PAIRS:=Catalog.pairs
static var TIMING:=Catalog.timings

var enabled := false
var events:Array[Dictionary] = []
var active := {}
var front := {}
var hidden := {}
var _until := {}
var _scan := 6.
var _pairs := {}
var rules:=Rules.new()
var hand:=Gestures.new()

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
	var other=s._actor_at(pos,b)
	return other!=null and start(s,b,other,true)

func start(s,a,b,manual:=true) -> bool:
	if not enabled or s._quiet or s._scene>=0 or a==b:return false
	if manual and a.id==11 and b.id==18 and active.has(b) and active[b].kind=="think" and _eligible(s,a,true):
		# Drop the thought bubbles from their current height. Leaving them
		# on the whale's floor would immediately wake it at the tap.
		var beans:Array=active[b].cast.slice(1)
		for bean in beans:bean.y=bean.above
		cancel(s,b)
		for i in beans.size():
			var bean=beans[i]
			var side:=1 if bean.x>b.x else -1
			launch(s,bean,side*(208.+i*49.),118.)
			bean.spin=side*7.
		return begin(s,"stop",[b,a],true)
	if manual and a.id in [7,17] and active.has(b) and active[b].kind=="stack":
		var stack:Dictionary=active[b]
		if stack.cast.size()>=5 or stack.get("crashed",false) or not _eligible(s,a,true):return false
		stack.cast.append(a)
		_attach(s,a,stack)
		Pile.added(s,stack)
		return true
	if events.size()>=(3 if s._roam else 1):return false
	var idea:=rules.choose(s,a,b,manual)
	if not idea.is_empty():
		return begin(s,idea[0],idea[1],manual,idea[2] if idea.size()>2 else -1)
	if a not in s._buddies or b not in s._buddies or not _eligible(s,a,manual) or not _eligible(s,b,manual):return false
	var kind:String=_pairs.get(a.id*100+b.id,"")
	if kind.is_empty():return false
	var cast: Array=[a,b] if PAIRS[kind][0]==a.id else [b,a]
	var base:=kind
	match kind:
		"castle":
			rules._friends(s,cast[0],cast,[1,6,16,3,2],330.,4)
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
	var started:=begin(s,kind,cast,manual)
	if started:_until[base]=_until[kind]
	return started

func begin(s,kind:String,cast:Array,manual:bool,prop_index:=-1) -> bool:
	if not enabled or s._quiet or s._scene>=0 or cast.is_empty() or not TIMING.has(kind):return false
	if kind=="belt" and (prop_index<0 or prop_index>=s._furniture.size() or s._furniture[prop_index]!=2):return false
	if kind in ["liquid","coffee"] and (prop_index<0 or prop_index>=s._prop_boxes.size() or s._furniture[prop_index]!=(6 if kind=="liquid" else 11)):return false
	if events.size()>=(3 if s._roam else 1) or (not manual and _until.get(kind,0.)>s._clock):return false
	for b in cast:
		if b not in s._buddies or b==s._held or active.has(b) or b.prop>=0 or b.use_time>0.:return false
		if b.laugh_time>=0. and kind not in ["crack","belly"] and not (kind=="fetch" and b==cast[1]):return false
	var side:int=cast[0].direction
	if cast.size()>1:
		side=1 if cast[1].x>=cast[0].x else -1
		if absf(cast[1].x-cast[0].x)<6.:side=1 if cast[0].x<s._right*.5 else -1
	var e:={"kind":kind,"cast":cast,"age":0.,"dir":side,"duration":TIMING[kind][0],
		"shot":TIMING[kind][1],"snapped":false,"watched":false,"prop_index":prop_index}
	events.append(e)
	if ACTS.get(kind)==Snail:Snail.setup(s,e)
	if kind=="fetch" and cast[1].laugh_time>=0.:s._end_laugh(cast[1])
	for pet in cast:_attach(s,pet,e)
	if kind in ["snack","gold","gulp","buffet","carry","chain"]:front[cast[1]]=true
	if kind=="nest":front[cast[0]]=true
	_until[kind]=s._clock+s._rng.randf_range(45.,90.)
	if kind in ["charge","parade"]:
		rules.charge_next=kind=="parade"
		_until["parade"]=_until[kind]
		_until["charge"]=_until[kind]
	if kind=="purify":_until[kind]=s._clock+13.
	if kind in ["distill","loading"]:rules.distill_next=kind=="loading"
	if kind in ["cursor","flop"]:_until[kind]=s._clock+15.
	if kind=="online":_until[kind]=s._clock+s._rng.randf_range(40.,76.)
	return true

func _attach(s,pet,e:Dictionary) -> void:
	active[pet]=e
	s._reset_pose(pet)
	if pet.mood.mode=="lazy" and e.kind not in ["loaf","sofa","blackout"]:s._wake(pet)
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

func _nearby(s) -> void:
	# One roll on approach, not one per simulation step. Cooldowns use only
	# numbers, so retired buddies aren't kept alive in a long desktop session.
	for key in _until.keys():
		if _until[key]<=s._clock:_until.erase(key)
	if rules.special(s):return
	var pool: Array=[]
	for b in s._buddies:
		if _eligible(s,b,false):pool.append(b)
	for i in pool.size():
		var a=pool[i]
		for j in range(i+1,pool.size()):
			var b=pool[j]
			var kind:String=_pairs.get(a.id*100+b.id,"")
			if kind.is_empty() and not rules.potential(s,a,b):continue
			if _until.has(kind):continue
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
		if e.kind=="purify" and e.has("reverse_due") and e.age>=e.reverse_due:
			e.kind="reverse"
			e.age=0.
			e.duration=TIMING.reverse[0]
			e.shot=TIMING.reverse[1]
			e.snapped=false
			_until.reverse=s._clock+35.
		if e.prop_index>=0 and (e.prop_index>=s._prop_boxes.size() or e.prop_index==s.drag_prop_index):
			_finish(s,e,false)
			continue
		if e.age>=e.duration:
			_finish(s,e,true)
			continue
		for b in e.cast:
			b.previous_x=b.x
			if b.motion<=0.:
				b.vx=0.
				b.pace_y=0.
		ACTS[e.kind].tick(s,e,dt)
		if not e.watched and e.age>=e.shot-.32:
			e.watched=true
			_watch(s,e)
		if not e.snapped and e.age>=e.shot:
			e.snapped=true
			if e.kind=="flop" and e.get("driver") in s._buddies and s._gap(e.driver,e.cast[0])<235.:
				s.report_encounter(e.kind,[e.cast[0],e.driver])
			else:s.report_encounter(e.kind,e.cast)

func pose(s,b) -> void:
	var e:Dictionary=active[b]
	# A player can release a sprite between physics steps, before its
	# choreography has had a chance to measure the stage and the cast.
	if e.age<=0.:return
	ACTS[e.kind].pose(s,e,b)

func backdrop(s) -> void:
	for e in events:
		if e.age>0. and e.kind=="charge":Heaven.backdrop(s,e)

func draw(s) -> void:
	for e in events:
		if e.age>0. and ACTS[e.kind] not in [Meals,Chase,Duets]:ACTS[e.kind].draw(s,e)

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
		if completed and e.kind in ["snack","nest","gulp","carry","chain","buffet"] and b==e.cast[1] and b.mood.mode=="calm":
			match b.trait_id:
				s.Temper.Trait.CHEERFUL:b.mood.set_mode("happy",16.,false)
				s.Temper.Trait.HOTHEADED:b.mood.set_mode("angry",9.,false)
				s.Temper.Trait.SLEEPY:b.mood.set_mode("lazy",19.,false)
		if b.laugh_time>=0.:s._laugh_pose(b)
		else:s._pose(b)

func cancel(s,b) -> void:
	if active.has(b):_finish(s,active[b],false)

func cancel_prop(s,index:int=-1) -> void:
	for event in events.duplicate():
		if event.prop_index>=0 and (index<0 or index==event.prop_index):_finish(s,event,false)

func cancel_all(s) -> void:
	while not events.is_empty():_finish(s,events.back(),false)
	hand=Gestures.new()

func reset(s) -> void:
	cancel_all(s)
	rules=Rules.new()
	_scan=6.
	_until.clear()
