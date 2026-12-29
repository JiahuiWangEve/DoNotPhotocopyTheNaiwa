extends RefCounted
## Alternate endings and deepmilk encounters. The scene owns its clocks and
## cues. Poses are sampled from those clocks, including in the album camera.
const Duets = preload("res://scripts/duets.gd")
const BLUE := Color("52b7ed")
const ICE := Color("c5eeff")
const TAKEOFF := .96
const LAND := 2.12
const HOP_OFF := 3.36
const BEAN_DROP := 9.96
const SPIT := 4.12
const FULL_SIZE := 4.50
const BELLY_HITS := [1.37, 1.94, 2.40, 2.78, 3.10, 3.36, 3.58, 3.78]

static func _pulse(t:float, low:float, peak:float, high:float) -> float:
	return smoothstep(low,peak,t)*(1.-smoothstep(peak,high,t))

static func _mid(s,x:float,margin:float) -> float:
	var pad:=minf(margin,s._right*.5)
	return clampf(x,pad,s._right-pad)

static func _prepare(s,e:Dictionary) -> void:
	var a=e.cast[0]
	var b=e.cast[1]
	e.act=e.kind
	e.gap=(a.size.x+b.size.x)*.5
	e.lane=maxf(s._top_edge(a),s._top_edge(b))
	var mean:=Vector2.ZERO
	for pet in e.cast:
		e.lane=maxf(e.lane,s._top_edge(pet))
		mean+=Vector2(pet.x,s._floor_y(pet))
	mean/=e.cast.size()
	e.lane=maxf(e.lane,mean.y)
	e.home=_mid(s,mean.x,e.gap+38.)
	e.k=minf(1.,a.size.y/float(s.HEIGHTS[a.id]))
	match e.kind:
		"belly":
			for pet in [a,b]:
				if pet.mood.mode!="happy" and pet.laugh_time<0.:
					pet.mood.set_mode("happy",8.,false)
			if e.cast.size()>2:s.social.front[e.cast[2]]=true
		"dad":
			e.home=_mid(s,mean.x,152.*e.k)
			e.lane=maxf(e.lane,minf(s._ground,183.*e.k))
			s.social.front[e.cast[2]]=true
			s.social.front[a]=true
		"swallow":
			s.social.front[b]=true
		"catch":
			# Lead the whale, with room to coast beyond its initial position.
			var heading:=1 if a.x>b.x else -1
			var pad:float=a.size.x*.69+4.
			if (s._right-b.x if heading>0 else b.x)<pad+122.:heading=-heading
			e.heading=heading
			e.x0=b.x
			e.y0=s._floor_y(b)
			e.home=_mid(s,b.x+heading*maxf(155.,absf(a.x-b.x)+43.),pad)
			e.lane=maxf(s._floor_y(a),minf(190.,s._ground))
			s.social.front[b]=true
		"blackout":
			e.home=_mid(s,b.x-e.dir*(e.gap+16.)*.5,e.gap+29.)
			e.lane=maxf(e.lane,s._floor_y(b))
		"think","missing":
			e.home=_mid(s,a.x,112.*e.k)
			e.lane=maxf(s._floor_y(a),minf(177.,s._ground))
			e.spacing=minf(54.*e.k,s._right*.25)
			e.offsets=[]
			e.starts=[]
			for i in range(1,e.cast.size()):
				var bean=e.cast[i]
				var offset:=float(i-2)
				if e.kind=="missing":
					# The two remaining beans fall outwards; the central
					# slot stays conspicuously empty.
					offset=-1. if bean.x<e.cast[3-i].x or (bean.x==e.cast[3-i].x and i==1) else 1.
				e.offsets.append(offset)
				e.starts.append(bean.above)
				s.social.front[bean]=true
		"context":
			e.lane=maxf(e.lane,minf(196.,s._ground))
			e.home=_mid(s,mean.x,e.gap+64.)
		"overload":
			e.pitch=minf(a.size.x+12.,(s._right-a.size.x-8.)/maxi(1,e.cast.size()-1))
			e.home=_mid(s,mean.x,.5*(e.pitch*(e.cast.size()-1)+a.size.x)+4.)
		"stop":
			s.social.front[b]=true

