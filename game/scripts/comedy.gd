extends RefCounted
## Small visual gags. Positions belong to actual buddies, so the album, input
## masks and contact solver all see the same pose as the desktop.
const Duets = preload("res://scripts/duets.gd")


static func _window(t:float, a:float, b:float, c:float, d:float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))


static func _arc(u:float) -> float:
	return maxf(0.,4.*u*(1.-u))


static func _setup(s,e:Dictionary) -> void:
	var a=e.cast[0]
	var b=e.cast[1]
	var margin:=minf(s._right*.5,178. if e.kind=="shell" else 158.)
	e.home=clampf((a.x+b.x)*.5,margin,s._right-margin)
	e.lane=minf(s._ground,maxf(183.,(s._floor_y(a)+s._floor_y(b))*.5))
	e.gap=(a.size.x+b.size.x)*.5
	match e.kind:
		"wings","shadow","ear":s.social.front[a]=true
		"shell":s.social.front[b]=true
		"coffee","liquid":
			var slot:int=e.get("prop_index",-1)
			if slot<0 or slot>=s._prop_boxes.size():return
			var r:Rect2=s._prop_rect(slot)
			e.cabinet=r
			e.lane=s._prop_floor(slot)
			e.home=r.get_center().x
			e.dir=1 if e.home<=s._right*.5 else -1
			e.side=r.size.x
			e.prop_art=s._props[s._furniture[slot]]


static func _furniture_marks(s,e:Dictionary,dt:float) -> void:
	var t:float=e.age
	var x:float=e.home
	var side:float=e.side
	var d:int=e.dir
	if e.kind=="coffee":
		var bean=e.cast[0]
		var frog=e.cast[1]
		# The real nozzle and cup in the 448-pixel artwork are both left of centre.
		var spout:=x-side*.026
		var come:=smoothstep(.86,1.33,t)
		var peek:=_window(t,1.76,2.30,3.17,3.86)
		var leave:=smoothstep(4.49,5.24,t)
		var near:=spout+d*side*.044*peek
		var away:=x-d*side*.62
		var arrive:=lerpf(away,spout,come)
		var dest:=lerpf(arrive if t<1.33 else near,away,leave)
		Duets._walk(s,bean,dest,e.lane,336.,dt)
		Duets._walk(s,frog,x+d*(side*.30+frog.size.x*.5+3.),e.lane,316.,dt)
		frog.direction=-d
		bean.direction=d
		if Duets._cue(e,"brew",1.35):s._burst(Vector2(spout,e.cabinet.position.y+side*.51),s.MAPLE,3)
		return
	var hop:=smoothstep(3.25,4.48,t)
	var end1:float=x-d*side*.65
	var end2:float=x+d*side*.65
	# At a screen edge, both cats jump out on the open side in succession.
	if end1<e.cast[0].size.x*.5+2. or end1>s._right-e.cast[0].size.x*.5-2.:
		end1=end2
		end2+=d*(e.gap+9.)
	for i in 2:
		var cat=e.cast[i]
		var to_box:=smoothstep(.59+i*.82,1.14+i*.82,t)
		var finish:=end1 if i==0 else end2
		var packed:float=x+d*side*(i-.5)*.242*smoothstep(1.37,1.98,t)
		var goal:=lerpf(lerpf(finish,packed,to_box),finish,hop)
		Duets._walk(s,cat,goal,e.lane,365.,dt)
		cat.direction=1 if x>=finish else -1
	if Duets._cue(e,"pop",3.32):s._burst(e.cabinet.get_center(),s.MAPLE,8)


static func _ear_marks(s,e:Dictionary,dt:float) -> void:
	var a=e.cast[0]
	var b=e.cast[1]
	var leg:float=e.age if e.age<2.93 else e.age-2.35
	var side:int=e.dir if e.age<2.93 else -e.dir
	e.pass_t=leg
	e.pass_dir=side
	# Roll up into one ear, traverse the crown, drop out the far end.
	var x:=side*(72.-32.*smoothstep(.64,1.14,leg)-80.*smoothstep(1.15,2.2,leg)-32.*smoothstep(2.2,2.82,leg))
	Duets._walk(s,a,e.home,e.lane,272.,dt)
	Duets._walk(s,b,e.home+x,e.lane,274.,dt)
	a.direction=side if leg<1.56 else -side
	b.direction=-side
	if Duets._cue(e,"pop",2.35) or Duets._cue(e,"return",4.70):
		s._burst(b.center,s.MINT,4)


