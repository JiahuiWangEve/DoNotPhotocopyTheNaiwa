extends RefCounted

# Poses share a baseline. Only the two rolling shells have a square crop.
static func _crawl(time:float)->int:
	return 1+posmod(floori(time*14.),10)

static func _fold(u:float)->int:
	return [0,11,12,13,14][roundi(clampf(u,0.,1.)*4.)]

static func _ball(s,b,red:bool,angle:float):
	b.frame=s._poses.snail[20 if red else 19]
	b.zoom=.706
	b.lean=angle
	b.flip=false

static func natural(s,b,moving:bool):
	if s.social.active.has(b) or b in s._actors or b==s._held:return
	var t:float=s._clock+b.phase
	var frame:=0
	if s._quiet or b.sleep:
		frame=24
	elif b.mood.mode=="angry" and b.prop<0:
		var u:=minf(b.mood.elapsed,b.mood.remaining)
		if u>.16:
			_ball(s,b,true,b.roll+b.angle)
			return
		frame=21+clampi(int(u*18.),0,2)
	elif b.retreat>0.:
		frame=_fold(minf(b.retreat/.32,(1.05-b.retreat)/.13))
		if b.retreat>.59 and b.retreat<.91:frame=15
	elif moving:
		frame=_crawl(b.step*.21)
	elif fposmod(t,4.7)<.15:frame=24
	elif fposmod(t,6.7)<.19:frame=17
	else:frame=[0,26,27,28,29,28,27,26][floori(t*3.)%8]
	b.frame=s._poses.snail[frame]

static func setup(s,e:Dictionary):
	var a=e.cast[0]
	var home:=Vector2(a.x,s._floor_y(a))
	var d:float=e.dir
	# Long runs take the open side. Ordinary meetings stay near contact.
	if e.kind in ["race","waitup","lightspeed","rearend","parcel","castle"]:
		d=1. if a.x<s._right*.5 else -1.
	if e.kind=="belt":
		home=Vector2(s._prop_rect(e.prop_index).get_center().x,s._prop_floor(e.prop_index))
		d=1.
	else:
		var extent:=214. if e.kind in ["race","waitup","lightspeed","rearend"] else 130.
		var left:=65. if d>0. else extent
		var right:float=s._right-(extent if d>0. else 65.)
		home.x=clampf(home.x,left,right) if right>left else s._right*.5
		home.y=maxf(home.y,minf(s._ground,186.))
	e.home=home
	e.dir=int(d)
	e.origins=[]
	for pet in e.cast:
		e.origins.append(Vector2(pet.x,s._floor_y(pet)))
		pet.roll=0.
		pet.spin=0.
		pet.angle=0.
		pet.retreat=0.
	if e.kind=="race":s.social.front[a]=true
	if e.kind in ["tenant","knock","villa","wrongegg","parcel","castle","stolen"]:
		for b in e.cast.slice(1):s.social.front[b]=true

static func _window(t:float,start:float,end:float,blend:=.48)->float:
	return smoothstep(start,start+blend,t)*(1.-smoothstep(end-blend,end,t))

static func _jump(t:float,start:float,span:float)->float:
	return sin(PI*clampf((t-start)/span,0.,1.))

static func _knock(t:float)->float:
	return _jump(t,1.2,.32)+_jump(t,1.77,.32)+_jump(t,2.78,.52)