static func _pair(s,e:Dictionary,gap:float,speed:float,dt:float) -> void:
	Duets._pair(s,e,gap,speed,dt)
	e.cast[0].direction=e.dir
	e.cast[1].direction=-e.dir

static func _reverse(s,e:Dictionary,t:float,dt:float) -> void:
	var a=e.cast[0]
	var b=e.cast[1]
	if t<1.35:_pair(s,e,e.gap+20.,252.,dt)
	if Duets._cue(e,"red",.63):
		a.mood.set_mode("angry",10.,false)
		a.vy=105.
	if Duets._cue(e,"placid",1.20):
		b.mood.set_mode("calm",0.,false)
		b.vy=93.
	if Duets._cue(e,"their_turn",1.68):
		s._say(b,"消消气","Take it easy",1.75)
		s._burst(b.center,s.MAPLE,4)

static func _belly(s,e:Dictionary,t:float,dt:float) -> void:
	var frog=e.cast[0]
	var dog=e.cast[1]
	var bean=e.cast[2] if e.cast.size()>2 else null
	for pet in [frog,dog]:
		if pet.joy_laugh or pet.mood.mode=="happy":s._sync_joy_laugh(pet)
	if t>=BELLY_HITS[-1]:
		if Duets._cue(e,"recoil",BELLY_HITS[-1]):
			s.social.launch(s,frog,-e.dir*299.,201.)
			s.social.launch(s,dog,e.dir*345.,184.)
			s._burst(Vector2(e.home,e.lane-43.),s.MAPLE,8)
			if bean!=null:
				bean.y=bean.above
				s.social.launch(s,bean,e.dir*117.,346.)
				bean.spin=19.*e.dir
		return
	var push:=0.
	var index:=0
	for i in BELLY_HITS.size():
		var beat:float=BELLY_HITS[i]
		var half:float=(beat-BELLY_HITS[i-1])*.5 if i else .29
		push=maxf(push,_pulse(t,beat-half,beat,beat+half))
		if t<beat:break
		index=i+1
		if Duets._cue(e,"tap"+str(i),beat):
			s._burst(Vector2(e.home,e.lane-37.),s.MAPLE,3)
	var gap:float=(98.+(41. if bean!=null else 0.)-push*(29. if bean!=null else 39.))*e.k
	_pair(s,e,gap,345.,dt)
	if bean!=null:
		var start:float=BELLY_HITS[index-1] if index else .70
		var u:=smoothstep(start,BELLY_HITS[index],t)
		var side:=1. if index%2 else -1.
		var offset:float=side*(2.*u-1.)*(gap*.5-37.*e.k)
		s.social.move(s,bean,e.home+offset,e.lane,470.,dt)

static func _dad(s,e:Dictionary,t:float,dt:float) -> void:
	var hen=e.cast[0]
	var egg=e.cast[1]
	var dad=e.cast[2]
	var nest:float=e.home
	# The third actor actually walks behind the nesting hen. Nothing new is
	# printed, and the original egg remains underneath until the reveal.
	var x:float=nest-e.dir*e.k*(56.*(1.-smoothstep(.44,1.17,t))+110.*smoothstep(2.27,3.24,t))
	s.social.move(s,hen,x,e.lane,234.,dt)
	s.social.move(s,egg,nest,e.lane,278.,dt)
	s.social.move(s,dad,nest+e.dir*e.k*(80.*(1.-smoothstep(.64,1.76,t))+103.*smoothstep(3.66,4.9,t)),e.lane,336.,dt)
	hen.direction=e.dir
	dad.direction=-e.dir
	if Duets._cue(e,"cover",1.15):s.social.hidden[egg]=true
	if Duets._cue(e,"shock",2.27):
		hen.vy=233.
		s._burst(Vector2(nest,e.lane-52.),s.MAPLE,7)
	if Duets._cue(e,"peek",3.88):s.social.hidden.erase(egg)
	if Duets._cue(e,"reveal",4.66):
		egg.vy=146.
		s._say(egg,"在这。","Right here.",1.32)