static func _shell_marks(s,e:Dictionary,dt:float) -> void:
	var gold=e.cast[0]
	var mouse=e.cast[1]
	var dog=e.cast[2]
	var d:int=e.dir
	var t:float=e.age
	var meet:=smoothstep(.53,1.19,t)
	var escape:=_window(t,1.58,3.13,4.94,5.78)
	var chase:=_window(t,3.59,4.78,5.08,5.93)
	var retreat:=smoothstep(5.4,6.,t)
	# The mouse keeps clutching a hollow shell. The dog runs straight
	# past this convincing decoy to the unwrapped filling.
	var gold_x:float=e.home-d*86.*escape
	var mouse_x:float=e.home+d*(e.gap+4.-28.*meet*(1.-retreat))
	var dog_x:float=e.home+d*(134.-146.*chase)
	Duets._walk(s,gold,gold_x,e.lane,199.,dt)
	Duets._walk(s,mouse,mouse_x,e.lane,323.,dt)
	Duets._walk(s,dog,dog_x,e.lane,404.,dt)
	gold.direction=-d
	mouse.direction=-d
	dog.direction=d if t>5.1 else -d
	if Duets._cue(e,"shine",1.54):s._burst(gold.center,s.MAPLE,5)
	if Duets._cue(e,"bark",3.54):dog.vy=156.
	if Duets._cue(e,"alarm",4.89):
		gold.squeeze_speed=1.9
		mouse.vy=105.


static func tick(s,e:Dictionary,dt:float) -> void:
	if not e.has("lane"):_setup(s,e)
	var a=e.cast[0]
	var b=e.cast[1]
	var d:int=e.dir
	var t:float=e.age
	match e.kind:
		"liquid","coffee":
			if e.has("cabinet"):_furniture_marks(s,e,dt)
		"ear":_ear_marks(s,e,dt)
		"shell":_shell_marks(s,e,dt)
		"mute":
			Duets._pair(s,e,e.gap+13.-13.*_window(t,1.97,2.47,4.37,5.),238.,dt)
			a.direction=d
			b.direction=-d
			if Duets._cue(e,"call",.67):s._say(b,"喔——！","Cock-a-doodle-doo!",1.43)
			if Duets._cue(e,"quiet",2.69):s._say(b,"唔。","Mmph.",1.22)
		"wings":
			# Line up directly behind the frog before flapping.
			var spread:=_window(t,.37,1.06,2.18,3.36)
			var fly:=_window(t,2.21,3.28,3.39,4.75)
			Duets._walk(s,a,e.home-d*e.gap*.49,e.lane,283.,dt)
			Duets._walk(s,b,e.home+d*(e.gap*(.56-spread*1.05)+38.*fly),e.lane,279.,dt)
			a.direction=d
			b.direction=-d
			if Duets._cue(e,"takeoff",2.21):s._burst(Vector2(a.x,e.lane-5.),s.PAPER,6)
		"shadow":
			var pounce:=_window(t,1.24,1.60,2.99,3.24)
			var snap:=_window(t,2.99,3.25,3.52,4.38)
			var gap:=lerpf(e.gap+13.,a.size.y*.238,pounce)
			Duets._pair(s,e,lerpf(gap,6.,snap),341.,dt)
			a.direction=d
			b.direction=-d
			if Duets._cue(e,"pinned",1.61):s._burst(Vector2(b.x,e.lane-7.),s.MAPLE,4)
			if Duets._cue(e,"snap",3.22):s._burst(a.center,s.PAPER,7)
		"forgery":
			Duets._pair(s,e,e.gap+18.,222.,dt)
			a.direction=d
			b.direction=-d if t<.65 or t>=2.89 else d
			if Duets._cue(e,"caught",3.69):
				a.squeeze_speed=1.78
				s._burst(a.center,s.MAPLE,4)

