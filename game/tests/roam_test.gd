extends SceneTree

# No interaction with the real desktop. Use the live helper only in the
# explicitly requested, isolated Windows test in roam_native_test.gd.
const Game=preload("res://scripts/main.gd")
var failures:=0
var checks:=0

func _init():
	_run.call_deferred()

func check(ok:bool, why:String):
	checks+=1
	if not ok:
		printerr("Roam failed: ",why)
		failures+=1

func _place(s,b,p:Vector2):
	b.x=p.x
	b.previous_x=p.x
	b.target=p.x
	b.floor_y=p.y
	b.goal_y=p.y
	b.wait=60.
	s._pose(b)

func _advance(s):
	const DT:=1./60.
	s._clock+=DT
	s._update_moods(DT)
	var steps:int=s._contact_steps(DT)
	for part in steps:s._simulate(DT/steps,DT/steps)

func _check_vertical(s,target_id:int,x:float,y:float):
	s._clock=0.
	s.sync_cast([0,target_id],[])
	var angry=s._buddies[0]
	var other=s._buddies[1]
	_place(s,angry,Vector2(x,y))
	_place(s,other,Vector2(x,y+450.))
	s.set_mood(0,"angry")
	var rolled:=false
	for frame in 360:
		_advance(s)
		if angry.impact_count>0:break
		rolled=rolled or cos(angry.lean)<0.
	check(rolled,"angry frog visibly rolls towards %d on a vertical approach"%target_id)
	check(other.impact_count>0 and other.drift_y>0.,"vertical pursuit strikes %d downwards"%target_id)
	s.sync_cast([],[])

func _check_pursuit(s):
	s._rng.seed=182
	_check_vertical(s,0,450.,250.)
	# A narrow first contact with the smaller bean still carries
	# downward momentum, even when the horizontal overlap is smaller.
	s._rng.seed=186
	_check_vertical(s,6,600.,265.)

	# Already heading left. The closest pet in X is much farther away in Y.
	s.sync_cast([9,9,9],[])
	var angry=s._buddies[0]
	var other=s._buddies[1]
	var far=s._buddies[2]
	_place(s,angry,Vector2(580,260))
	_place(s,other,Vector2(880,510))
	_place(s,far,Vector2(555,840))
	angry.target=80.
	angry.vx=-66.
	s.set_mood(0,"angry")
	for frame in 360:
		if frame==15:other.target=1100.
		_advance(s)
		if angry.impact_count>0:break
	check(angry.x>580. and angry.floor_y>260.,"anger redirects a walk diagonally across the desktop")
	check(other.impact_count>0 and far.impact_count==0,"nearest moving pet in two dimensions is hit first")

	# As soon as the nearest candidate starts a visit it can be passed through.
	s.sync_cast([],[])
	s.set_furniture_layout({"8":[.3,.54]})
	s.sync_cast([9,9,9],[8])
	angry=s._buddies[0]
	var guest=s._buddies[1]
	other=s._buddies[2]
	s._walk_to_prop(guest,0)
	var spot:=Vector2(guest.target,guest.goal_y)
	_place(s,guest,spot)
	_place(s,angry,spot+Vector2(180,0))
	_place(s,other,spot+Vector2(400,-240))
	_advance(s)
	check(guest.use_time>0.,"nearest pet started its visit")
	guest.use_time=10.
	s.set_mood(0,"angry")
	for frame in 360:
		_advance(s)
		if angry.impact_count>0:break
	check(guest.impact_count==0 and other.impact_count>0,"pursuit skips a closer furniture visitor")
	s.sync_cast([],[])
	s.set_furniture_layout({})