static func _swallow(s,e:Dictionary,t:float,dt:float) -> void:
	var pile=e.cast[0]
	var pup=e.cast[1]
	if t<SPIT:
		var gap:float=lerpf(e.gap+11.,8.*e.k,smoothstep(1.62,2.37,t))
		_pair(s,e,gap,245.,dt)
	if Duets._cue(e,"bite",2.38):
		s.social.hidden[pup]=true
		s._burst(pile.center,s.MAPLE,7)
	# Once out of the mouth, a dog bounced back by a neighbour must hit
	# the pile again instead of staying inside it until the dialogue ends.
	if e.has("burp") and not e.has("separated") and (t>=FULL_SIZE or s._alpha_contact(pile,pup,1.).x==0.):
		e.separated=true
	if Duets._cue(e,"burp",SPIT):
		s.social.hidden.erase(pup)
		# If a bystander bumped the pile, the dog still exits its mouth.
		pup.x=s._fit_x(pup,pile.x+e.dir*8.*e.k)
		pup.previous_x=pup.x
		if s._roam:pup.floor_y=clampf(s._floor_y(pile),s._top_edge(pup),s._ground)
		pup.y=maxf(0.,minf(38.*e.k,s._floor_y(pup)-pup.size.y-6.))
		s.social.launch(s,pup,e.dir*388.,214.)
		pup.spin=e.dir*4.
		pile.squeeze_speed=2.1
		s._burst(pile.center,s.MAPLE,9)
	if Duets._cue(e,"whine",4.69):s._say(pup,"汪？","Woof?",1.08)

static func _catch(s,e:Dictionary,t:float,dt:float) -> void:
	var whale=e.cast[0]
	var hopper=e.cast[1]
	if Duets._cue(e,"promise",.23):s._say(whale,"我会稳稳地接住你～","I've got you~",1.67)
	if t<HOP_OFF:
		s.social.move(s,whale,e.home,e.lane,188.,dt)
		whale.direction=-e.heading
		hopper.direction=e.heading
		# Horizontal and vertical takeoff share the same clock. The landing
		# follows the whale if another pet has nudged it off its mark.
		var u:=clampf((t-TAKEOFF)/(LAND-TAKEOFF),0.,1.)
		var x:float=lerpf(e.x0,whale.x if u>=.96 else e.home,u)
		var y:float=lerpf(e.y0,e.lane,u)
		var speed:float=Vector2(e.x0-e.home,e.y0-e.lane).length()/(LAND-TAKEOFF)
		s.social.move(s,hopper,x,y,maxf(225.,speed*1.4),dt)
	if Duets._cue(e,"pancake",LAND):
		e.landed=s._gap(hopper,whale)<whale.size.x*.5
		if e.landed:s._burst(whale.center,BLUE,7)
	if Duets._cue(e,"depart",HOP_OFF):
		hopper.y=maxf(0.,hopper.above)
		s.social.launch(s,hopper,e.heading*257.,232.)

static func _think(s,e:Dictionary,t:float,dt:float) -> void:
	var whale=e.cast[0]
	var missing:bool=e.kind=="missing"
	var drop:=.49 if missing else BEAN_DROP
	s.social.move(s,whale,e.home,e.lane,200.,dt)
	if t<drop:
		for i in range(1,e.cast.size()):
			var bean=e.cast[i]
			s.social.move(s,bean,e.home+e.offsets[i-1]*e.spacing,e.lane,368.,dt)
	if Duets._cue(e,"release_beans",drop):
		for i in range(1,e.cast.size()):
			var bean=e.cast[i]
			bean.y=maxf(0.,bean.above)
			var dir:float=e.offsets[i-1]
			if dir==0.:dir=-1. if i==1 else 1.
			s.social.launch(s,bean,dir*(208. if i%2 else 121.),14.)
			bean.spin=dir*6.
	if missing:
		if Duets._cue(e,"error",.85):s._say(whale,"缺少参数","Missing parameter",1.96)
	elif Duets._cue(e,"answer",10.66):s._say(whale,"不知道","No idea.",2.)

