extends "res://tests/social_test.gd"
## The full deepmilk thinking cycle outlasts the base test runner's eight
## seconds. Run to the real end, then repeat with an interruption mid-gag.
const ENTRIES:=[
	["reverse",14,0],["belly",0,5],["belly",0,5,6],["dad",9,2,0],
	["swallow",7,5],["catch",18,16],["blackout",14,9],
	["think",18,6,6,6],["missing",18,6,6],["context",18,9],
	["distill",18,0],["overload",18,18,18],["stop",18,11]
]

func _check_pose(kind:String,pets:Array):
	var a=pets[0]
	var b=pets[1]
	match kind:
		"reverse":
			_check(a.mood.mode=="angry" and b.mood.mode=="calm" and b.message=="消消气","reversed roles")
		"belly":
			_check(a.laugh_time>0. and b.laugh_time>0.,"both laugh")
			if pets.size()>2:_check(pets[2].above>5.,"bean between both bellies")
		"dad":
			_check(pets[2].zoom>1.06 and a.icon=="!" and s.social.hidden.has(b),"adult under hen")
		"swallow":_check(s.social.hidden.has(b) and b.alpha==null and is_equal_approx(a.zoom,1.23),"dog inside")
		"catch":
			_check(a.squish.y<.3 and s._gap(a,b)<12. and a.message.begins_with("我会稳稳") and a.message_time<=0.,"whale caught hopper without obscuring it")
		"blackout":_check(a.frame==s._tex[0] and a.above<1.,"lights out")
		"think":
			for bean in pets.slice(1):_check(bean.above>a.size.y,"three jumping dots")
		"missing":_check(a.message=="缺少参数" and a.message_time>0.,"stopped thinking")
		"context":_check(a.above<3.,"chatter pushing whale down")
		"distill":_check(b.frame==s._tex[1] and b.zoom<.71 and b.id==0,"miniaturized adult")
		"overload":
			for whale in pets:_check(cos(whale.lean)<-.9 and whale.above>6.,"overloaded whale")
		"stop":_check(a.mood.mode=="lazy" and a.message=="已停止思考","cat put whale to sleep")

# Optional GPU pass checks the same transient stage used by the album.
func _portrait(kind:String,pets:Array):
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	s._photo_cast=pets
	var view:SubViewport=s.photo_frame(kind)
	s._photo_cast=[]
	_check(view!=null,kind+" empty shot")
	if not view:return
	root.add_child(view)
	await RenderingServer.frame_post_draw
	var img:=view.get_texture().get_image()
	view.queue_free()
	var rect:=img.get_used_rect()
	_check(rect.has_area() and Rect2i(Vector2i.ZERO,img.get_size()).encloses(rect.grow(3)),kind+" cropped photograph")
	img=img.get_region(rect.grow(6).intersection(Rect2i(Vector2i.ZERO,img.get_size())))
	_check(img.save_png(folder.path_join("%s%d.png"%[kind,pets.size()]))==OK,"write "+kind)

func _exercise(entry:Array,roam:bool,interrupt:bool):
	var kind:String=entry[0]
	var pets:=_arrange(entry.slice(1),roam)
	s.social._scan=1000.
	for i in pets.size():
		var b=pets[i]
		b.x=363.+(i-(pets.size()-1)*.5)*(82. if roam else -82.)
		b.previous_x=b.x
		b.target=b.x
		if kind=="reverse" and i==1:b.mood.set_mode("angry",12.,false)
		if kind=="blackout" and i==1:b.mood.set_mode("lazy",12.,false)
		if kind=="catch" and i==0:b.mood.set_mode("happy",12.,false)
		if kind=="belly" and i<2:
			b.mood.set_mode("happy",14.,false)
			s._sync_joy_laugh(b)
		s._pose(b)
	var ok:bool=s.social.begin(s,kind,pets.duplicate(),true)
	_check(ok,kind+" not registered")
	if not ok:return
	var e:Dictionary=s.social.events[0]
	var shot:=false
	var jump_started:=false
	var traveled:=false
	var initial:float=pets[1].x
	for frame in 515:
		_step()
		for i in range(s._puffs.size()-1,-1,-1):
			var puff=s._puffs[i]
			puff.t-=DT
			if puff.t<=0.:s._puffs.remove_at(i)
			else:
				puff.v.y+=238.*DT
				puff.p+=puff.v*DT
		for b in pets:
			_check(b.center.is_finite() and b.box.is_finite() and b.x>=0. and b.x<=s._right,kind+" bad coordinates")
		if kind=="catch" and pets[1].above>1. and not jump_started:
			jump_started=true
			traveled=absf(pets[1].x-initial)>.1
		if kind=="think" and e.age>10.86 and e.age<11.0:
			_check(pets[0].message=="不知道","long thought finished")
		if interrupt and e.age>=e.shot*.68:
			s.social.cancel(s,pets[0])
			break
		if not shot and e.snapped:
			shot=true
			_check_pose(kind,pets)
			if not roam and "--portraits" in OS.get_cmdline_user_args():await _portrait(kind,pets)
		if s.social.events.is_empty():break
	_step()
	_check(s.social.events.is_empty() and s.social.active.is_empty(),kind+" still active")
	_check(s.social.hidden.is_empty() and s.social.front.is_empty(),kind+" stale layers")
	if not interrupt and kind=="catch":_check(jump_started and traveled,"takeoff has a horizontal component")
	for b in pets:
		_check(b.collider.has_area() and b.alpha!=null and b.zoom>.83 and b.zoom<1.15,kind+" missing body or size not reset")
	_check(rewards.size()==(0 if interrupt else 1),kind+" wrong reward count")
	if not interrupt and rewards.size()==1:
		_check(rewards[0].ids==entry.slice(1) and rewards[0].kind==kind,kind+" album actors")