static func _cat_pose(s,e:Dictionary,b) -> void:
	var i:int=e.cast.find(b)
	var t:float=e.age
	var enter:=t-.82*i
	var arc:=clampf((enter-.59)/.60,0.,1.)
	var settle:=smoothstep(.91,1.29,enter)
	var pack:=smoothstep(1.39,2.04,t)
	var press:=_window(t,2.52,3.18,3.22,3.37)
	var release:=clampf((t-3.23)/1.26,0.,1.)
	var exit:=smoothstep(3.31,4.47,t)
	var side:float=e.side
	var cube:=smoothstep(.05,.34,release)
	var ratio:float=side/b.size.y
	var box_size:float=lerpf(.49,.238,pack)*ratio
	b.zoom=lerpf(lerpf(1.,box_size,settle),minf(1.,.55*ratio),cube)
	b.zoom=lerpf(b.zoom,1.,smoothstep(4.58,5.88,t))
	var show:=_window(t,2.28,2.60,4.84,5.6)
	if show>.01 and s._poses.has("cube_cat"):
		b.frame=s._poses.cube_cat
	var drag:=sin((t-2.32)*27.)*_window(t,2.32,2.65,3.17,3.32)
	var land:=_window(t,4.38,4.49,4.51,4.72)
	b.squish=Vector2(1.+land*.1,1.-land*.18-press*.35)
	b.lean=(i*2.-1.)*(.19*_arc(arc)+.085*drag-.19*_arc(release))
	# Leave just the ears above the lip during the final coil, then
	# spring out together and retain both square silhouettes on landing.
	var lip:float=e.lane-e.cabinet.position.y-e.side*(241./448.)
	var inside:float=lip-(.42+.17*press)*b.size.y*b.zoom
	var height:float=_arc(arc)*side*.63+inside*settle*(1.-exit)+_arc(release)*side*.72
	b.above=clampf(height,0.,maxf(0.,s._floor_y(b)-s._art_size(b).y-4.))


static func _coffee_pose(s,e:Dictionary,b) -> void:
	var t:float=e.age
	if b==e.cast[1]:
		b.lean+=e.dir*(.09*_window(t,1.13,1.47,1.59,1.76)-.15*_window(t,2.,2.43,3.20,3.69))
		if t>=2.14 and t<=3.04:b.icon="?"
		return
	var come:=smoothstep(.84,1.33,t)
	var gone:=smoothstep(4.48,5.17,t)
	var spout:float=e.lane-e.cabinet.position.y-e.side*.497
	var cup:float=spout-e.side*.060
	var drop:=_window(t,1.33,1.68,3.86,4.34)
	var hiding:=_window(t,.64,1.14,1.34,1.70)+_window(t,3.91,4.29,4.53,4.92)
	var lift:=lerpf(spout,cup,drop)*come*(1.-gone)
	var bob:=_arc((t-1.68)/.28)+.4*_arc((t-1.96)/.18)
	b.zoom=lerpf(1.,e.side*.22/b.size.y,come*(1.-gone))*(1.-.96*hiding)
	b.squish.y=1.-.25*_window(t,1.59,1.67,1.7,1.84)
	b.above=maxf(0.,lift+5.*bob)
	b.lean=e.dir*(_window(t,1.81,2.25,3.22,3.83)*.38+.16*sin(t*37.)*_window(t,3.46,3.71,4.08,4.26))
	if t>2.32 and t<3.31:b.icon="!"


