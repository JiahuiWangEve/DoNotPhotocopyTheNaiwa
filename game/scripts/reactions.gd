extends RefCounted
const Duets=preload("res://scripts/duets.gd")

static func _face(e:Dictionary) -> void:
	e.cast[0].direction=e.dir
	e.cast[1].direction=-e.dir

static func _laugh(s,b) -> void:
	b.mood.set_mode("happy",12.)
	b.vy=109.
	if b.id in [0,5]:s._sync_joy_laugh(b)

static func tick(s,e:Dictionary,dt:float) -> void:
	var a=e.cast[0]
	var t:float=e.age
	if e.kind=="caught":return
	if e.kind=="glance":
		for i in range(1,e.cast.size()):
			var guest=e.cast[i]
			if t>=.16+i*.108:guest.direction=1 if guest.x<a.x else -1
		return
	var b=e.cast[1]
	if not e.has("home"):
		e.home=(a.x+b.x)*.5
		e.lane=maxf(maxf(s._top_edge(a),s._top_edge(b)),(s._floor_y(a)+s._floor_y(b))*.5)
		e.gap=(a.size.x+b.size.x)*.5
		if e.kind=="purify":
			# Reserve enough time to reach even the far side of a large desktop.
			e.travel=clampf(s._gap(a,b)/400.,.75,3.8)
			e.shot+=e.travel-.75
			e.duration+=e.travel-.75
			e.heal=s._rng.randf()<(.52 if b.trait_id==s.Temper.Trait.HOTHEADED else .79)
			b.mood.remaining=maxf(b.mood.remaining,e.duration+.2)
	match e.kind:
		"stare":
			if t<.86:Duets._pair(s,e,e.gap+37.,190.,dt)
			if t>.28:a.direction=e.dir
			if t>.65:b.direction=-e.dir
			if Duets._cue(e,"laugh",3.63):
				for pet in e.cast:_laugh(s,pet)
		"crack":
			if t<.8:Duets._pair(s,e,e.gap+24.,184.,dt)
			_face(e)
			if Duets._cue(e,"crack",2.33):_laugh(s,a)
		"duel":
			if t<2.4:
				var gap:float=e.gap+13.+81.*smoothstep(.88,1.9,t)-(96.+e.gap*.12)*smoothstep(2.16,2.4,t)
				Duets._pair(s,e,gap,526. if t>=2.14 else 180.,dt)
			_face(e)
			if Duets._cue(e,"flare",.54):
				for pet in e.cast:pet.mood.set_mode("angry",8.,false)
			if Duets._cue(e,"hit",2.4) and s._gap(a,b)<e.gap+18.:
				s._burst((a.center+b.center)*.5,s.CORAL,10)
				s.social.launch(s,a,-e.dir*383.,206.)
				s.social.launch(s,b,e.dir*383.,206.)
		"purify":
			var u:float=t-e.travel
			if u<.1:
				var dist:float=e.gap+16.
				var goal:float=s._fit_x(a,b.x-e.dir*dist)
				if absf(goal-b.x)<dist*.78:
					s.social.move(s,b,goal+e.dir*dist,s._floor_y(b),120.,dt)
				s.social.move(s,a,goal,s._floor_y(b),maxf(192.,s._gap(a,b)/maxf(.1,-u)),dt)
			_face(e)
			if Duets._cue(e,"resolve",e.travel+1.98):
				var nearby:bool=s._gap(a,b)<e.gap+50.
				if nearby:
					b.mood.set_mode("calm" if e.heal else "angry", -1.,false)
				if nearby and e.heal:
					s._burst(b.center,s.MAPLE,6)
					b.vy=105.
					s._say(a,"消消气","Take it easy",1.6)
				else:
					if nearby:
						s.social.launch(s,a,-e.dir*195.,112.)
						if s.social._until.get("reverse",0.)<=s._clock and s._rng.randf()<.25:
							e.reverse_due=t+.85
					s._say(a,"劝不动","No luck",1.6)
	if e.kind in ["crack","stare"]:
		for pet in e.cast:
			if pet.id in [0,5] and (pet.mood.mode=="happy" or pet.joy_laugh):s._sync_joy_laugh(pet)

