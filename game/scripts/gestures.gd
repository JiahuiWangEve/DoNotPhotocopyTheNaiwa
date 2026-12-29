extends RefCounted
## Pointer gestures are sampled in game coordinates. No OS cursor control.
const Duets=preload("res://scripts/duets.gd")
var press:Dictionary={}
var pointer:=Vector2.INF
var still:=0.
var drag_gag:=false
var origin:=Vector2.ZERO

func _ready_for(s,kind:String) -> bool:
	return s.social.enabled and not s._quiet and s._scene<0 and s.social._until.get(kind,0.)<=s._clock

func remember(s,b) -> void:
	press={}
	drag_gag=false
	origin=Vector2(b.x,s._floor_y(b))
	if not s.social.enabled or s._quiet:return
	var e:Dictionary=s.social.active.get(b,{})
	if b.id==11 and b.idle_age>=0. and s._cat_view(b.idle_age)>=0:
		press={"kind":"brake","turn":s._cat_view(b.idle_age),"height":b.above}
	elif not e.is_empty():
		var cast:Array=e.cast.duplicate()
		if e.kind=="charge" and b==cast[0]:
			press={"kind":"poweroff","cast":cast,"heights":[cast[0].above,cast[1].above]}
		elif e.kind=="nest" and b==cast[0] and e.age>=.94 and e.age<3.22:
			press={"kind":"pluck","egg":cast[1]}
		elif e.kind=="think" and b.id==6 and e.age<9.96:
			cast.erase(b)
			press={"kind":"missing","cast":cast}

func drag(s,b,point:Vector2) -> void:
	if drag_gag or not s.social.enabled or s._quiet or s._scene>=0:return
	if press.get("kind")=="missing":
		drag_gag=s.social.begin(s,"missing",press.cast,true)
		press={}
		return
	if press.get("kind")=="pluck":
		var egg=press.egg
		if s.social.begin(s,"pluck",[egg],true):
			var e:Dictionary=s.social.active[egg]
			# Manage only the egg. Its parent always follows the player's grip.
			e.hen=b
			e.pivot=origin
			e.shot=INF
			e.duration=3.
			drag_gag=true
		press={}
		return
	if not _ready_for(s,"flop"):return
	# Check the swept direction while there is still daylight between them.
	var d:Vector2=point-s._anchor
	if d.length()<16.:return
	var nearest=null
	var dist:=156.
	for mini in s._buddies:
		if mini.id!=1 or not s.social._eligible(s,mini,false):continue
		var gap:Vector2=mini.center-point
		if gap.length()<dist and d.normalized().dot(gap.normalized())>.46:
			nearest=mini
			dist=gap.length()
	if nearest!=null and s.social.begin(s,"flop",[nearest],false):
		var e:Dictionary=s.social.active[nearest]
		e.driver=b
		e.side=1 if nearest.x>=b.x else -1
		e.origin=Vector2(nearest.x,s._floor_y(nearest))
		drag_gag=true

func clicked(s,b) -> bool:
	var saved:=press
	press={}
	if s._quiet:return false
	if saved.get("kind")=="poweroff":
		if s.social.begin(s,"poweroff",saved.cast,true):
			s.social.active[b].heights=saved.heights
			return true
	if saved.get("kind")=="brake":
		var pets:=[b]
		for other in s._buddies:
			if other.size.y>b.size.y*1.12 or s._gap(b,other)>165. or not s.social._eligible(s,other,false):continue
			if other!=b:pets.append(other)
		if s.social.begin(s,"brake",pets,true):
			var e:Dictionary=s.social.active[b]
			e.turn=saved.turn
			e.rise=saved.height
			return true
	return false

func pointer_step(s,point:Vector2,dt:float) -> void:
	if not s.social.enabled or s._quiet or s._held!=null or s._scene>=0 or s.drag_prop_index>=0:
		still=0.
		return
	if point.distance_squared_to(pointer)>16.:
		pointer=point
		still=0.
	if not _ready_for(s,"cursor") or point.x<0 or point.y<0 or point.x>=s._right or point.y>=s._height:return
	still+=dt
	if still<1.15:return
	still=0.
	var mouse=null
	var cat=null
	var reach:=94.
	for pet in s._buddies:
		if pet.id!=3 or not s.social._eligible(s,pet,false):continue
		var gap:float=point.distance_to(pet.center)
		if gap<reach:
			mouse=pet
			reach=gap
	if mouse==null:return
	reach=320.
	for pet in s._buddies:
		if pet.id!=11 or not s.social._eligible(s,pet,false):continue
		var gap:float=s._gap(mouse,pet)
		if gap<reach:
			cat=pet
			reach=gap
	if cat!=null and s.social.begin(s,"cursor",[mouse,cat],false):
		s.social.active[mouse].aim=point