static func _rabbit_pose(s,e:Dictionary,b) -> void:
	var t:float=e.age
	var bunny=e.cast[0]
	if b==bunny:
		if s._poses.has("bunny_base"):
			b.frame=s._poses.bunny_base
			b.flip=false
		if e.kind=="ear":
			var leg:float=e.pass_t
			b.lean=e.pass_dir*(.18*_window(leg,.56,1.17,1.29,1.68)-.23*_window(leg,1.68,2.18,2.37,2.93))
			b.squish.y-=.065*_window(leg,1.18,1.63,1.76,2.14)
		else:
			b.lean=e.dir*(-.16*_window(t,.73,.97,2.,2.33)+.11*_window(t,2.32,2.73,4.41,4.92))
		return
	if e.kind=="mute":
		b.squish.y=1.+.11*_window(t,.46,.72,1.97,2.42)-.083*_window(t,2.46,2.72,4.48,4.75)
		b.lean=e.dir*(.1*_window(t,.45,.68,1.93,2.33)+sin(37.*t)*.042*_window(t,2.54,2.78,3.88,4.5))
		return
	var u:float=e.pass_t
	var under:=_window(u,.86,1.28,2.08,2.53)
	var rise:=_window(u,.62,1.13,2.29,2.85)
	var top:=_arc((u-1.06)/1.25)
	b.zoom=1.-.60*under
	b.above=minf((rise*.59+top*.32)*bunny.size.y,maxf(0.,s._floor_y(b)-b.size.y*b.zoom-4.))
	b.lean=e.pass_dir*(-TAU*smoothstep(.61,1.04,u)-TAU*smoothstep(2.29,2.87,u))


static func _wing_pose(s,e:Dictionary,b) -> void:
	var t:float=e.age
	var coil:=_window(t,1.67,2.13,2.18,2.33)
	if b==e.cast[0]:
		if t>.54 and t<1.77 and s._poses.has("front_frog"):
			b.frame=s._poses.front_frog
		elif t>1.77 and t<3.82 and s._poses.has("seated"):
			b.frame=s._poses.seated
			b.flip=e.dir>0
			b.zoom=.82-.08*coil
			b.above=maxf(0.,18.*_arc((t-2.17)/.45))
		if t>=3.98 and t<4.97:b.icon="?"
		return
	var flap:=_window(t,.63,1.12,3.95,4.65)
	var flight:=_window(t,2.20,2.84,3.08,4.45)
	if flap>0.:
		b.frame=s._poses.get("hen_flap",s._poses.get("front_hen",s._tex[9]))
		b.flip=false
	b.zoom=1.-.18*flap
	b.squish.y+=flap*(.08*sin(27.*t)-.22*coil)
	b.lean+=e.dir*.11*flight
	var room:float=maxf(0.,s._floor_y(b)-s._art_size(b).y-9.)
	b.above=minf(room,flight*(93.+5.*sin(27.*t)))


static func _shadow_pose(s,e:Dictionary,b) -> void:
	var t:float=e.age
	var grab:=_window(t,1.28,1.59,2.98,3.23)
	var hug:=_window(t,2.96,3.24,3.51,4.17)
	if b==e.cast[0]:
		if grab>0.01 and s._poses.has("cat_swat"):
			b.frame=s._poses.cat_swat
			b.flip=e.dir<0
		b.lean=e.dir*(1.17*grab+.13*hug)
		b.zoom=1.-.079*grab
		b.squish.y-=.17*_window(t,1.,1.22,1.26,1.50)+.24*hug
		b.above=14.*_arc((t-1.22)/.38)
		return
	var pull:=_window(t,.56,2.88,2.95,3.27)
	var straining:=_window(t,1.67,1.99,2.89,3.15)
	b.zoom=1.-.12*straining
	b.squish.y+=.06*sin(t*35.)*straining
	b.lean=e.dir*(.16*pull+.067*sin(t*36.)*straining-.38*hug)
	var flight:float=lerpf(b.above,86.+6.*sin(26.*t),pull)
	b.above=clampf(flight*(1.-hug)+8.*hug,0.,maxf(0.,s._floor_y(b)-s._art_size(b).y-4.))
	if t>2.07 and t<2.81:b.icon="!"