static func _overload(s,e:Dictionary,t:float,dt:float) -> void:
	for i in e.cast.size():
		var pet=e.cast[i]
		var offset:float=(i-(e.cast.size()-1)*.5)*e.pitch
		if t<2.:s.social.move(s,pet,e.home+offset,e.lane,239.,dt)
		if i==e.cast.size()/2 and Duets._cue(e,"overloaded",3.36):
			s._say(pet,"服务器过载","Overloaded",1.79)
			s._burst(pet.center,BLUE,6)

static func tick(s,e:Dictionary,dt:float) -> void:
	if e.get("act","")!=e.kind:_prepare(s,e)
	var t:float=e.age
	var a=e.cast[0]
	var b=e.cast[1]
	match e.kind:
		"reverse":_reverse(s,e,t,dt)
		"belly":_belly(s,e,t,dt)
		"dad":_dad(s,e,t,dt)
		"swallow":_swallow(s,e,t,dt)
		"catch":_catch(s,e,t,dt)
		"blackout":
			if t<1.17:_pair(s,e,e.gap+17.,199.,dt)
			if Duets._cue(e,"lights_out",2.38):
				b.mood.set_mode("calm",0.,false)
				s._burst(a.center,s.PAPER,5)
			if Duets._cue(e,"lights_on",5.04):s._burst(a.center,s.MAPLE,7)
		"think","missing":_think(s,e,t,dt)
		"context":
			if t<1.13:_pair(s,e,e.gap+68.,198.,dt)
			if Duets._cue(e,"sink",4.03):s.social.hidden[a]=true
			if Duets._cue(e,"surface",5.65):
				s.social.hidden.erase(a)
				a.vy=128.
				s._burst(Vector2(a.x,e.lane-18.),BLUE,6)
		"distill":
			if t<1.:_pair(s,e,e.gap+37.,204.,dt)
			if Duets._cue(e,"mini",2.27):s._burst(b.center,s.MAPLE,8)
			if Duets._cue(e,"restore",4.37):
				b.vy=117.
				s._burst(b.center,s.MINT,7)
		"overload":_overload(s,e,t,dt)
		"stop":
			if t<2.87:
				var reach:float=(b.size.y*.51+a.size.x*.31)
				var gap:=lerpf(e.gap+57.,reach,smoothstep(.96,1.91,t))
				gap=lerpf(gap,e.gap+9.,smoothstep(1.93,2.73,t))
				_pair(s,e,gap,220.,dt)
			if Duets._cue(e,"tap",1.92):
				a.mood.set_mode("lazy",11.,false)
				a.vy=85.
				s._burst(a.center+Vector2(e.dir*32.,-9.),BLUE,6)
			if Duets._cue(e,"asleep",2.16):s._say(a,"已停止思考","Thinking stopped",2.04)

