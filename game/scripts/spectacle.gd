extends RefCounted
## Large, interruptible gatherings for desktop roam. Only the live participants
## are reserved, and every mark is reached by moving from the current position.
const Duets = preload("res://scripts/duets.gd")
const SCENES := ["march","storm","miracle","jailbreak","photobomb"]

static func _nearest(s, lead, pool:Array, limit:int, radius:float=INF) -> Array:
	var picks:Array=[]
	for pet in pool:
		if pet!=lead and s._gap(lead,pet)<=radius:picks.append(pet)
	picks.sort_custom(func(a,b):return s._gap(lead,a)<s._gap(lead,b))
	return picks.slice(0,limit)

static func _of_kind(pool:Array,id:int) -> Array:
	var pets:Array=[]
	for b in pool:
		if b.id==id:pets.append(b)
	return pets

static func _cast_for(s,kind:String,pool:Array) -> Array:
	var leader:int={"march":9,"storm":11,"miracle":14,"jailbreak":16,"photobomb":0}[kind]
	var leads:=_of_kind(pool,leader)
	if leads.is_empty():return []
	var lead=leads[s._rng.randi_range(0,leads.size()-1)]
	var radius:=maxf(540.,Vector2(s._width,s._height).length()*.52)
	match kind:
		"storm":
			var beans:=_nearest(s,lead,_of_kind(pool,6),6,radius)
			if beans.size()>=3:return [lead]+beans
		"jailbreak":
			if leads.size()>=3:return [lead]+_nearest(s,lead,leads,5)
		"miracle","march","photobomb":
			var need:=16 if kind=="photobomb" else 7
			var tails:=_nearest(s,lead,_of_kind(pool,need),1,radius)
			if tails.is_empty():return []
			var stars:=[lead]
			if kind=="miracle":
				var gods:=_nearest(s,lead,leads,1,radius)
				if gods.is_empty():return []
				stars.append(gods[0])
			var others:Array=[]
			for b in pool:
				if b not in stars and b.id!=need and (kind!="miracle" or b.id not in [14,17]):
					others.append(b)
			var cap:int={"march":5,"miracle":4,"photobomb":3}[kind]
			var guests:=_nearest(s,lead,others,cap,radius)
			if guests.size()>=(2 if kind=="march" else 1):
				return stars+guests+tails
	return []

static func choose(s) -> Array:
	if not s._roam or s._quiet or s._scene>=0:return []
	var pool:Array=[]
	for b in s._buddies:
		if s.social._eligible(s,b,false):pool.append(b)
	if pool.size()<3:return []
	var options:Array=[]
	for kind in SCENES:
		if s.social._until.get(kind,0.)>s._clock:continue
		var cast:=_cast_for(s,kind,pool)
		if not cast.is_empty():options.append([kind,cast])
	if options.is_empty():return []
	return options[s._rng.randi_range(0,options.size()-1)]

static func chase(s,sender,other) -> Array:
	if not s._roam or s._quiet or s._scene>=0 or s.social._until.get("pileup",0.)>s._clock:return []
	if sender==other or sender.mood.mode!="angry" or other.trait_id!=s.Temper.Trait.HOTHEADED:return []
	for actor in [sender,other]:
		if actor not in s._buddies or not s.social._eligible(s,actor,true):return []
	# Choose successive neighbours, rather than chasing across a blank screen.
	var pool:Array=[]
	for b in s._buddies:
		if b==sender or b==other:continue
		if s.social._eligible(s,b,false) or (b.mood.mode=="angry" and b.motion<=0. and s.social._eligible(s,b,true)):
			pool.append(b)
	var cast:=[sender,other]
	while cast.size()<6 and not pool.is_empty():
		var next:=_nearest(s,cast.back(),pool,1,425. if cast.size()==2 else 275.)
		if next.is_empty():break
		cast.append(next[0])
		pool.erase(next[0])
	return cast if cast.size()>2 else []