static func pose(s,e:Dictionary,b) -> void:
	if b.motion>0. or not e.has("lane"):return
	var t:float=e.age
	match e.kind:
		"ear","mute":_rabbit_pose(s,e,b)
		"liquid":
			if e.has("cabinet"):_cat_pose(s,e,b)
		"coffee":
			if e.has("cabinet"):_coffee_pose(s,e,b)
		"wings":_wing_pose(s,e,b)
		"shadow":_shadow_pose(s,e,b)
		"forgery":
			if b==e.cast[0]:
				var grow:=_window(t,.83,2.25,3.68,4.13)
				var slump:=_window(t,3.98,4.16,4.18,4.47)
				if t>=1.57 and t<3.96:
					b.frame=s._poses.get("poo_frog",s._tex[0])
					b.flip=e.dir>0
				b.zoom=lerpf(1.,e.cast[1].size.y/b.size.y,grow)
				b.squish.y-=.22*slump
				b.lean+=e.dir*.077*sin(t*14.)*grow*(1.-grow)
			elif t>2.98 and t<3.91:
				b.icon="?"
		"shell":
			if b==e.cast[0] and t>1.52 and t<5.72:
				b.frame=s._tex[7]
				b.zoom=1.-.16*_window(t,1.5,1.9,5.17,5.57)
				b.squish.y+=.08*sin(13.*t)
			elif b==e.cast[1] and t>.71 and t<5.3:
				b.frame=s._poses.get("mouse_bite",s._tex[3])
				b.flip=e.dir>0
				b.lean=-e.dir*.12
				if t>3.51:b.icon="?"
			elif b==e.cast[2]:
				b.lean+=e.dir*.18*_window(t,2.47,3.03,3.29,3.72)
				if t>=2.62 and t<3.63:b.icon="!"

# Two soft, tapered ears follow the head at the roots. The second pair of
# control points can fold them over the ears or wrap the rooster's bill.
static func _ribbon(s,from:Vector2,first:Vector2,last:Vector2,to:Vector2,h:float) -> void:
	var path:=PackedVector2Array()
	var colors:=PackedColorArray()
	for layer in 4:
		path.clear()
		colors.clear()
		var thickness:float=h*[.096,.085,.066,.040][layer]
		var ivory:Color=[Color("c3aaa4"),Color("decbca"),Color("eee0df"),Color("f7edeb")][layer]
		var pink:Color=[Color("bd767d"),Color("dd8b99"),Color("eb9daa"),Color("f3afb7")][layer]
		for i in 21:
			var u:=i/20.
			path.append(from.bezier_interpolate(first,last,to,u)-Vector2(0,layer*h*.004))
			colors.append(ivory.lerp(pink,smoothstep(.62,.81,u)))
		s.draw_polyline_colors(path,colors,thickness,true)
		s.draw_circle(path[0],thickness*.50,ivory,true,-1.,true)
		s.draw_circle(path[-1],thickness*.60,pink,true,-1.,true)


static func _ears(s,e:Dictionary) -> void:
	var rabbit=e.cast[0]
	var other=e.cast[1]
	if not s._poses.has("bunny_base") or rabbit.frame!=s._poses.bunny_base:return
	var t:float=e.age
	var d:int=e.dir
	var h:float=s._art_size(rabbit).y
	var hold:=_window(t,.71,1.08,2.08,2.44) if e.kind=="mute" else 0.
	var shush:=_window(t,2.27,2.66,4.36,4.88) if e.kind=="mute" and s._gap(rabbit,other)<e.gap+55. else 0.
	for sign_dir in [-1.,1.]:
		var side:float=d*sign_dir
		var origin:Vector2=rabbit.center+Vector2(side*.165,-.403).rotated(rabbit.lean)*h
		var end:Vector2=rabbit.center+Vector2(side*.341,-.193+sin(t*4.+sign_dir)*.023).rotated(rabbit.lean)*h
		end=end.lerp(origin+Vector2(side*.04,.12)*h,hold)
		var a:=origin+Vector2(side*.093,.05-hold*.139)*h
		var b:=end+Vector2(side*lerpf(-.075,.123,hold),-.09)*h
		if shush>0.:
			var bill:Vector2=other.center+(s._art_size(other)*Vector2(-d*.289,-.202)).rotated(other.lean)
			var cross:=Vector2(d*.053,sign_dir*.037)*h
			var over:bool=sign_dir<0.
			end=end.lerp(bill+cross,shush)
			a=a.lerp(origin+Vector2(.15*d,-.36 if over else .31)*h,shush)
			b=b.lerp(bill+Vector2(-d*.18,-.14 if over else .19)*h,shush)
		_ribbon(s,origin,a,b,end,h)
	if e.kind=="ear":
		var leg:float=e.pass_t
		var bulge:=_window(leg,1.13,1.35,2.04,2.21)
		if bulge>0.:
			var lump:Vector2=other.center+Vector2.DOWN*bulge*3.
			for j in 6:
				var u:=j/5.
				s.draw_circle(lump-Vector2(.9,2.4)*u,bulge*(11.-6.*u),Color("cdb9ac").lerp(Color("fff3de"),u),true,-1.,true)