static func _dad_pose(s,e:Dictionary,b,i:int,t:float) -> void:
	var cover:=smoothstep(.81,1.20,t)
	if i==0:
		var sit:=cover*(1.-smoothstep(2.22,2.41,t))
		if t>.89 and t<2.34:
			b.frame=s._poses.nest
			b.flip=e.dir<0
			b.sleep=t<1.78
		var hop:float=70.*e.k*sin(PI*smoothstep(.31,1.1,t))
		var lift:float=36.*e.k*_pulse(t,1.77,2.24,2.61)
		b.above=maxf(b.above,hop+lift)
		b.zoom=1.-sit*.23
		b.lean-=e.dir*.34*_pulse(t,2.23,2.51,3.69)
		if t>2.35 and t<3.57:b.icon="!"
	elif i==1:
		b.zoom=1.-.63*cover*(1.-smoothstep(3.88,4.57,t))
		b.lean+=.17*sin(t*17.)*_pulse(t,3.92,4.38,4.85)
	else:
		b.zoom=1.-.70*smoothstep(.41,1.41,t)+.82*smoothstep(1.76,2.62,t)-.12*smoothstep(3.69,4.95,t)
		b.lean+=.12*e.dir*sin(t*12.)*_pulse(t,1.66,2.,2.58)

static func _swallow_pose(s,e:Dictionary,b,i:int,t:float) -> void:
	var gulp:=smoothstep(1.66,2.38,t)
	if i==1:
		if t>.17 and t<1.14:b.frame=s._poses.sniff
		elif t>=1.14 and t<2.38:b.frame=s._poses.chomp
		b.flip=b.direction<0
		if t<SPIT:
			b.zoom=1.-gulp*.93
			b.lean=lerpf(b.lean,-e.dir*.6,gulp)
			b.above=lerpf(b.above,44.*e.k,gulp)
		elif t<FULL_SIZE:b.zoom=.11+.89*smoothstep(SPIT,FULL_SIZE,t)
		return
	var swell:=smoothstep(1.23,1.66,t)*(1.-smoothstep(4.05,4.59,t))
	var wobble:=sin(t*19.)*_pulse(t,2.22,2.96,4.05)
	if (t>1.31 and t<2.44) or (t>3.92 and t<4.4):
		b.frame=s._poses.get("poo_gulp",s._tex[7])
		b.flip=e.dir<0
	# Stage eases zoom from the previous pose on each physics substep.
	# Sample an absolute size so the gulp cannot compound with the last one.
	b.zoom=1.+.23*swell+.15*_pulse(t,1.45,1.85,2.36)
	b.lean+=.11*wobble
	b.squish+=Vector2(.072,-.101)*wobble
	if t>2.51 and t<3.89:b.squish.x+=.08

static func _catch_pose(s,e:Dictionary,b,i:int,t:float) -> void:
	var impact:=smoothstep(LAND,LAND+.15,t)*(1.-smoothstep(HOP_OFF,HOP_OFF+.57,t))
	if not e.get("landed",true):impact=0.
	var flatten:=impact*.80-.055*_pulse(t,3.82,4.02,4.31)
	if i==0:
		var floor_weight:=smoothstep(.22,1.30,t)*(1.-smoothstep(3.83,4.58,t))
		b.above=lerpf(b.above,0.,floor_weight)
		b.squish=Vector2(1.+flatten*.52,1.-flatten)
		b.lean*=1.-floor_weight
		b.icon=""
	elif t<HOP_OFF:
		var u:=clampf((t-TAKEOFF)/(LAND-TAKEOFF),0.,1.)
		var prep:=_pulse(t,.61,.91,TAKEOFF)
		b.squish+=Vector2(.22,-.31)*(prep+_pulse(t,LAND,LAND+.14,LAND+.34))
		var seat:float=e.cast[0].size.y*.95
		var roof:float=maxf(0.,s._floor_y(b)-b.size.y-6.)
		var peak:=maxf(0.,minf(160.,roof-seat*.61))
		b.above=clampf(seat*u*(1.-flatten)+peak*4.*u*(1.-u),0.,roof)
		b.lean+=e.heading*(-.29*sin(u*TAU)+.14*_pulse(t,2.36,2.66,3.28))
		if t>2.56 and t<3.22:b.icon="?"