static func _prepare(s,e:Dictionary) -> void:
	var center:=Vector2.ZERO
	e.turn={}
	e.radius=0.
	e.top=0.
	for b in e.cast:
		center+=Vector2(b.x,s._floor_y(b))
		e.radius=maxf(e.radius,b.size.x*.55+4.)
		e.top=maxf(e.top,s._top_edge(b)+8.)
	center/=e.cast.size()
	e.mid=center
	# Leave a little slack in the travel clock for bounded arrivals even
	# when two participants have started at opposite ends of a big display.
	e.speed=maxf(276.,Vector2(s._width,s._height).length()*.55)
	var lead=e.cast[0]
	match e.kind:
		"march":
			var right:float=s._right-e.radius
			if s.dock_block.has_area():right=minf(right,s.dock_block.position.x-e.radius-9.)
			e.circuit=Rect2(e.radius,e.top,maxf(2.,right-e.radius),maxf(0.,s._ground-e.top-4.))
			var rect:Rect2=e.circuit
			var x:=clampf(lead.x-rect.position.x,0.,rect.size.x)
			e.start=x if center.y<rect.get_center().y else 2.*rect.size.x+rect.size.y-x
			var gaps:=[0.]
			for i in range(1,e.cast.size()):
				var prev:Vector2=e.cast[i-1].size
				var size:Vector2=e.cast[i].size
				gaps.append(gaps.back()+.5*(maxf(prev.x,prev.y)+maxf(size.x,size.y))+9.)
			e.gaps=gaps
			e.scale=minf(1.,(rect.size.x+rect.size.y)*1.48/maxf(1.,gaps.back()+200.))
		"storm":
			e.mid.x=clampf(lead.x,144.,maxf(144.,s._right-144.))
			e.mid.y=clampf(s._floor_y(lead),minf(e.top+101.,s._ground),maxf(e.top,s._ground-72.))
			e.rx=minf(112.,s._right*.28)
			e.ry=minf(68.,s._ground*.16)
			e.phase=0.
		"miracle","photobomb":
			var row:Array=e.cast.duplicate()
			if e.kind=="photobomb":
				row.pop_back()
			else:
				# The gods flank the row. The one guest too heavy to fly
				# gets the middle spot directly underneath the brightest glow.
				row=([lead]+row.slice(2,row.size()-1)+[e.cast[1]])
				row.insert(ceili(row.size()*.5),e.cast.back())
			var marks:=[0.]
			for i in range(1,row.size()):
				marks.append(marks.back()+.5*(row[i-1].size.x+row[i].size.x)+15.)
			var span:float=marks.back()
			var margin:float=maxf(e.radius,62.) if e.kind=="photobomb" else e.radius
			var width:=minf(span,maxf(1.,s._right-2.*margin))
			var half:=width*.5+margin
			e.mid.x=clampf(center.x,half,maxf(half,s._right-half))
			e.mid.y=clampf(center.y,minf(s._ground,e.top+113.),s._ground)
			e.marks={}
			for i in row.size():e.marks[row[i]]=e.mid.x+(marks[i]/maxf(1.,span)-.5)*width
			if e.kind=="photobomb":
				e.from=e.marks[row[0]]-28.
				e.to=e.marks[row.back()]+28.
				s.social.front[e.cast.back()]=true
		"jailbreak":
			e.dir=1 if center.x<s._right*.5 else -1
			# Wait for the last jumper's wall impact. At a fixed time the
			# album would show a few tiny dots spread over a whole monitor.
			e.shot=2.63+.296*(e.cast.size()-1)+1.84*.69+.045
			var depth:=minf(53.,maxf(0.,s._ground-210.)/maxi(1,e.cast.size()-1))
			var span:float=depth*(e.cast.size()-1)
			var lower:float=minf(s._ground-span,e.top+157.)
			e.first=clampf(center.y-span*.5,lower,s._ground-span)
			e.depth=depth
			e.edge=e.radius+4.
			if s.dock_block.has_area():
				e.first=maxf(e.top,minf(e.first,s.dock_block.position.y-12.-span))
		"pileup":
			e.count=2
			e.d=1 if lead.x<e.cast[1].x else -1
			for i in 2:_rage(s,e,i)

# Move the real body through the existing geometry and mask pipeline. A
# bystander's shove temporarily takes over instead of fighting a scripted path.
static func _go(s,e:Dictionary,b,goal:Vector2,speed:float,dt:float) -> void:
	if b.motion>0.:return
	var prev:=Vector2(b.x,s._floor_y(b))
	s.social.move(s,b,goal.x,goal.y,speed,dt)
	if b.id in [2,6] or e.kind=="pileup":
		var delta:=Vector2(b.x,s._floor_y(b))-prev
		var angle:float=e.turn.get(b,0.)+b.direction*delta.length()/maxf(15.,b.size.y*.48)
		e.turn[b]=wrapf(angle,-PI,PI)

