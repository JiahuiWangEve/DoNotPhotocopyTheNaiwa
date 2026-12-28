extends RefCounted
## The meal is another live pet. Hide its sprite and hit mask only while
## inside the eater, then let the normal gravity and rebound solver take over.
static func _at(e:Dictionary,key:String,t:float) -> bool:
	if e.has(key) or e.age<t:return false
	e[key]=true
	return true

static func _place(s,e:Dictionary,offset:float,gap:float,speed:float,dt:float) -> void:
	var a=e.cast[0]
	var b=e.cast[1]
	var x1:float=s._fit_x(a,e.mid-e.dir*offset)
	var x2:float=s._fit_x(b,x1+e.dir*gap)
	x1=s._fit_x(a,x2-e.dir*gap)
	s.social.move(s,a,x1,e.lane,speed,dt)
	s.social.move(s,b,x2,e.lane,speed,dt)
	a.direction=e.dir
	b.direction=-e.dir

static func _expel(s,e:Dictionary,dir:int,speed:float,up:float,lift:float) -> void:
	var item=e.cast[1]
	s.social.hidden.erase(item)
	item.y=clampf(lift,0.,s._floor_y(item)-item.size.y-4.)
	s.social.launch(s,item,dir*speed,up)
	item.spin=dir*(12. if item.id==2 else 3.)
	item.direction=dir
	s._burst(Vector2(item.x,s._floor_y(item)-item.y-12.),s.MAPLE,7)

static func tick(s,e:Dictionary,dt:float) -> void:
	var a=e.cast[0]
	var b=e.cast[1]
	var t:float=e.age
	var d:int=e.dir
	if not e.has("mid"):
		var edge:=minf(s._right*.5,132. if e.kind=="buffet" else 100.)
		e.mid=clampf((a.x+b.x)*.5,edge,s._right-edge)
		e.lane=maxf((s._floor_y(a)+s._floor_y(b))*.5,maxf(s._top_edge(a),s._top_edge(b)))
		e.gap=(a.size.x+b.size.x)*.5
	match e.kind:
		"buffet":
			if t<1.83:
				var run:=smoothstep(.84,1.83,t)
				for i in [0,2]:
					var dog=e.cast[i]
					var sign_x:=d if i==0 else -d
					s.social.move(s,dog,e.mid-sign_x*(112.-52.*run),e.lane,226.,dt)
					dog.direction=sign_x
				s.social.move(s,b,e.mid,e.lane,142.,dt)
			elif _at(e,"bounce",1.83):
				s.social.launch(s,a,-d*303.,223.)
				s.social.launch(s,e.cast[2],d*303.,223.)
				b.squeeze_speed=2.3
				s._burst(b.center,s.MAPLE,9)
				s._say(b,"很稳定。","Very stable.",1.52)
		"snack","gold":
			var bite:=smoothstep(1.53,2.42,t)
			if t<2.42 and not e.has("clank"):
				var gap:=lerpf(e.gap+4.,a.size.y*.38,bite)
				_place(s,e,e.gap*.5-10.*bite,gap,200.,dt)
			if e.kind=="gold":
				if _at(e,"clank",1.76):
					s.social.launch(s,a,-d*392.,282.)
					a.spin=-d*4.
					b.squeeze_speed=1.06
					s._burst(b.center,s.MAPLE,11)
				if _at(e,"tooth",2.45):
					s._say(a,"牙。","My tooth.",1.1)
					a.mood.set_mode("angry",9.,false)
			else:
				if _at(e,"eat",2.42):s.social.hidden[b]=true
				if t>=2.42 and t<3.6:
					s.social.move(s,b,a.x-d*a.size.x*.43,s._floor_y(a),230.,dt)
					if _at(e,"burp",2.95):s._say(a,"嗝。","Burp.",.87)
				if _at(e,"pop",3.6):
					_expel(s,e,-d,332.,211.,23.)
					a.vy=99.
				if _at(e,"steady",4.12):s._say(b,"很稳定。","Very stable.",1.12)
		"gulp":
			if t<2.17:
				var bite:=smoothstep(1.04,2.17,t)
				_place(s,e,e.gap*.49,lerpf(e.gap+9.,a.size.y*.17,bite),212.,dt)
			if _at(e,"eat",2.17):s.social.hidden[b]=true
			if t>=2.17 and t<3.39:s.social.move(s,b,a.x+d*a.size.y*.16,s._floor_y(a),150.,dt)
			if _at(e,"pop",3.39):
				_expel(s,e,d,421.,192.,a.size.y*.77)
				s.social.launch(s,a,-d*74.,104.)
		"nest":
			if t<3.22:
				var peek:=smoothstep(2.10,2.71,t)
				if b.id==16:peek*=1.-.48*smoothstep(2.75,3.19,t)
				var gap:=lerpf(e.gap+9.,0.,smoothstep(.44,1.13,t))+54.*peek
				_place(s,e,0.,gap,201.,dt)
			if _at(e,"escape",3.22):
				if b.id==16:
					var room:=maxf(0.,s._floor_y(b)-b.size.y-6.)
					_expel(s,e,d,581.,minf(395.,sqrt(1360.*room)),0.)
					b.spin=d*14.
				elif b.id==6:
					_expel(s,e,d,514.,39.,0.)
					b.spin=d*22.
				else:_expel(s,e,d,362.,116.,0.)
				s.social.front.erase(a)
				a.vy=255. if b.id==16 else 156.
			if _at(e,"confused",3.64):
				match b.id:
					6:s._say(a,"怎么是豆？","A bean?",1.1)
					16:s._say(a,"蛋飞了！","It flew!",1.1)
					_:s._say(a,"蛋呢？","My egg?",1.1)