static func _think_pose(s,e:Dictionary,b,i:int,t:float) -> void:
	var missing:bool=e.kind=="missing"
	if i==0:
		b.icon=""
		b.lean*=.4
		if missing:b.lean-=e.dir*.22*_pulse(t,.5,.91,1.58)
		elif t<BEAN_DROP:
			b.lean+=.065*sin(t*4.)
			b.above=lerpf(b.above,6.+3.*sin(4.*t),smoothstep(.1,.81,t))
		return
	if t>=(.49 if missing else BEAN_DROP):return
	if missing:
		b.above=e.starts[i-1]
		b.icon="!"
		return
	var up:=smoothstep(.06+i*.11,.72+i*.11,t)
	var phase:=fposmod(t-.21*i,1.32)
	var jump:=sin(PI*minf(1.,phase/.61))
	var roof:=maxf(0.,s._floor_y(b)-b.size.y-5.)
	var base:float=e.cast[0].size.y+20.*e.k
	b.above=minf(roof,(base+21.*jump*e.k)*up)
	b.zoom=1.-.20*up+.12*jump
	b.lean+=TAU*smoothstep(.03,1.21,t)*e.dir

static func _overload_pose(s,e:Dictionary,b,i:int,t:float) -> void:
	var start:float=1.71+minf(.89,i*.17)
	var flip:=smoothstep(start,start+.82,t)
	var recover:=smoothstep(5.19+i*.03,6.22+i*.03,t)
	var weight:=flip-recover
	b.icon=""
	b.lean=lerpf(b.lean,PI+.10*sin(3.2*t+i),weight)
	var half:float=s._art_size(b).length()*.5
	var ceiling:=maxf(0.,s._floor_y(b)-2.*half-6.)
	b.above=lerpf(b.above,minf(ceiling,24.+8.*sin(2.5*t+i)),weight)
	if weight>.98 and b.message_time<=0.:b.icon="bubbles"

static func pose(s,e:Dictionary,b) -> void:
	if e.get("act","")!=e.kind:return
	# The dog regains its size during the physical launch, not after it.
	if b.motion>0. and e.kind!="swallow":return
	var i:int=e.cast.find(b)
	var t:float=e.age
	var d:int=e.dir
	match e.kind:
		"reverse":
			if i==0:
				b.lean+=.17*sin(34.*t)*_pulse(t,.15,.9,1.56)
				b.above+=8.*sin(8.*t)*smoothstep(1.68,2.,t)
			else:b.lean-=.17*d*_pulse(t,1.58,2.04,2.45)
		"belly":
			if i==2 and t<BELLY_HITS[-1]:
				var phase:=t*7.+t*t*2.52
				b.above=e.k*smoothstep(0.,.66,t)*(26.+9.*absf(sin(phase)))
				b.zoom=.74+.055*sin(phase)
				b.lean=phase*.47
		"dad":_dad_pose(s,e,b,i,t)
		"swallow":_swallow_pose(s,e,b,i,t)
		"catch":_catch_pose(s,e,b,i,t)
		"blackout":
			if i==0:
				if t>=2.38 and t<5.04:
					b.frame=s._tex[0]
					b.flip=b.direction>0
					b.above=0.
					b.lean=0.
					b.squish.y-=.13*_pulse(t,2.38,2.54,2.86)
				else:
					b.above*=1.-smoothstep(2.1,2.38,t) if t<2.38 else smoothstep(5.04,5.64,t)
			else:
				if t<2.38:
					b.sleep=t<1.71
					b.lean+=.32*sin(t*12.)*_pulse(t,.48,1.11,1.86)
				b.lean-=d*.43*_pulse(t,1.89,2.37,2.84)
				if t>1.74 and t<2.22:b.icon="!"
		"think","missing":_think_pose(s,e,b,i,t)
		"context":
			if i==0:
				b.icon=""
				b.above*=1.-smoothstep(1.12,3.8,t)
				b.lean-=.07*d*sin(13.*t)*_pulse(t,1.2,3.,4.)
			elif t<4.13:
				b.lean+=sin(t*16.)*.118
				b.squish.y+=.057*sin(t*16.)
			elif t<5.64:b.icon="?"
		"distill":
			var mini:=smoothstep(.94,2.34,t)*(1.-smoothstep(4.33,5.38,t))
			if i==1:
				if t>2.26 and t<4.37:
					b.frame=s._tex[1]
					b.flip=b.direction<0
					b.icon="?"
				b.zoom=1.-.37*mini
			else:
				b.icon=""
				b.lean+=d*.31*_pulse(t,2.76,3.17,3.63)
		"overload":_overload_pose(s,e,b,i,t)
		"stop":
			if i==1 and t>1.44 and t<2.83:
				b.frame=s._poses.cat_swat
				b.flip=b.direction<0
				b.lean+=d*.16*sin(9.*t)
			elif i==0:
				b.icon=""
				if t>1.92:
					b.sleep=true
					b.above*=1.-smoothstep(1.92,2.42,t)
					b.lean+=d*.31*_pulse(t,1.92,2.09,2.41)