static func _perimeter(rect:Rect2,distance:float) -> Vector2:
	var w:=rect.size.x
	var h:=rect.size.y
	var p:=fposmod(distance,2.*(w+h))
	if p<w:return rect.position+Vector2(p,0.)
	if p<w+h:return rect.position+Vector2(w,p-w)
	if p<2.*w+h:return rect.end-Vector2(p-w-h,0.)
	return rect.position+Vector2(0.,2.*(w+h)-p)

static func _march(s,e:Dictionary,dt:float) -> void:
	var t:float=e.age
	for i in e.cast.size():
		var b=e.cast[i]
		var tail:bool=b==e.cast.back()
		var u:=maxf(0.,t-.12*i)
		if u<=0.:continue
		var progress:=smoothstep(1.45,6.95,u)
		var travel:=500.*progress
		if tail:travel-=230.*smoothstep(2.2,6.35,u)
		var offset:float=e.start+(travel-e.gaps[i])*e.scale
		var mark:=_perimeter(e.circuit,offset)
		_go(s,e,b,mark,e.speed if u<2. else (88. if tail else 214.),dt)
		if t>6.65 and not tail:b.direction=-1 if e.cast.back().x<b.x else 1
	if Duets._cue(e,"lag",5.25):
		s._say(e.cast.back(),"等等我…","Wait up…",1.85)

static func _phase(e:Dictionary,i:int) -> float:
	return e.phase+TAU*(i-1)/float(e.cast.size()-1)

static func _storm(s,e:Dictionary,dt:float) -> void:
	var t:float=e.age
	var cat=e.cast[0]
	if t<4.66:
		e.phase+=dt*7.9*smoothstep(.95,3.75,t)
		_go(s,e,cat,e.mid,e.speed,dt)
		for i in range(1,e.cast.size()):
			var bean=e.cast[i]
			var phase:=_phase(e,i)
			var radius:=1.02-.27*smoothstep(2.,4.25,t)+.35*smoothstep(4.25,4.66,t)
			var radial:=Vector2(e.rx*cos(phase),e.ry*sin(phase))*radius
			_go(s,e,bean,e.mid+radial,maxf(e.speed,1120.),dt)
			if radial.y>0.:s.social.front[bean]=true
			else:s.social.front.erase(bean)
		return
	if Duets._cue(e,"scatter",4.66):
		s._burst(cat.center,s.MINT,9)
		for i in range(1,e.cast.size()):
			var bean=e.cast[i]
			if bean.motion>0.:continue
			var ray:=Vector2.from_angle(_phase(e,i)+.42)
			bean.y=maxf(bean.y,bean.above)
			bean.angle=e.turn.get(bean,0.)
			bean.spin=13.*signf(ray.x)
			s.social.launch(s,bean,ray.x*559.,174.,ray.y*472.)

static func _line(s,e:Dictionary,dt:float) -> void:
	var t:float=e.age
	for b in e.cast:
		if not e.marks.has(b):continue
		_go(s,e,b,Vector2(e.marks[b],e.mid.y),e.speed,dt)
		if t>1.6:b.direction=1 if b.x<e.mid.x or (e.kind=="photobomb" and t>4.28) else -1
	if e.kind=="photobomb":
		var hopper=e.cast.back()
		var u:=smoothstep(2.78,3.94,t)
		var x:float=lerpf(e.from,e.to,u)
		_go(s,e,hopper,Vector2(x,e.mid.y+10.),maxf(e.speed,830.),dt)
		if t>4.15:hopper.direction=-1
		if Duets._cue(e,"ready",1.74):
			s._say(e.cast[0],"三、二、一…","Three, two…",1.32)
		if Duets._cue(e,"flash",3.32):
			s._burst(e.cast[0].center,s.PAPER,6)
		if Duets._cue(e,"miss",4.29):
			s._say(e.cast[0],"再来一张。","One more.",1.24)
	elif Duets._cue(e,"shimmer",3.45):
		s._burst(e.cast.back().center,s.MAPLE,5)