func _corner_swallow(fps:int,substeps:int,crowded:bool):
	# The folded corner is 864 × 200, regardless of desktop pixel scale.
	var pets:=_arrange([7,5,6,1,13,0,16,9,2,11] if crowded else [7,5])
	s.social._scan=1000.
	for i in pets.size():
		var b=pets[i]
		b.x=75.+i*79. if crowded else 326.+i*95.
		b.previous_x=b.x
		b.target=b.x
		s._pose(b)
	var pile=pets[0]
	var pup=pets[1]
	_check(s.social.start(s,pile,pup,true),"drop pile onto dog")
	if s.social.events.is_empty():return
	var e:Dictionary=s.social.events[0]
	_check(e.kind=="swallow","correct drop direction")
	var peak:=0.
	var max_height:=0.
	var at_bite:=0.
	var at_rest:=0.
	var emerging:=0.
	var passed_on_return:=false
	var dt:=1./fps
	for frame in range(6*fps):
		s._clock+=dt
		s._update_moods(dt)
		var steps:int=maxi(substeps,s._contact_steps(dt))
		for j in steps:
			s._simulate(dt/steps,dt/steps)
			peak=maxf(peak,pile.zoom)
			max_height=maxf(max_height,pile.collider.size.y)
			if e.age<1.85+dt*.5:at_bite=pile.zoom
			if e.age<3.14+dt*.5:at_rest=pile.zoom
			if e.age<4.31+dt*.5:emerging=pup.zoom
			if e.age>4.55 and e.age<4.65:
				passed_on_return=true
				_check(s._passing(pile,pup) and s._passing(pup,pile),"returning dog must stay clear of the pile until the scene ends")
			if pile.zoom>2. and crowded:break
		if pile.zoom>2. and crowded:break
		if s.social.events.is_empty():break
	print("SWALLOW ",fps,"fps x",substeps," crowd=",crowded," peak=",peak," bite=",at_bite," hold=",at_rest," height=",max_height)
	_check(peak<=1.381 and at_bite>1.37 and absf(at_rest-1.23)<.001,"swelling depends only on animation time")
	_check(max_height<pile.size.y*1.6,"swallow bounds stay local")
	_check(emerging>.46 and emerging<.66,"dog regains size gradually during launch")
	_check(passed_on_return and pup.impact_count==0 and pile.impact_count==0,"swallow and return without an extra collision")
	_check(rewards.size()==1 and rewards[0].kind=="swallow","one swallow should produce one encounter")
	_check(s.social.events.is_empty() and s.social.hidden.is_empty() and pup.collider.has_area() and absf(pile.zoom-1.)<.06,"returned to normal")

func _run():
	s=load("res://scripts/stage.gd").new()
	root.add_child(s)
	s.set_process(false)
	var atlas=load("res://scripts/atlas.gd").new()
	atlas.setup()
	s.expressions=atlas.expressions
	s.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	s.silent=true
	s.encounter.connect(_on_encounter)
	await process_frame
	_corner_swallow(30,1,false)
	_corner_swallow(60,1,false)
	_corner_swallow(144,1,false)
	_corner_swallow(60,4,true)
	for entry in ENTRIES:
		for roam in [false,true]:
			await _exercise(entry,roam,false)
			await _exercise(entry,roam,true)
	print("SEQUELS: ",ENTRIES.size()*2," performances, ",ENTRIES.size()*2," interruptions, failures: ",failures)
	quit(1 if failures else 0)