static func _ears(s,pile,t:float) -> void:
	# Sample the existing dog's ear directly, excluding the adjacent cheek.
	# Both ears pivot where the folded inner edge meets the crown.
	var mask:=PackedVector2Array([
		Vector2(.300,.102),Vector2(.467,.004),Vector2(.521,.000),
		Vector2(.590,.062),Vector2(.531,.093),Vector2(.491,.128),
		Vector2(.446,.191),Vector2(.413,.238),Vector2(.366,.248),
		Vector2(.320,.224),Vector2(.286,.151)])
	var show:=smoothstep(2.4,2.61,t)*(1.-smoothstep(3.65,3.94,t))
	var size:Vector2=s._art_size(pile)
	for side in [-1,1]:
		var skew:=.073 if pile.flip else -.073
		# The pile looks three-quarters sideways. Its farther ear has
		# to tuck into the narrow crown, clear of the eye on the rim.
		var far:bool=(side>0)==pile.flip
		var root:=Vector2(skew+(.058 if far else .135)*side,-.373 if far else -.339)
		var pin:Vector2=pile.center+(size*root).rotated(pile.lean)
		var scale:float=size.y*.84*show
		var wiggle:float=pile.lean+side*(.17*sin(t*18.+side)-.04)
		var vertices:=PackedVector2Array()
		for pos in mask:
			var p:Vector2=(pos-Vector2(.563,.082))*scale
			p.x*=-side
			vertices.append(pin+p.rotated(wiggle))
		if scale>.2:s.draw_polygon(vertices,PackedColorArray([Color.WHITE]),mask,s._tex[5])

static func _lamp(s,e:Dictionary,t:float) -> void:
	var a=e.cast[0]
	var off:bool=t>=2.38 and t<5.04
	if not off:
		var glow:=smoothstep(.02,.73,t)*(1.-smoothstep(1.96,2.39,t)) if t<2.38 else smoothstep(5.04,5.48,t)
		for i in 7:
			var ray:=Vector2.from_angle(i*TAU/7.+.66*t)
			var pos:Vector2=a.center+ray*a.size.y*.47
			s._star(pos,glow*(5.+1.1*sin(15.*t+i)),s.MAPLE)
	if t<1.27 or t>4.25:return
	var p:Vector2=a.center+Vector2(e.dir*a.size.x*.26,-4.)
	var sw:=_pulse(t,1.27,1.76,4.25)
	var fill:Color=Color("857a65") if off else Color("ebad36")
	s._round_box(Rect2(p-Vector2(11.,6.),Vector2(22.,12.)),fill,6.)
	var knob:=5.-10.*smoothstep(2.15,2.39,t)
	s.draw_circle(p+Vector2(knob,0.),4.5,s.PAPER,true,-1.,true)
	if sw>.7:s._star(p+Vector2(9.,-7.),5.*_pulse(t,2.07,2.37,2.62),Color.WHITE)