func _run():
	if "--verify" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var icons:=Game._icon_rects("-1890 -90 96 96\n0 0 50 50\ninvalid\n-900 0 -1 10\n",Rect2i(-1920,-120,1920,1080),Vector2i(1280,720))
	check(icons==[Rect2(20,20,64,64)],"negative monitor offsets, zoom, filter other monitors")
	var g=Game.new()
	g.set_meta("external_test",true)
	root.add_child(g)
	g.cfg.mute=true
	var s=g.stage
	s.set_process(false)
	g._goto(6)
	g._activate("space1")
	g._step("limit-")
	var saved:int=g.cfg.limit
	g._activate("space0")
	g._step("limit+")
	check(g.cfg.limit==saved+2,"independent strip limit")
	g._activate("space3")
	check(g.cfg.limit==10 and s._roam,"roam limit")
	g._fold()
	g.set_process(false)
	s.configure(1440,900,"zh",false,false,0,0.,true)
	s.sync_cast([9],[])
	var b=s._buddies[0]
	b.x=250.
	b.target=250.
	b.floor_y=250.
	b.goal_y=650.
	for frame in 30:s._simulate(1./30.,1./30.)
	check(b.floor_y>290. and absf(b.x-250.)<.1,"vertical travel")
	check(absf(b.box.end.y-b.floor_y)<16.,"feet follow plane")
	var foot:float=b.floor_y
	b.goal_y=foot
	s._tap_jump(b)
	for frame in 4:s._simulate(1./30.,1./30.)
	check(b.y>0 and b.floor_y==foot,"hop independent of walking depth")
	s._held=b
	s._offset=Vector2.ZERO
	s._dragging=true
	s._drag_to(Vector2(575,560))
	s._thrown=Vector2.ZERO
	s._release(Vector2(575,560))
	check(absf(b.floor_y-560.)<.01 and b.x==575.,"release anywhere")
	b.motion=0.
	b.y=0.
	b.vy=0.
	b.target=900.
	s.roam_icons.assign([Rect2(650.,560.-b.size.y*.48-22.,44.,44.)])
	var bounced:=false
	for frame in 120:
		s._simulate(1./60.,1./60.)
		if b.icon_grace>0.:
			bounced=b.vx<0. and b.vy>0. and b.x<650.
			break
	check(bounced,"hit the visible side and bounce")
	s._held=b
	s._dragging=true
	s._offset=Vector2.ZERO
	var icon:Vector2=s.roam_icons[0].get_center()
	s._drag_to(icon+Vector2(0.,b.size.y*.48))
	s._thrown=Vector2.ZERO
	s._release(icon)
	check(b.vy>0. and Vector2(b.vx,b.drift_y).length()>150.,"release in the center of a shortcut with no throw")
	s.roam_icons.clear()
	s.sync_cast([2,2],[])
	for i in 2:
		var egg=s._buddies[i]
		egg.x=500.
		egg.target=500.
		egg.floor_y=300.+i*130.
		egg.goal_y=430.-i*130.
		s._pose(egg)
	for frame in 50:
		s._simulate(1./60.,1./60.)
		if s._buddies[0].impact_count>0:break
	check(s._buddies[0].drift_y<0 and s._buddies[1].drift_y>0,"vertical contact transfers momentum")
	check(absf(s._buddies[0].x-s._buddies[1].x)<5.,"head-on contact does not jump sideways")
	_check_pursuit(s)
	s.sync_cast([0,9,5,1,2,16,6,7,11,17],[7,7,6,6,5,8,2,11])
	s._rng.seed=180
	var span:=Vector2(INF,-INF)
	for frame in 1800:
		s._clock+=1./30.
		s._update_moods(1./30.)
		s._simulate(1./30.,1./30.)
		for actor in s._buddies:
			span.x=minf(span.x,actor.floor_y)
			span.y=maxf(span.y,actor.floor_y)
			check(actor.box.position.is_finite() and actor.floor_y>=s._top_edge(actor)-.1 and actor.floor_y<=s._ground+.1,"pet remains on screen")
	check(span.y-span.x>540.,"uses most of screen height")
	g._activate("space1")
	check(g.cfg.limit==saved and not s._roam,"back to corner")
	for actor in s._buddies:check(actor.floor_y==s._ground,"back on common ground")
	print("Roam checks: ",checks,", failures: ",failures)
	quit(1 if failures else 0)