func fetch(s,b) -> bool:
	if not s.social.enabled or s._quiet or s._scene>=0:return false
	var dog=null
	var distance:=INF
	for pet in s._buddies:
		if pet==b or pet.id!=5 or pet.motion>0. or not s.social._eligible(s,pet,true):continue
		var gap:float=s._gap(pet,b)
		if gap<distance:
			distance=gap
			dog=pet
	if dog==null:return false
	# Keep the exact throw, including the spin and the vertical desktop drift.
	var velocity:=Vector3(b.vx,b.vy,b.drift_y)
	var spin:float=b.spin
	var topple:bool=b.topple
	var motion:float=b.motion
	if not s.social.begin(s,"fetch",[dog,b],true):return false
	var e:Dictionary=s.social.active[dog]
	b.vx=velocity.x
	b.vy=velocity.y
	b.drift_y=velocity.z
	b.spin=spin
	b.topple=topple
	b.motion=motion
	e.home=origin
	e.shot=INF
	e.duration=10.
	e.roll=s._rng.randf()
	return true

static func _point(s,b) -> Vector2:
	return Vector2(b.x,s._floor_y(b))

static func _walk(s,b,to:Vector2,speed:float,dt:float) -> void:
	s.social.move(s,b,to.x,to.y,speed,dt)

static func _fetch(s,e:Dictionary,dt:float) -> void:
	var dog=e.cast[0]
	var pet=e.cast[1]
	var t:float=e.age
	if not e.has("home"):e.home=_point(s,dog)
	if not e.has("roll"):e.roll=.82
	if not e.has("pickup"):
		var aim:=_point(s,pet)
		if t<.18:
			dog.direction=1 if pet.x>dog.x else -1
			return
		_walk(s,dog,aim,maxf(342.,s._gap(dog,pet)*1.6),dt)
		if pet.y>1. or pet.motion>0. or dog.motion>0. or s._gap(dog,pet)>maxf(49.,dog.size.x*.45):return
		e.pickup=t
		e.swap=e.roll>=.75
		e.carrier=pet if e.swap else dog
		e.rider=dog if e.swap else pet
		var base:Vector2=_point(s,e.carrier)
		e.home.x=s._fit_x(e.carrier,e.home.x)
		e.home.y=clampf(e.home.y,maxf(s._top_edge(pet),s._top_edge(dog)),s._ground) if s._roam else s._ground
		e.side=1 if e.home.x>base.x else -1
		e.run=clampf(base.distance_to(e.home)/242.,.76,3.9)
		e.shot=t+.61+(e.run+.19 if e.roll>=.95 else e.run*.50)
		e.duration=t+e.run+1.92
		pet.fallen=0.
		pet.topple=false
		s.social.front[e.rider]=true
		s._burst(pet.center,s.MAPLE,4)
	var u:float=t-e.pickup
	var ride=e.rider
	var base=e.carrier
	var done:float=.61+e.run
	if u<done:
		var remaining:=maxf(dt,done-u)
		if u>.61:_walk(s,base,e.home,maxf(158.,_point(s,base).distance_to(e.home)/remaining),dt)
		var perch:=_point(s,base)
		# Seat the rider over the back, clear of the dog's eyes.
		perch.x-=e.side*base.size.x*(.095 if e.swap else .23)
		_walk(s,ride,perch,maxf(338.,absf(base.vx)+absf(base.pace_y)+32.),dt)
		base.direction=e.side
		ride.direction=e.side
	elif not e.has("returned"):
		e.returned=true
		ride.y=ride.above
		var d:int=-e.side
		if ride.x<100.:d=1
		elif ride.x>s._right-100.:d=-1
		s.social.launch(s,ride,d*211.,105.)
		if e.roll>=.95:
			s.social.launch(s,base,-d*216.,157.)
			base.spin=-d*9.
			ride.spin=d*13.
		s._say(dog,"捡回来了！","Fetched!",1.25)

static func _fetch_pose(s,e:Dictionary,b) -> void:
	if not e.has("pickup"):
		if b==e.cast[0]:
			b.lean+=e.dir*.09*sin(b.step*1.2)
			b.above+=absf(sin(e.age*14.))*5.
			if e.age<.45:b.icon="!"
		return
	var u:float=e.age-e.pickup
	var ride=e.rider
	var base=e.carrier
	var up:=smoothstep(.0,.49,u)
	var stride:=absf(sin(maxf(0.,u-.61)*13.))
	if e.has("returned"):return
	if b==base:
		b.above+=stride*4.
		b.squish.y-=.13*sin(smoothstep(.0,.54,u)*PI)
		if b.id in [6,2]:b.lean+=sin(u*12.)*.33
	elif b==ride:
		if e.swap and u>.19:
			b.frame=s._poses.pup_flat
			b.flip=e.side<0
			b.zoom=lerpf(.36,.48,smoothstep(.19,.58,u))
		else:
			b.zoom=lerpf(1.,minf(1.,base.size.y*1.1/b.size.y),up)
		var height:float=base.size.y*(.80 if e.swap else .60)+stride*4.
		b.above=up*maxf(0.,minf(s._floor_y(b)-b.size.y*b.zoom-3.,height))
		b.lean=up*.08*sin(u*12.)