static func tick(s,e:Dictionary,dt:float):
	var t:float=e.age
	var a=e.cast[0]
	var ride:=_window(t,1.,e.duration-.32,.78)
	var roll:=smoothstep(1.42,3.17,t)
	var dash:=smoothstep(2.93,3.43,t)
	var go:=smoothstep(1.7,4.86,t)
	var ax:=0.
	var bx:=93.
	var face:int=e.dir
	var turn:=-face
	var cue:=""
	var en:=""
	var speaker:=0
	match e.kind:
		"race":
			ax=150.*smoothstep(.84,4.55,t)
			bx=54.+42.*smoothstep(.76,1.48,t)-91.*smoothstep(1.49,2.66,t)+39.*smoothstep(5.4,6.56,t)
			turn=face if t<5. else -face
			cue="我先走了";en="See you!"
		"waitup":
			bx=77.+95.*smoothstep(1.,1.91,t)-103.*smoothstep(3.54,4.36,t)
			ax=19.*go
			turn=face if t<2. else -face
			cue="稍等一下";en="Wait up!"
		"belt":
			ax=17.*smoothstep(.5,1.42,t)-58.*smoothstep(1.42,3.86,t)+41.*smoothstep(4.,5.27,t)
			cue="怎么还远了";en="Losing ground!"
		"tenant":
			bx=lerpf(86.,9.,ride)
			face=-face
			cue="包水电吗";en="Bills included?"
			speaker=1
		"knock":
			bx=76.-12.*_knock(t)
			face=-face
			cue="没人在家";en="Nobody home"
		"stolen":
			bx=91.-49.*smoothstep(.82,1.62,t)+103.*_window(t,1.82,5.8,1.16)+35.*smoothstep(5.43,6.25,t)
			face=-face
			cue="房子呢";en="My house?"
		"kin":
			bx=87.-18.*ride
			cue="亲戚？";en="Cousin?"
			if t>4. and t-dt<=4.:s._say(e.cast[1],"很稳定","Rock solid",1.)
		"villa":
			face=-face
			bx=lerpf(102.,16.,ride)
			cue="全款拿下";en="Paid in full"
		"wrongegg":
			bx=94.*(1.-ride)
			cue="它在看我";en="It sees me"
			speaker=1
		"peek":
			bx=83.
			cue="你也在看？";en="You too?"
			speaker=1
		"ping":
			bx=119.
			cue="服务器响应中";en="Responding..."
			speaker=1
			if t>5. and t-dt<=5.:s._say(a,"收到了","Got it",1.1)
		"lightspeed":
			ax=173.*dash
			bx=80.-80.*smoothstep(3.5,4.56,t)
			turn=face if dash>.5 else -face
			cue="光速";en="Zoom!"
		"castle","parcel":
			ax=78.*go
			bx=ax+lerpf(91.,-9.,ride)
			turn=face
			speaker=e.cast.size()-1
			cue="满员了" if e.kind=="castle" else "正在派送"
			en="Full house" if e.kind=="castle" else "On my way"
		"rearend":
			ax=138.*roll-70.*smoothstep(3.17,4.22,t)
			bx=86.+100.*smoothstep(.89,2.79,t)+31.*smoothstep(3.17,3.88,t)-57.*smoothstep(4.,5.35,t)
			turn=face if t<4. else -face
			cue="刹不住";en="Brakes?!"
	if t>=e.shot-.36 and t-dt<e.shot-.36:
		s._say(e.cast[speaker],cue,en,1.42)
	if e.kind=="rearend" and t>=3.17 and t-dt<3.17:s._burst(a.center+Vector2(e.dir*25.,0.),s.MAPLE,12)
	var meet:=smoothstep(0.,.85,t)
	for i in e.cast.size():
		var pet=e.cast[i]
		var offset:=ax if i==0 else bx
		if i>1:offset+=(i-1)*51.*(1.-ride)
		var target:Vector2=e.home+Vector2(e.dir*offset,0.)
		var at:Vector2=e.origins[i].lerp(target,meet)
		s.social.move(s,pet,at.x,at.y,10000.,dt)
		pet.direction=face if i==0 else turn

