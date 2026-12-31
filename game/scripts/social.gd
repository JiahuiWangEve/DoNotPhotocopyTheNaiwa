extends RefCounted
## Temporary choreography belongs to live instances, never to species or the save.
const Duets = preload("res://scripts/duets.gd")
const Chase = preload("res://scripts/chase.gd")
const Meals = preload("res://scripts/meals.gd")
const Heaven = preload("res://scripts/heaven.gd")
const Whale = preload("res://scripts/whale.gd")
const CatPlay = preload("res://scripts/catplay.gd")
const OddPairs = preload("res://scripts/oddpairs.gd")
const Pile = preload("res://scripts/pile.gd")
const Groups = preload("res://scripts/groups.gd")
const Reactions = preload("res://scripts/reactions.gd")
const Rules = preload("res://scripts/encounter_rules.gd")
const Comedy = preload("res://scripts/comedy.gd")
const Sequels = preload("res://scripts/sequels.gd")
const Spectacle = preload("res://scripts/spectacle.gd")
const Gestures = preload("res://scripts/gestures.gd")
const Snail = preload("res://scripts/snail.gd")
const ACTS := {
	"race":Snail,
	"waitup":Snail,
	"belt":Snail,
	"tenant":Snail,
	"knock":Snail,
	"stolen":Snail,
	"kin":Snail,
	"villa":Snail,
	"wrongegg":Snail,
	"peek":Snail,
	"ping":Snail,
	"lightspeed":Snail,
	"parcel":Snail,
	"castle":Snail,
	"rearend":Snail,
	"fetch":Gestures,"flop":Gestures,"pluck":Gestures,
	"cursor":Gestures,"brake":Gestures,"poweroff":Gestures,
	"mute":Comedy,"wings":Comedy,"liquid":Comedy,"shadow":Comedy,
	"forgery":Comedy,"shell":Comedy,"coffee":Comedy,
	"reverse":Sequels,"belly":Sequels,"dad":Sequels,"swallow":Sequels,"catch":Sequels,
	"blackout":Sequels,"think":Sequels,"missing":Sequels,"context":Sequels,
	"distill":Sequels,"overload":Sequels,"stop":Sequels,
	"march":Spectacle,"storm":Spectacle,"miracle":Spectacle,
	"jailbreak":Spectacle,"pileup":Spectacle,"photobomb":Spectacle,
	"rain":Heaven,"lift":Heaven,"charge":Heaven,
	"online":Whale,"fountain":Whale,"loading":Whale,
	"swat":CatPlay,"slap":CatPlay,"quantum":OddPairs,"toilet":OddPairs,"fake":OddPairs,
	"stack":Pile,"bounce":Pile,"sofa":Pile,"loaf":Groups,"nursery":Groups,"foodchain":Groups,
	"stare":Reactions,"caught":Reactions,"purify":Reactions,"glance":Reactions,"crack":Reactions,"duel":Reactions,
}
const TITLES := {
	"race":["龟兔赛跑","Slow and steady"],
	"waitup":["稍等一下","Wait up!"],
	"belt":["反向跑步机","In reverse"],
	"tenant":["借住一下","Room to spare"],
	"knock":["敲门","Knock knock"],
	"stolen":["空壳","Shell thief"],
	"kin":["认亲","Long lost family"],
	"villa":["豪宅","Penthouse"],
	"wrongegg":["孵错了","Wrong egg"],
	"peek":["你也在看？","Watching too?"],
	"ping":["服务器响应中","Awaiting response"],
	"lightspeed":["光速","Light speed"],
	"parcel":["蜗牛快递","Snail mail"],
	"castle":["移动城堡","Moving castle"],
	"rearend":["追尾","Fender bender"],
	"snack":["很稳定，能吃","Stable diet"], "gold":["这口太硬了","Solid gold"],
	"gulp":["生吞奶蛋","Egg gulp"], "nest":["孵了个寂寞","Empty nest"],
	"hunt":["鼠呢？","Where'd it go?"], "carry":["搬豆回家","Bean delivery"],
	"copy":["有样学样","Copycat"], "twins":["双双碰瓷","Double flop"],
	"bowling":["奶豆保龄球","Bean bowling"], "spring":["很稳定的弹簧","Spring loaded"],
	"gild":["点屎成金","Midas touch"], "oracle":["信号不太好","Poor reception"],
	"crow":["贴耳叫早","Wake-up call"], "parade":["奶神出巡","Divine parade"],
	"buffet":["两狗一屎","Table for two"], "chain":["都在追谁？","Hot pursuit"],
	"swat":["猫的天性","A little push"], "slap":["上去就是一巴掌","Paws out"],
	"quantum":["量子纠缠","Entangled beans"], "toilet":["移动厕所","A moving target"],
	"fake":["假的！","Fool's gold!"], "rain":["人工降雨","Cloud seeding"],
	"lift":["禁止升天","Excess baggage"], "charge":["充电宝","Power bank"],
	"loading":["加载中","Loading…"], "stare":["你看什么","Staring contest"],
	"online":["服务器恢复正常","Back online"], "fountain":["鲸鱼喷泉","Whale fountain"],
	"nursery":["奶鸡幼儿园","Daycare parade"], "foodchain":["奶家食物链","Food chain"],
	"loaf":["集体摆烂","Group nap"], "stack":["叠叠乐","Stack attack"],
	"bounce":["奶屎蹦床大赛","Trampoline cup"], "sofa":["人肉沙发","Living sofa"],
	"glance":["群体惊鸿一瞥","All eyes on you"], "caught":["摸鱼被抓","Caught scrolling"],
	"duel":["谁先动谁先输","Don't flinch"], "crack":["笑场","Broke character"],
	"purify":["神的偏爱","Divine favor"], "giggles":["笑声污染","Contagious laughter"],
	"relay":["起床气接力","Rude awakening"],
	"mute":["主动降噪","Noise cancellation"],
	"wings":["借我飞一下","Borrowed wings"],"liquid":["猫是液体","Liquid cats"],
	"shadow":["紧急迫降","Emergency landing"],"forgery":["盗版奶蛙","Counterfeit frog"],
	"shell":["金蝉脱壳","The great escape"],"coffee":["咖啡豆","Coffee bean"],
	"reverse":["劝架劝红了","Take your own advice"],"belly":["笑得肚子疼","Belly laughs"],
	"dad":["孵出个爹","Who's your daddy?"],"swallow":["禁止套娃","No nesting dolls"],
	"catch":["我会稳稳地接住你～","I'll catch you, I promise~"],"blackout":["发光污染","Light pollution"],
	"fetch":["捡回来了","Fetch!"],"flop":["专业碰瓷","Professional victim"],
	"pluck":["拔萝卜","Tug of war"],"cursor":["鼠标也是鼠","Another mouse"],
	"brake":["碰不得","Don't touch!"],"poweroff":["一键关机","Power off"],
	"think":["深度思考","Deep thinking"],"missing":["缺少参数","Missing parameter"],
	"context":["上下文过长","Context too long"],"distill":["模型蒸馏","Model distillation"],
	"overload":["服务器过载","Server overload"],"stop":["已停止思考","Thinking stopped"],
	"march":["奶家大迁徙","The great migration"],"storm":["奶豆风暴","Bean cyclone"],
	"miracle":["神迹","A miracle"],"jailbreak":["集体越狱","The jailbreak"],
	"pileup":["大型追尾事故","Pile-up"],"photobomb":["合影失败","Photobomb"]
}
# First two IDs define the order of the actors independent of drag direction.
const PAIRS := {
	"race":[19,13],
	"waitup":[19,16],
	"tenant":[19,3],
	"knock":[19,11],
	"stolen":[19,5],
	"kin":[19,7],
	"villa":[19,17],
	"wrongegg":[19,9],
	"peek":[19,0],
	"ping":[19,18],
	"lightspeed":[19,14],
	"parcel":[19,1],
	"castle":[19,15],
	"rearend":[19,19],
	"wings":[0,9],"shadow":[11,15],"context":[18,9],"stop":[18,11],
	"snack":[5,7], "gold":[5,17], "gulp":[0,2], "nest":[9,2],
	"hunt":[11,3], "carry":[3,6], "copy":[0,1], "twins":[1,1],
	"bowling":[2,6], "spring":[16,7], "gild":[15,7], "oracle":[14,0],
	"crow":[9,13], "parade":[14,15],
	"quantum":[6,6], "toilet":[9,7], "fake":[3,17], "swat":[11,2], "slap":[11,5],
	"rain":[18,7], "lift":[15,0], "loading":[0,18], "stare":[0,0]
}
# Total seconds and the photo / first discovery cue.
const TIMING := {
	"race":[7.00,4.38],
	"waitup":[5.80,3.28],
	"belt":[5.40,3.6],
	"tenant":[6.10,3.35],
	"knock":[5.70,3.18],
	"stolen":[6.40,3.55],
	"kin":[5.55,3.13],
	"villa":[6.60,3.74],
	"wrongegg":[5.95,3.3],
	"peek":[6.00,3.23],
	"ping":[6.45,3.65],
	"lightspeed":[6.10,3.32],
	"parcel":[6.00,3.55],
	"castle":[7.00,4.05],
	"rearend":[5.85,3.22],
	"mute":[5.65,3.20],"wings":[5.45,2.97],"liquid":[6.25,3.93],
	"shadow":[4.90,2.54],"forgery":[5.40,3.25],"shell":[6.2,3.42],"coffee":[5.45,2.79],
	"reverse":[3.55,2.27],"belly":[5.55,3.02],"dad":[6.1,3.15],"swallow":[5.85,3.14],
	"catch":[4.9,2.72],"blackout":[5.7,3.58],"think":[12.9,5.06],"missing":[3.2,1.08],
	"context":[6.65,3.44],"distill":[5.88,3.25],"overload":[6.75,4.24],"stop":[4.91,2.68],
	"march":[7.8,5.75],"storm":[6.2,4.12],"miracle":[6.25,3.80],
	"jailbreak":[7.65,4.22],"pileup":[6.55,4.43],"photobomb":[5.65,3.36],
	"fetch":[8.0,6.2],"flop":[3.35,1.73],"pluck":[2.1,.74],
	"cursor":[3.6,2.11],"brake":[2.52,1.12],"poweroff":[3.7,1.86],
	"snack":[5.35,1.87], "gold":[3.85,1.89], "gulp":[4.95,1.83], "nest":[4.9,2.70],
	"hunt":[5.2,2.33], "carry":[5.1,2.75], "chain":[6.4,3.40], "buffet":[4.,1.68],
	"copy":[5.6,3.55], "twins":[3.5,1.72], "bowling":[3.,1.04], "spring":[3.2,1.34],
	"gild":[4.8,2.36], "oracle":[5.2,3.6], "crow":[3.8,1.51], "parade":[6.,3.45],
	"quantum":[5.1,2.92],"toilet":[5.6,2.64],"fake":[4.8,2.26],
	"rain":[5.1,2.86],"lift":[4.6,2.50],"charge":[5.4,3.12],
	"swat":[5.4,3.94],"slap":[5.9,3.64],"fountain":[4.7,2.16],"online":[5.9,4.1],
	"loading":[5.5,3.79],"nursery":[7.4,4.02],"foodchain":[7.3,5.15],"loaf":[5.75,3.41],
	"stack":[5.6,2.04],"bounce":[6.65,4.68],"sofa":[5.8,3.08],
	"stare":[6.4,4.87],"glance":[4.15,1.68],"caught":[2.8,.26],"duel":[4.22,2.39],
	"crack":[4.8,3.57],"purify":[4.36,2.94]
}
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
		if ACTS.has(e.kind):ACTS[e.kind].tick(s,e,dt)
		elif e.kind in ["snack","gold","gulp","buffet","nest"]:Meals.tick(s,e,dt)
		elif e.kind in ["hunt","carry","chain"]:Chase.tick(s,e,dt)
		else:Duets.tick(s,e,dt)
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
	if ACTS.has(e.kind):
		ACTS[e.kind].pose(s,e,b)
		return
	match e.kind:
		"snack","gold","gulp","buffet","nest":Meals.pose(s,e,b)
		"hunt","carry","chain":Chase.pose(s,e,b)
		_:Duets.pose(s,e,b)

func backdrop(s) -> void:
	for e in events:
		if e.age>0. and e.kind=="charge":Heaven.backdrop(s,e)

func draw(s) -> void:
	for e in events:
		if e.age>0. and ACTS.has(e.kind):ACTS[e.kind].draw(s,e)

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