static func _dog(s,e:Dictionary,b) -> void:
	var t:float=e.age
	b.flip=b.direction<0
	if t<.28:return
	if t<1.43:
		b.frame=s._poses.sniff
		b.lean=.064*b.direction*sin((t-.28)*TAU/ .575)
		b.above=3.*(1.+cos((t-.28)*TAU/.575))
		if t>1.09 and e.kind=="snack":b.icon="?"
	elif t<2.42 and not e.has("clank") and not e.has("bounce"):
		b.frame=s._poses.chomp
		b.lean=0.
		b.zoom=.96+.045*sin((t-1.43)*PI)
	elif e.kind=="snack" and t<3.89:
		b.frame=s._poses.full
		b.zoom=1.+.09*sin(PI*clampf((t-2.42)/1.18,0.,1.))
		b.lean=.05*b.direction*sin(t*13.)
	elif e.kind=="gold" and t<2.36:b.icon="!"

static func pose(s,e:Dictionary,b) -> void:
	var t:float=e.age
	var a=e.cast[0]
	if b.id==5:
		_dog(s,e,b)
		return
	match e.kind:
		"snack":
			var u:=smoothstep(1.53,2.42,t)
			if t<3.6:
				b.zoom=1.-.94*u
				b.above=u*22.
				b.lean=e.dir*.43*u
			elif t<3.91:b.zoom=.12+.88*smoothstep(3.6,3.91,t)
		"buffet":
			if t<1.85:b.zoom=1.-.38*smoothstep(1.12,1.85,t)
		"gulp":
			if b==a:
				if (.85<t and t<2.17) or (3.24<t and t<3.77):
					b.frame=s._poses.gulp
					b.flip=e.dir<0
					b.lean=-.07*e.dir
				elif t>=2.17 and t<=3.24:
					var gulp:=sin(PI*(t-2.17)/1.07)
					b.squish.x+=.39*gulp
					b.squish.y-=.10*gulp
					b.lean+=e.dir*.06*sin(t*31.)
			elif t<3.39:
				var u:=smoothstep(1.04,2.17,t)
				b.zoom=1.-.92*u
				b.above=minf(s._floor_y(b)-b.size.y*b.zoom-4.,a.size.y*(u*.72+.46*sin(PI*u)))
				b.lean=-e.dir*u*TAU
			elif t<3.74:b.zoom=.10+.90*smoothstep(3.39,3.74,t)
		"nest":
			if b==a:
				if t>=.43 and t<1.17:b.above=minf(s._floor_y(a)-a.size.y-4.,sin(PI*(t-.43)/.74)*76.)
				if t>=1.12 and t<3.22:
					b.frame=s._poses.nest
					b.flip=e.dir<0
					b.zoom=.72+.018*sin(t*6.)
					b.sleep=true
			elif t<3.22:
				var cover:=smoothstep(.74,1.13,t)
				b.zoom=lerpf(1.,minf(1.,42./b.size.y),cover)
				if b.id==6:b.lean+=e.dir*TAU*smoothstep(2.1,2.8,t)
				if b.id==16:
					var press:=.35*smoothstep(2.84,3.19,t)
					b.squish=Vector2(1.+press,1.-press)
				if t>2.47:b.icon="!"