static func _furniture_draw(s,e:Dictionary) -> void:
	var t:float=e.age
	var r:Rect2=e.cabinet
	var image:Texture2D=e.prop_art
	if e.kind=="liquid":
		if t<.76 or t>3.61:return
		# Draw the existing front flap over only the portion that the
		# cats occupy. The outer, approaching cat stays in front.
		var portion:=Rect2(.166,241./448.,.672,.42)
		var dst:=Rect2(r.position+portion.position*r.size,portion.size*r.size)
		var uv:=Rect2(portion.position*image.get_size(),portion.size*image.get_size())
		s.draw_texture_rect_region(image,dst,uv)
		return
	# The bean waits inside the machine. Redraw only the cup and spout.
	if t<.82 or t>5.1:return
	var covered:bool=t<1.35 or t>4.26
	var portion:=Rect2(.34,.39,.285,.42) if covered else Rect2(.354,.572,.238,.2)
	var dst:=Rect2(r.position+portion.position*r.size,portion.size*r.size)
	var uv:=Rect2(portion.position*image.get_size(),portion.size*image.get_size())
	s.draw_texture_rect_region(image,dst,uv)


static func _shadow_line(s,e:Dictionary) -> void:
	var t:float=e.age
	if t<1.58 or t>=3.26:return
	var cat=e.cast[0]
	var angel=e.cast[1]
	if s._gap(cat,angel)>76.:return
	var pin:=Vector2(angel.center.x,s._floor_y(angel)-3.)
	var foot:=Vector2(angel.center.x,angel.box.end.y)
	# Show the taut connection only in the gap. The cat is in front of
	# the shadow, so a dark strand must never cross the face.
	var top:=Vector2(pin.x,cat.box.position.y+cat.box.size.y*.14)
	var reach:=smoothstep(1.58,1.91,t)*(1.-smoothstep(3.,3.24,t))
	if top.y>foot.y:
		for i in 3:
			var middle:=top.lerp(foot,.5)+Vector2(sin(t*42.)*2.,0.)
			s.draw_polyline(PackedVector2Array([top,middle,foot]),Color(.45,.32,.18,reach*.14),8.-3.*i,true)
	s._star(pin,reach*(5.+sin(t*27.)),s.MAPLE)


static func _shell_draw(s,e:Dictionary) -> void:
	var t:float=e.age
	if t<1.52 or t>=5.72:return
	var gold=e.cast[0]
	var mouse=e.cast[1]
	var anchor:Vector2=mouse.center+Vector2(-e.dir*mouse.size.x*.51,mouse.size.y*.079)
	var size:Vector2=gold.size*(1.-.23*_window(t,1.55,2.,5.19,5.68))
	var amount:=_window(t,1.52,1.65,5.29,5.71)
	var center:Vector2=gold.center.lerp(anchor,amount)
	s.draw_texture_rect(s._tex[17],Rect2(center-size*.5,size),false,Color.MAGENTA)
	for i in 3:
		var shine:=sin(t*5.+i*2.)*3.+3.1
		s._star(center+size*Vector2([-.33,.27,.44][i],[-.12,-.29,.28][i]),shine,s.PAPER)


static func draw(s,e:Dictionary) -> void:
	match e.kind:
		"ear","mute":_ears(s,e)
		"liquid","coffee":
			if e.has("cabinet"):_furniture_draw(s,e)
		"shell":_shell_draw(s,e)
		"shadow":_shadow_line(s,e)