static func tick(s,e:Dictionary,dt:float) -> void:
	var a=e.cast[0]
	var t:float=e.age
	match e.kind:
		"fetch":_fetch(s,e,dt)
		"flop":
			if not e.has("origin"):
				e.origin=_point(s,a)
				e.side=e.dir
			if Duets._cue(e,"spill",.16):s._burst(a.center,s.PAPER,3)
			if t>.42 and t<1.6 and e.get("driver")==s._held and s._held!=null:
				var to:=_point(s,s._held)
				var d:=to-Vector2(e.origin)
				if d.length()>55.:
					_walk(s,a,e.origin+d.limit_length(117.),112.,dt)
					a.direction=1 if d.x>0 else -1
					e.crawl=t
			if Duets._cue(e,"act",1.62):s._say(a,"哎哟。","Ouch.",1.15)
			if Duets._cue(e,"up",2.94):a.vy=133.
		"pluck":
			var hen=e.get("hen",s._held)
			if e.has("pop"):return
			if hen==null or hen!=s._held:
				e.duration=t
				return
			var p:=_point(s,hen)-Vector2(0,hen.y)
			var gap:=p.distance_to(e.pivot)
			e.tension=minf(1.,gap/96.)
			_walk(s,a,e.pivot.lerp(p,.36),237.,dt)
			if gap>96. or t>.94:
				pop(s,e)
		"cursor":
			var cat=e.cast[1]
			if not e.has("aim"):e.aim=a.center
			if t<1.59:
				# Limit the chase to a short local pounce even if the player
				# whips the pointer across the entire monitor.
				var mouse:Vector2=s.social.hand.pointer
				if mouse.is_finite() and mouse.distance_to(e.aim)<238.:
					e.aim=e.aim.move_toward(mouse,262.*dt)
				var p:=Vector2(e.aim.x,e.aim.y+a.size.y*.5)
				_walk(s,a,p,204.,dt)
				_walk(s,cat,p+Vector2(e.dir*105.,0.),220.,dt)
				cat.direction=-e.dir
			if Duets._cue(e,"dodge",1.56):
				s.social.launch(s,a,-e.dir*283.,198.)
				cat.vy=165.
			if t>=1.56 and t<2.15:_walk(s,cat,e.aim+Vector2(e.dir*32.,cat.size.y*.5),281.,dt)
			if Duets._cue(e,"hit",2.03):
				s._burst(cat.center-Vector2(e.dir*cat.size.x*.53,0.),s.MAPLE,6)
				s._say(cat,"？","?",1.0)
		"brake":
			if Duets._cue(e,"kick",.91):
				for pet in e.cast.slice(1):
					var side:=1 if pet.x>a.x else -1
					s.social.launch(s,pet,side*323.,187.,(s._floor_y(pet)-s._floor_y(a))*2.)
					pet.spin=side*10.
				s._burst(a.center,s.MINT,9)
		"poweroff":
			var angel=e.cast[1]
			if Duets._cue(e,"switch",.27):
				s._burst((a.center+angel.center)*.5,s.PAPER,4)
			if Duets._cue(e,"off",.75):
				for pet in e.cast:
					s._burst(Vector2(pet.x,s._floor_y(pet)-3.),s.MAPLE,4)
			if Duets._cue(e,"on",2.80):
				for pet in e.cast:pet.vy=151.
				s._burst(a.center,s.PAPER,7)

static func pop(s,e:Dictionary) -> void:
	if e.has("pop"):return
	var egg=e.cast[0]
	e.pop=e.age
	e.duration=e.age+1.18
	var hen=e.hen
	var dir:=1 if egg.x>=hen.x else -1
	egg.y=egg.above
	s.social.launch(s,egg,dir*185.,198.)
	egg.spin=dir*9.
	s._burst(egg.center,s.MAPLE,6)
	# A quick tug may end between two physics steps, while the hen
	# is still on the pointer. Include both actual actors in its photograph.
	if not e.snapped:
		e.snapped=true
		s.report_encounter("pluck",[egg,hen])