static func pose(s,e:Dictionary,b):
	var t:float=e.age
	var i:int=e.cast.find(b)
	var ride:=_window(t,1.,e.duration-.32,.78)
	var d:float=e.dir
	var f:=0
	var climb:=_jump(t,1.,.78)+_jump(t,e.duration-1.10,.78)
	b.zoom=1.
	b.above=b.y
	b.lean=0.
	b.sleep=false
	b.icon=""
	if b.id==19:
		if absf(b.vx)>1.:f=_crawl(t)
		match e.kind:
			"race":f=_crawl(t*1.4)
			"waitup":
				f=_fold(_window(t,1.83,2.51,.16)+_window(t,4.18,4.78,.17))
			"belt":
				f=_crawl(t*2.8)
				b.above=s._prop_rect(e.prop_index).size.x*.196*_window(t,0.,5.4,.48)+19.*_jump(t,3.88,1.2)
				b.lean=-.1+.065*sin(t*20.)
			"tenant":f=25 if ride>.42 else 0
			"knock":
				var h:=_knock(t)
				f=_fold(maxf(h,_window(t,2.93,4.75,.24)))
				b.squish=Vector2(1.-h*.08,1.+h*.07)
				if t>2.99 and t<4.18:
					_ball(s,b,false,.14*sin(29.*t))
					return
			"stolen":
				if t>1.62 and t<5.6:f=16
			"kin":
				if t>1.25 and t<4.6:
					_ball(s,b,false,PI*2.*smoothstep(1.25,2.93,t))
					b.squish=Vector2(1.+.1*sin(t*8.),1.-.1*sin(t*8.))
					return
			"villa":f=16 if ride>.57 else 0
			"wrongegg":
				if ride>.48:
					_ball(s,b,false,.12*sin(t*16.))
					return
				f=_fold(ride*2.)
			"peek":f=18 if t<3.8 else 0
			"ping":
				f=17 if fmod(t,.86)<.43 else 24
				if t>4.96:f=0
			"lightspeed":
				if t>2.65 and t<4.14:
					_ball(s,b,false,d*TAU*1.18*smoothstep(2.93,3.43,t))
					return
				f=_fold(_window(t,2.17,4.51,.38))
			"parcel","castle":f=_crawl(t*.72) if t>1.45 and t<4.88 else 0
			"rearend":
				if t>.91 and t<4.24:
					_ball(s,b,true,(b.x-e.home.x)/24.)
					b.above=(39. if i==0 else 18.)*_jump(t,3.17,.87)
					return
				f=_fold(_window(t,4.14,5.08,.21))
		b.frame=s._poses.snail[f]
		return
	match e.kind:
		"race":
			b.above=34.*_jump(t,.76,.72)+24.*_jump(t,5.18,.61)
			b.sleep=t>1.49 and t<5.18
			b.lean=d*.87*_window(t,1.47,5.26,.42)
			b.zoom=1.-.15*_window(t,1.47,5.26,.42)
			if t>5.19 and t<6.13:b.icon="!"
		"waitup":
			b.above=104.*(_jump(t,1.,.91)+_jump(t,3.54,.82))
			b.lean=d*TAU*(_window(t,1.,4.36,.85))
			if t>2. and t<3.55:b.icon="?"
		"tenant":
			b.zoom=1.-.69*ride
			b.above=17.*ride+36.*climb+ride*absf(sin(5.*t))*4.
			b.lean=.21*sin(6.*t)
		"knock":
			if t>1.1 and t<3.38:
				b.frame=s._poses.cat_swat
				b.flip=d>0.
				b.lean=-d*.19*_knock(t)
			b.above=23.*_jump(t,3.3,.54)
		"stolen":
			if t>1.12 and t<5.78:
				b.frame=s._poses.chomp
				b.flip=d>0.
			b.above=6.*absf(sin(t*12.))*ride
		"kin":
			b.squish=Vector2(1.+.14*sin(t*8.)*ride,1.-.14*sin(t*8.)*ride)
		"villa":
			b.above=12.*ride+68.*climb
			b.zoom=1.-.25*ride
			b.lean=d*.1*sin(t*7.)*ride
		"wrongegg":
			if ride>.5:b.frame=s._poses.nest
			b.above=40.*ride+52.*climb
			b.zoom=1.-.18*ride
			b.lean=.09*sin(t*10.)*ride
		"peek":
			if t<4.95:b.frame=s._poses.screen if t<2.84 else s._poses.glance
			b.lean=-d*.095*ride
		"ping":
			b.above=11.+9.*sin(t*3.)
			b.lean=d*.13*sin(t*5.)
		"lightspeed":
			b.above=20.+16.*sin(t*3.)
			b.lean=d*.36*_jump(t,3.,.92)
			b.icon="star"
		"parcel":
			b.frame=s._poses.mini_air if climb>.05 else s._poses.mini_heart
			b.zoom=1.-.26*ride
			b.above=53.*ride+36.*climb+2.*sin(t*7.)
		"castle":
			var height:=50.
			for j in range(1,i):height+=minf(35.,e.cast[j].size.y*.64)*.92
			b.zoom=lerpf(1.,minf(.64,35./b.size.y),ride)
			b.above=height*ride+16.*climb+2.*sin(t*6.+i)
			b.lean=.12*sin(t*4.+i)

static func draw(s,e:Dictionary):
	var a=e.cast[0]
	var t:float=e.age
	var d:float=e.dir
	match e.kind:
		"stolen":
			if t<=1.62 or t>=5.6:return
			var dog=e.cast[1]
			var u:=_window(t,1.62,5.6,.46)
			var point:Vector2=(a.center+Vector2(9.*d,6.)).lerp(dog.center+Vector2(-d*dog.box.size.x*.40,10.),u)
			var r:=25.-11.*u
			s.draw_texture_rect(s._poses.snail[19],Rect2(point-Vector2.ONE*r,Vector2.ONE*r*2.),false)
		"lightspeed","rearend":
			if (t>2.91 and t<3.55 if e.kind=="lightspeed" else t>1.62 and t<3.2):
				for j in 5:
					var p:Vector2=a.center+Vector2(-d*25.,(j-2)*7.)
					s.draw_line(p,p-Vector2(d*(12.+absf(sin(t*14.+j))*30.),0.),Color("ffbc52"),2.,true)
		"knock":
			if _knock(t)>.6:
				s._star(a.center+Vector2(d*24.,-3.),8.,s.MAPLE)
		"ping":
			if t<4.98:
				for j in 3:
					var p:Vector2=a.center.lerp(e.cast[1].center,.39+.11*j)
					s.draw_circle(p,2.+1.3*sin(t*6.-j*1.8),Color("619593"),true,-1.,true)
		"race":
			var p:Vector2=e.home+Vector2(95.*d,0.)
			s.draw_line(p,p-Vector2(0.,53.),Color("927556"),1.6,true)
			for i in 4:
				for j in 2:
					s.draw_rect(Rect2(p.x+4.*i,p.y-53.+4.*j,4.,4.),Color("fcf7de") if (i+j)%2==0 else Color("5a5447"))