static func pose(s,e:Dictionary,b) -> void:
	var i:int=e.cast.find(b)
	var d:int=e.dir if i==0 else -e.dir
	var t:float=e.age
	match e.kind:
		"stare":
			var turn:=clampf((t-(.18+.37*i))/.21,0.,1.)
			b.squish.x=1.-.36*sin(turn*PI)
			b.lean=d*(.086*smoothstep(.81,1.78,t)-.14*smoothstep(3.21,3.60,t))
			if t>1.06 and t<3.25:
				b.zoom=1.
				b.above=0.
		"caught":
			b.flip=b.direction>0
			if t<.40:b.frame=s._poses.glance
			elif t<.62:b.frame=s._poses.lower
			else:
				b.frame=s._tex[0]
				b.lid=.93*smoothstep(.67,1.02,t)*(1.-smoothstep(2.25,2.74,t))
			b.lean=b.direction*(-.16*sin(PI*minf(1.,t/.42))+.092*smoothstep(.49,.88,t))
		"glance":
			var u:=t-(.16+i*.108 if i else 0.)
			if u<0.:return
			b.lean=b.direction*(-.065-.106*sin(PI*minf(u/.26,1.)))*(1.-smoothstep(2.55,2.93,u))
			b.zoom=1.
			b.squish.x=1.-.22*sin(PI*minf(1.,u/.25))
			if b.id==0:
				b.flip=b.direction>0
				if u<2.55:b.frame=s._poses.glance if i==0 and u<.56 else s._poses.front_frog
				elif i==0 and u<2.92:b.frame=s._poses.lower
			if .14<u and u<2.73:
				match b.id:
					11:b.frame=s._poses.cat_turn[0]
					9:b.frame=s._poses.front_hen
					3:b.frame=s._poses.front_mouse
		"duel":
			if t<2.4:
				b.lean+=d*(-.28*smoothstep(.88,2.01,t)+.62*smoothstep(2.14,2.39,t))
				b.squish.y-=.19*sin(PI*smoothstep(1.36,2.37,t))
			elif t<3.14:b.lean-=d*.55*(1.-smoothstep(2.4,3.14,t))
		"crack":
			if i==0 and t<2.33:
				var tremble:=sin(t*31.)*smoothstep(.7,2.2,t)
				b.lean+=d*(-.24*smoothstep(.6,1.1,t)+.12*tremble)
				b.squish.y+=.05*tremble
		"purify":
			var u:float=t-e.get("travel",.75)
			var amount:=smoothstep(-.25,.28,u)*(1.-smoothstep(1.83,2.41,u))
			if i==0:
				b.above=minf(s._floor_y(b)-b.size.y-3.,b.above+18.*amount)
				b.lean+=d*.22*amount
			elif amount>0.:
				b.lean+=sin(u*27.)*.13*amount
				b.squish.y-=amount*.08
				b.tint=Color.WHITE.lerp(Color(1.,.39,.32),(.5+.5*cos(u*11.))*amount)

static func draw(s,e:Dictionary) -> void:
	if e.kind!="purify":return
	var u:float=e.age-e.get("travel",.75)
	if u<0. or u>2.05:return
	var a=e.cast[0]
	var b=e.cast[1]
	if s._gap(a,b)>e.gap+57.:return
	for i in 5:
		var f:=clampf((u-i*.31)/.8,0.,1.)
		if f<=0. or f>=1.:continue
		var pos:Vector2=a.center.lerp(b.center,f)-Vector2(0.,sin(f*PI)*(36.+i*3.))
		s.draw_circle(pos,8.*sin(f*PI),Color(1.,.81,.29,.22),true,-1.,true)
		s._star(pos,4.5*sin(f*PI),s.PAPER)