static func pose(s,e:Dictionary,b) -> void:
	var t:float=e.age
	var i:int=e.cast.find(b)
	match e.kind:
		"fetch":_fetch_pose(s,e,b)
		"flop":
			if t>.15 and t<2.95:
				b.frame=s._poses.mini_fall
				b.flip=b.direction<0
				b.zoom=.70
				b.lean=.025*sin(t*20.) if e.has("crawl") and t-e.crawl<.10 else 0.
				b.squish.x=1.+.11*sin(t*23.) if t<1.60 and e.has("crawl") else 1.
				if t<.43:b.icon="!"
			else:b.lean+=e.side*.49*sin(PI*minf(1.,t/.17))
		"pluck":
			if not e.has("pop"):
				var pull:float=e.get("tension",0.)
				b.above=minf(35.*pull,maxf(0.,s._floor_y(b)-b.size.y-3.))
				b.zoom=.67
				b.squish=Vector2(1.-.22*pull,1.+.35*pull)
				b.icon="!"
		"cursor":
			if i==1:
				b.flip=e.dir>0
				if t>=1.74 and t<2.6:b.frame=s._poses.cat_swat
				b.squish.y-=.22*sin(PI*smoothstep(.8,1.55,t))
			elif t<1.45:b.lean=e.dir*.16*sin(t*8.)
		"brake":
			if i==0:
				var spin:=smoothstep(.28,1.80,t)
				var turn:=posmod(int(e.get("turn",0))-roundi(spin*78.),10)
				if t<1.80:
					b.frame=s._poses.cat_turn[mini(turn,10-turn)]
					b.flip=(turn>5)!=(b.direction<0)
				var rise:float=e.get("rise",29.)
				b.above=minf(maxf(0.,s._floor_y(b)-b.size.y-3.),lerpf(rise,39.,smoothstep(0.,.43,t))*(1.-smoothstep(1.72,2.09,t)))
				b.lean=.14*sin(t*41.)*(1.-smoothstep(0.,.44,t))
				if t<.37:b.icon="!"
				b.squish.y-=.19*sin(PI*smoothstep(2.,2.38,t))
		"poweroff":
			var off:=smoothstep(.24,.31,t)*(1.-smoothstep(2.67,2.92,t))
			var drop:=smoothstep(.28,.75,t)
			var heights:Array=e.get("heights",[36.,44.])
			b.above=maxf(b.y,float(heights[i])*(1.-drop))
			if off>.5:
				if i==0:b.frame=s._tex[0]
				b.tint=Color.WHITE.lerp(Color(.60,.58,.57),off)
				b.sleep=true
			b.lean=(1 if i==0 else -1)*e.dir*1.51*drop*(1.-smoothstep(2.49,3.27,t))
			b.squish.y-=.23*sin(PI*smoothstep(.69,1.,t))

static func draw(s,e:Dictionary) -> void:
	var b=e.cast[0]
	var t:float=e.age
	match e.kind:
		"pluck":
			if not e.has("hen") or (e.has("pop") and t-e.pop>.14):return
			var r:Vector2=e.hen.box.get_center()+Vector2(0,e.hen.box.size.y*.39)
			var start:Vector2=b.box.get_center().move_toward(r,b.box.size.y*.39)
			var width:float=lerpf(8.,2.,e.get("tension",0.))
			s.draw_line(start,r,Color("e4a74d"),width+2.,true)
			s.draw_line(start,r,Color("ffed9f"),width,true)
		"brake":
			if t<.4 or t>1.66:return
			for k in 3:
				var pts:=PackedVector2Array()
				for j in 14:
					var u:=k*TAU/3.-t*14.+j*.078
					pts.append(b.center+Vector2(cos(u)*b.size.x*.66,sin(u)*b.size.y*.29))
				s.draw_polyline(pts,Color(1.,.89,.54,.83),2.,true)
		"cursor":
			if t>1.74 and t<2.49:
				var pos:Vector2=e.cast[1].center-Vector2(e.dir*e.cast[1].size.x*.50,0.)
				s._star(pos,11.*sin(PI*(t-1.74)/.75),s.MAPLE)
				# The system pointer isn't part of the game's album texture.
				if s._portrait:
					var arrow:=PackedVector2Array()
					for delta in [Vector2(0,0),Vector2(2,20),Vector2(7,15),Vector2(11,23),Vector2(15,21),Vector2(11,13),Vector2(18,13)]:
						arrow.append(pos+Vector2(-e.dir*14.,-10.)+delta)
					s.draw_colored_polygon(arrow,s.PAPER)
					arrow.append(arrow[0])
					s.draw_polyline(arrow,s.INK,1.6,true)
		"poweroff":
			if t>.35 and t<2.48:
				for pet in e.cast:
					var p:=Vector2(pet.x,pet.box.position.y-10.)
					s._round_box(Rect2(p-Vector2(10,5),Vector2(20,10)),s.INK,2.)
					s._round_box(Rect2(p-Vector2(8,3),Vector2(16,6)),s.PAPER,1.)
					s._round_box(Rect2(p-Vector2(7,2),Vector2(3,4)),s.CORAL,.8)
					s.draw_rect(Rect2(p+Vector2(10,-2),Vector2(2,4)),s.INK)