static func _leap(e:Dictionary,i:int) -> float:
	return (e.age-2.63-.296*i)/1.84

static func _breakout(s,e:Dictionary,dt:float) -> void:
	var length:float=s._right-2.*e.edge
	for i in e.cast.size():
		var b=e.cast[i]
		var u:=_leap(e,i)
		var z:=clampf(u,0.,1.)
		var tail:bool=b==e.cast.back()
		if tail:
			z=clampf(u/.69,0.,1.)-.74*clampf((u-.69)/.78,0.,1.)
			if u>=.69 and not e.has("bounce"):
				e.bounce=true
				s._burst(b.center,s.CORAL,7)
		var runway:=length if tail else length-minf(length*.13,36.*(e.cast.size()-1-i))
		var target:float=e.edge+(runway*z if e.dir>0 else length-runway*z)
		var lane:float=e.first+e.depth*i
		_go(s,e,b,Vector2(target,lane),e.speed if u<0. else maxf(e.speed,length),dt)
		if u>=-.16:b.direction=-e.dir if (tail and u>.69) or (not tail and u>1.12) else e.dir

static func _rage(s,e:Dictionary,i:int) -> void:
	var b=e.cast[i]
	b.mood.set_mode("angry",8.,false)
	if i>0:
		b.vy=135.
		s._hit_flash((b.center+e.cast[i-1].center)*.5)

static func _pileup(s,e:Dictionary,dt:float) -> void:
	if e.has("spill"):return
	if e.count<e.cast.size():
		var lead=e.cast[e.count-1]
		var next=e.cast[e.count]
		if s._alpha_contact(lead,next,1.).x>0.:
			_rage(s,e,e.count)
			e.count+=1
	# Once everyone is angry the queue curls around to chase its own
	# tail. Each body follows the same path at a phase lag, avoiding
	# a single unreadable stack when the group reverses direction.
	var count:int=e.count
	if count==e.cast.size() and not e.has("loop"):
		var last=e.cast.back()
		var radius:=minf(167.,s._right*.31)
		var depth:=clampf((s._ground-e.top)*.32,23.,128.)
		var cx:=clampf(e.mid.x,e.radius+radius,maxf(e.radius+radius,s._right-e.radius-radius))
		var cy:=clampf(e.mid.y,e.top+depth,maxf(e.top+depth,s._ground-depth))
		var center:=Vector2(cx,cy)
		e.loop=center
		e.track=Vector2(radius,depth)
		e.angle=((Vector2(last.x,s._floor_y(last))-center)/e.track).angle()
		e.start=e.age
	for i in count:
		var b=e.cast[i]
		var goal:Vector2
		if e.has("loop"):
			var phase:float=e.angle+e.d*(2.96*(e.age-e.start)-(count-1-i)*(TAU/count))
			var collapse:=1.-.72*smoothstep(5.06,5.51,e.age)
			goal=e.loop+e.track*Vector2.from_angle(phase)*collapse
		else:
			var other=e.cast[i+1]
			goal=Vector2(other.x,s._floor_y(other))
			if i+1<count:
				goal=goal.move_toward(Vector2(b.x,s._floor_y(b)),(b.size.x+other.size.x)*.51)
			else:
				goal.y+=maxf(0.,.5*(b.size.y-other.size.y))
		var speed:=615. if e.has("loop") else (458. if i==count-1 else 531.)
		_go(s,e,b,goal,speed,dt)
	if e.age>5.51 and not e.has("spill"):
		e.spill=true
		if e.has("loop"):s._hit_flash(e.loop)
		for i in count:
			var b=e.cast[i]
			var ray:=Vector2.from_angle(TAU*i/count) if not e.has("loop") else (Vector2(b.x,s._floor_y(b))-Vector2(e.loop)).normalized()
			s.social.launch(s,b,183.*ray.x,160.,158.*ray.y)

static func tick(s,e:Dictionary,dt:float) -> void:
	if not e.has("mid"):_prepare(s,e)
	match e.kind:
		"march":_march(s,e,dt)
		"storm":_storm(s,e,dt)
		"miracle","photobomb":_line(s,e,dt)
		"jailbreak":_breakout(s,e,dt)
		"pileup":_pileup(s,e,dt)

