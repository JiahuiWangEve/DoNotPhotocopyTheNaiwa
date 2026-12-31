extends RefCounted
## Rebuild the recorded cast on the album's private stage. No recipes, real
## pointer, saved roster, or discovery signals participate in playback.
const Social=preload("res://scripts/social.gd")
const Model=preload("res://scripts/model.gd")
const MIN_CAST:={
	"belt":1,"caught":1,"brake":1,"flop":1,"online":1,"giggles":1,
	"chain":3,"buffet":3,"shell":3,"dad":3,"think":4,"missing":3,
	"foodchain":5,"overload":3,"march":4,"storm":4,"miracle":4,
	"jailbreak":3,"pileup":3,"photobomb":3
}

static func supported(kind:String,ids:Array) -> bool:
	if kind not in Social.TITLES or ids.size()<MIN_CAST.get(kind,2) or ids.size()>Model.MAX_ROAM_CAST:return false
	if Social.ACTS.get(kind)==Social.Snail:
		if ids[0]!=19:return false
		if kind=="belt":return ids.size()==1
		if ids[1]!=Social.PAIRS[kind][1]:return false
	for id in ids:
		if not (id is int or id is float) or int(id)!=id or int(id) not in Model.ACTIVE:return false
	return true

static func _mood(b,mode:String) -> void:
	b.mood.set_mode(mode,25.,false)
	b.mood.shown=mode
	b.mood.intensity=1.

static func _at(s,b,x:float) -> void:
	b.x=s._fit_x(b,x)
	b.previous_x=b.x
	b.target=b.x
	s._pose(b)

static func start(s,kind:String,pets:Array,ending:String) -> bool:
	if pets.is_empty():return false
	var a=pets[0]
	var mid:float=s._right*.5
	# Both of these discoveries come directly from ordinary mood changes.
	if kind in ["giggles","relay"]:
		s.set_meta("sequence_live",kind)
		if kind=="giggles":
			_mood(a,"happy")
			a.vy=104.
		else:
			_mood(a,"angry")
			_mood(pets[1],"lazy")
			_at(s,a,mid-118.)
			_at(s,pets[1],mid+64.)
		s._pose(a)
		return true
	match kind:
		"loaf":
			for b in pets:_mood(b,"lazy")
		"sofa":_mood(a,"lazy")
		"blackout":_mood(pets[1],"lazy")
		"purify","reverse":
			_mood(pets[1],"angry")
			s.social._until.reverse=INF
		"crack":
			_mood(a,"angry")
			_mood(pets[1],"happy")
		"catch":_mood(a,"happy")
		"belly":
			for b in pets.slice(0,2):_mood(b,"happy")
		"duel":
			for b in pets:b.trait_id=s.Temper.Trait.HOTHEADED
		"stack","fountain":
			for i in pets.size():_at(s,pets[i],mid+14.*(i-(pets.size()-1)*.5))
		"cursor":
			s._portrait=true
			s.social.hand.pointer=a.center
		"fetch":
			_at(s,a,mid-135.)
			_at(s,pets[1],mid-53.)
		"pluck":
			_at(s,a,mid)
			_at(s,pets[1],mid)
		"flop":
			_at(s,a,mid+41.)
			_at(s,pets[1],mid-123.)
	var slot:=0 if kind in ["liquid","coffee","belt"] else -1
	var cast:=pets.slice(0,1) if kind in ["flop","pluck"] else pets
	if not s.social.begin(s,kind,cast,true,slot):return false
	var e:Dictionary=s.social.active[a]
	match kind:
		"fetch":
			e.home=Vector2(pets[1].x,s._floor_y(pets[1]))
			e.roll={"reverse":.82,"crash":.98}.get(ending,.3)
			e.shot=INF
			e.duration=10.
			s.social.launch(s,pets[1],376.,172.)
			pets[1].spin=2.6
		"purify":e.recorded_heal=ending!="failed"
		"pluck":
			e.hen=pets[1]
			e.pivot=Vector2(a.x,s._floor_y(a))
			e.shot=INF
			e.duration=3.
			s._held=e.hen
		"flop":
			e.driver=pets[1]
			e.side=1
			e.origin=Vector2(a.x,s._floor_y(a))
			s._held=e.driver
		"poweroff":e.heights=[43.,56.]
		"brake":
			e.turn=3
			e.rise=30.
	return true

static func tick(s,dt:float) -> void:
	if s.has_meta("sequence_live"):
		var pets:Array=s._buddies
		var t:float=s._clock
		if s.get_meta("sequence_live")=="giggles":
			var delay:=minf(.58,5./pets.size())
			for i in range(1,pets.size()):
				if t-dt<delay*i and t>=delay*i:s._infect(pets[i-1],pets[i])
			if t>delay*pets.size()+2.2:s.remove_meta("sequence_live")
		else:
			var a=pets[0]
			var b=pets[1]
			if t<.96:
				var target:float=b.x-(a.size.x+b.size.x)*.46
				s.social.move(s,a,target,s._floor_y(b),195.,dt)
			elif t-dt<.96:
				s._relay_touch(a,b)
				s.social.launch(s,b,172.,142.)
			if t>3.1:s.remove_meta("sequence_live")
		return
	if s.social.events.is_empty():return
	var e:Dictionary=s.social.events[0]
	match e.kind:
		"purify":
			if e.has("heal"):e.heal=e.recorded_heal
		"pluck":
			if e.has("pop"):s._held=null
			else:
				e.hen.y=105.*smoothstep(.12,.9,e.age)
				e.hen.x=e.pivot.x+28.*smoothstep(.12,.9,e.age)
		"flop":
			e.driver.x=e.origin.x-164.+298.*smoothstep(0.,1.12,e.age)
			e.driver.y=68.*sin(PI*smoothstep(.05,1.32,e.age))
			e.driver.direction=1
			e.driver.target=e.driver.x
			if e.age>1.66:s._held=null