static func _spinner(s,p:Vector2,t:float,weight:float) -> void:
	for j in 8:
		var f:=float(j)/8.
		var pos:=p+Vector2.from_angle(t*5.8-f*TAU)*9.
		s.draw_circle(pos,(3.08-1.92*f)*weight,BLUE.lerp(ICE,f),true,-1.,true)

static func _chat(s,e:Dictionary,t:float) -> void:
	var a=e.cast[0]
	var hen=e.cast[1]
	var y:float=e.lane
	if t<4.45:
		var lines:=["喔！","喔喔？","喔喔喔喔！","喔喔喔喔喔！"]
		var x:float=lerpf(a.x,hen.x,.43)
		var latest:=mini(3,floori((t-.72)/.73))
		for i in range(latest+1):
			var line:String=lines[i] if not s._english else ["Hey!","Hello?","Still there?","Helloooo!"][i]
			var u:=smoothstep(.72+.73*i,.97+.73*i,t)
			var base:float=y-62.-(latest-i)*29.+(1.-u)*11.+smoothstep(3.68,4.45,t)*102.
			# The album includes a fixed margin above the cast. When pets
			# are very small, scroll the oldest line off the top early.
			var top:float=maxf(28.,hen.box.position.y-60.)
			if base<y and base>top:s._bubble(line,x+e.dir*(i%2)*6.,base)
	if t>=4.03 and t<5.65:
		# The transparent desktop has no ground texture to cover the whale.
		# Crop the source to the changing waterline, leaving no rectangle.
		var size:Vector2=a.size
		var h:float=1.-smoothstep(4.03,4.8,t)+smoothstep(5.05,5.65,t)
		var anchor:=Vector2(a.x,y)
		var tex:Texture2D=s._tex[18]
		if h>.003:
			var uv:=Rect2(Vector2.ZERO,tex.get_size()*Vector2(1.,h))
			s.draw_set_transform(anchor,0.,Vector2(-1.,1.) if a.flip else Vector2.ONE)
			s.draw_texture_rect_region(tex,Rect2(-size.x*.5,-size.y*h,size.x,size.y*h),uv,s._mood_ink(a))
			s.draw_set_transform(Vector2.ZERO)
		s._oval(anchor-Vector2(0.,1.),Vector2(size.x*.53,2.8),Color(.29,.71,.94,.67))
		for i in 5:
			var u:=fposmod(t*1.7+i*.25,1.)
			var pos:=anchor+Vector2((i-2)*size.x*.205,-5.-31.*u)
			s.draw_circle(pos,3.-2.*u,ICE,true,-1.,true)

static func draw(s,e:Dictionary) -> void:
	if e.get("act","")!=e.kind:return
	var t:float=e.age
	var a=e.cast[0]
	var b=e.cast[1]
	match e.kind:
		"reverse","distill":
			var reverse:bool=e.kind=="reverse"
			var start:=1.65 if reverse else .88
			for i in 9:
				var u:float=(t-start-.126*i)/(.71 if reverse else 1.24)
				if u<=0. or u>=1.:continue
				var pos:Vector2=b.center.lerp(a.center,u)
				pos.y-=sin(PI*u)*(23.+float(i%3)*7.)
				var radius:=sin(u*PI)*4.6
				if reverse:s._star(pos,radius,s.MAPLE)
				else:
					s.draw_circle(pos,radius,BLUE,true,-1.,true)
					s.draw_circle(pos-Vector2(.8,1.),radius*.55,ICE,true,-1.,true)
		"swallow":
			if t>2.40 and t<3.94:_ears(s,a,t)
		"blackout":_lamp(s,e,t)
		"context":_chat(s,e,t)
		"overload","stop":
			var until:=1.90 if e.kind=="stop" else 1.72
			var amount:=smoothstep(.01,.23,t)*(1.-smoothstep(until,until+.14,t))
			if amount>0.:
				for pet in e.cast:
					if pet.id==18:_spinner(s,pet.center-Vector2(0.,pet.size.y*.60+5.),t,amount)