static func _lift(s,b,height:float) -> void:
	b.above=clampf(height,0.,maxf(0.,s._floor_y(b)-s._art_size(b).length()-3.))

static func _storm_pose(s,e:Dictionary,b,i:int) -> void:
	var t:float=e.age
	if t>4.93:return
	if i==0:
		var lift:=smoothstep(.92,1.48,t)*(1.-smoothstep(4.61,4.93,t))
		if lift>0. and s._poses.has("cat_turn"):
			var spin:=roundi(105.*pow(clampf((t-1.)/3.66,0.,1.),1.72))%10
			b.frame=s._poses.cat_turn[mini(spin,10-spin)]
			b.flip=(spin>5)!=(b.direction<0)
		b.squish.y=1.-.14*lift
		b.lean=0.
		_lift(s,b,lift*(58.+5.*sin(t*7.)))
	elif t<4.66:
		var phase:=_phase(e,i)
		var strength:=smoothstep(1.,1.88,t)
		b.zoom=1.+.12*strength*sin(phase)
		_lift(s,b,(70.+16.*sin(phase*2.))*strength)

static func _miracle_pose(s,e:Dictionary,b,i:int) -> void:
	var t:float=e.age
	var peak:=smoothstep(1.54,2.81,t)*(1.-smoothstep(4.46,5.72,t))
	if b==e.cast.back():
		var pull:=peak*(.35+.055*sin(t*23.))
		b.squish=Vector2(1./sqrt(1.+pull),1.+pull)
		b.lean=sin(t*29.)*.034*peak
		b.above=0.
		if t>2.94 and t<4.35:b.icon="?"
		return
	if i<2:
		_lift(s,b,18.+peak*(76.+5.*sin(t*3.5+i)))
		b.lean=(1. if i==0 else -1.)*.15*peak
		return
	_lift(s,b,peak*(99.+13.*sin(3.*t+i)))
	b.lean+=peak*.18*sin(t*2.4+i)
	if peak>.75:b.icon="star"

static func _leap_pose(s,e:Dictionary,b,i:int) -> void:
	var u:=_leap(e,i)
	var last:bool=b==e.cast.back()
	var flight:=u
	var rise:=minf(s._height*.35,217.)
	if last:
		if u<.69:flight=u/.69
		else:
			flight=(u-.69)/.78
			rise*=.68
	var z:=clampf(flight,0.,1.)
	var press:=smoothstep(-.28,-.05,u)*(1.-smoothstep(-.05,0.,u))
	if last:press*=1.6
	var land:=1.-smoothstep(0.,.12,absf(flight-1.))
	if last and absf(u-.69)<.075:
		# He hits the wall tail-first. Compress along X before reversing.
		var wall:=.42*(1.-smoothstep(0.,.075,absf(u-.69)))
		b.squish=Vector2(1.-wall,1.+wall*.74)
		b.icon="!"
	else:
		var squash:=.21*press+.31*land
		b.squish=Vector2(1.+squash,1.-squash)
		if not last and u>1.13 and u<1.75:b.icon="?"
	b.lean=sin(z*TAU)*-.27*b.direction
	if last and u>.69:b.lean+=TAU*z*e.dir
	_lift(s,b,rise*4.*z*(1.-z))

static func _group_photo(s,e:Dictionary,b,i:int) -> void:
	var t:float=e.age
	if b==e.cast.back():
		var u:=clampf((t-2.78)/1.16,0.,1.)
		var approach:=pow(sin(u*PI),4.)
		b.zoom=1.+2.95*approach
		b.lean=.22*sin(TAU*u)
		_lift(s,b,31.*4.*u*(1.-u))
		return
	if i==0:
		if t>1.32 and t<4.46:
			b.frame=s._poses.lower if t<1.54 or t>4.2 else s._poses.screen
			b.flip=true
			b.lean=.05+.07*sin(4.*t)
	elif t>1.56 and t<3.48:
		var face:String={9:"front_hen",3:"front_mouse",0:"front_frog"}.get(b.id,"")
		if s._poses.has(face):
			b.frame=s._poses[face]
			b.flip=false
		if b.id==1:b.frame=s._poses.mini_heart
		b.lean=.12*sin(i*4.)+.03*sin(t*11.)
	if t>3.68 and t<4.92 and i>0:b.icon="?"

static func pose(s,e:Dictionary,b) -> void:
	if not e.has("mid") or b.motion>0.:return
	var t:float=e.age
	var i:int=e.cast.find(b)
	if e.turn.has(b):
		b.lean=e.turn[b]*smoothstep(0.,.5,e.duration-t)
	match e.kind:
		"march":
			if b==e.cast.back():
				var strain:=.12*sin(10.*t)*smoothstep(.2,2.,t)
				b.squish=Vector2(1.-strain*.6,1.+strain)
			elif t>1.2 and t<6.85:
				b.above+=7.*absf(sin(t*8.4-.48*i))
		"storm":_storm_pose(s,e,b,i)
		"miracle":_miracle_pose(s,e,b,i)
		"jailbreak":_leap_pose(s,e,b,i)
		"pileup":
			if i>=e.count:b.icon="!"
		"photobomb":_group_photo(s,e,b,i)

static func _photobomb(s,e:Dictionary) -> void:
	if s._portrait:
		# The camera sees only the culprit's face, while the desktop still
		# shows the surprised group and the jumper's complete flight.
		var tex:Texture2D=s._tex[16]
		var src:=Rect2(Vector2.ZERO,tex.get_size()*Vector2(1.,.72))
		var dims:=src.size*(198./src.size.x)
		var center:Vector2=e.mid-Vector2(0.,62.)
		s.draw_texture_rect_region(tex,Rect2(center-dims*.5,dims),src,Color.MAGENTA)
		return
	var t:float=e.age
	if t<2.56 or t>3.65:return
	var spot:Vector2=e.cast[0].center+Vector2(24.,-8.)
	var flash:=smoothstep(3.27,3.34,t)*(1.-smoothstep(3.34,3.65,t))
	s.draw_circle(spot,2.2+16.*flash,Color(1.,.95,.72,.51*flash),true,-1.,true)
	s._star(spot,2.6+25.*flash,s.PAPER)

static func _halo(s,e:Dictionary) -> void:
	var t:float=e.age
	var strength:=smoothstep(1.4,2.83,t)*(1.-smoothstep(4.54,5.6,t))
	if strength<=0.:return
	for i in 2:
		var god=e.cast[i]
		var ring:Vector2=god.center-Vector2(0.,god.size.y*.51)
		s.draw_set_transform(ring,0.,Vector2(1.,.29))
		s.draw_arc(Vector2.ZERO,16.,0.,TAU,44,Color(1.,.77,.32,.72*strength),5.,true)
		s.draw_arc(Vector2.ZERO,16.,0.,TAU,44,Color(1.,1.,.87,strength),2.,true)
		s.draw_set_transform(Vector2.ZERO)
	for i in 19:
		var u:=fposmod(.276*t+i*.299,1.)
		var spot:=Vector2(lerpf(e.marks[e.cast[0]],e.marks[e.cast[1]],fposmod(i*.618,1.)),e.mid.y-183.*u)
		var radius:=sin(u*PI)*strength*4.
		s._star(spot,radius,s.MAPLE)
		s._star(spot,radius*.63,s.PAPER)

static func draw(s,e:Dictionary) -> void:
	if not e.has("mid"):return
	match e.kind:
		"photobomb":_photobomb(s,e)
		"miracle":_halo(s,e)
		"storm":
			var t:float=e.age
			if t<1.66 or t>4.67:return
			for i in range(1,e.cast.size()):
				var bean=e.cast[i]
				var phase:=_phase(e,i)
				var tangent:=Vector2(e.rx*sin(phase),-e.ry*cos(phase)).normalized()
				for j in 3:
					var pos:Vector2=bean.center+tangent*(bean.size.y*.65+j*7.)
					s._star(pos,(3.-.84*j)*smoothstep(1.66,3.,t),s.PAPER)
		"jailbreak":
			var last=e.cast.back()
			var z:=_leap(e,e.cast.size()-1)-.69
			if z>0. and z<.2:
				var spark:=Vector2(s._fit_x(last,0. if e.dir<0 else s._right),s._floor_y(last)-17.)
				s._star(spark,16.*(1.-z/.2),s.CORAL)
				s._star(spark,9.*(1.-z/.2),s.PAPER)
