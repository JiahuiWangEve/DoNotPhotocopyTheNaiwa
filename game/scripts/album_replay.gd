extends Node2D
## A silent, input-free copy of the stage for a single album performance.
## The owner supplies the paper background and disposes of this node on close.
signal finished

const Stage = preload("res://scripts/stage.gd")
const WINDOW := Vector2(596,164)
const FLOOR_SHOWS := ["march","storm","miracle","jailbreak","pileup","photobomb"]
# Minimum field heights in stage units. Frame the entire beat ahead of time:
# sudden dialogue, a costume change or a launch should not pump the zoom.
const HEADROOM := {
	"snack":132., "gold":156., "gulp":186., "nest":156., "hunt":126., "twins":94.,
	"carry":186., "spring":185., "gild":152., "oracle":181., "crow":148.,
	"parade":150., "buffet":117., "chain":178., "swat":127., "slap":112.,
	"fake":146., "toilet":156., "rain":154., "lift":172., "charge":166.,
	"loading":142., "stare":125., "online":135., "fountain":218., "nursery":151.,
	"loaf":149., "bounce":168., "duel":158., "purify":172., "giggles":132.,
	"mute":147., "wings":184., "liquid":182., "shadow":185.,
	"forgery":123., "shell":110., "coffee":140., "reverse":156., "belly":155.,
	"dad":150., "swallow":159., "catch":148., "context":182., "think":161.,
	"missing":139., "overload":140., "stop":142., "photobomb":166.,
	"miracle":219., "storm":202., "march":207., "pileup":213.,
	"poweroff":179., "brake":129., "pluck":180., "fetch":167., "flop":146., "cursor":119.
}

var s
var _setup
var _clip:Control
var _frame_size:=WINDOW
var _running:=false
var _kind:=""
var _center:=Vector2.ZERO
var _zoom:=0.

## Logical dimensions of the photo area. The parent supplies the panel zoom.
## Reframe immediately on resize without restarting a performance or changing
## its stage coordinates, physics, or clock.
func resize_frame(size:Vector2) -> void:
	if not size.is_finite() or size.x<=0. or size.y<=0. or _frame_size.is_equal_approx(size):return
	_frame_size=size
	if _clip:_clip.size=size
	if _running:
		_zoom=0.
		_frame_cast(0.)

func play(live,kind:String,ids:Array,ending:String="") -> bool:
	_setup=load("res://scripts/replay_setup.gd")
	if not _setup or not _setup.supported(kind,ids):return false
	return _play(live,kind,ids,ending,-1)

func play_story(live,index:int,ids:Array) -> bool:
	if index<0 or index>=Stage.ACTS.size() or ids.is_empty() or ids.size()>Stage.MAX_ROAM_CAST:return false
	for id in ids:
		if not (id is int or id is float) or int(id)!=id:return false
	return _play(live,"skit",ids,"",index)

func _play(live,kind:String,ids:Array,ending:String,story:int) -> bool:
	if not is_instance_valid(live):return false
	var actors:=ids.duplicate()
	if kind=="flop" and actors.size()==1:actors.append(9)
	for id in actors:
		if int(id)<0 or int(id)>=live._tex.size() or not live._tex[int(id)]:return false
	var prop:int={"liquid":6,"coffee":11,"belt":2}.get(kind,-1)
	if prop>=0 and (prop>=live._props.size() or not live._props[prop]):return false
	_running=false
	set_process(false)
	if not _clip:
		_clip=Control.new()
		_clip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_clip.size=_frame_size
		_clip.clip_contents=true
		add_child(_clip)
	if is_instance_valid(s):s.free()
	s=Stage.new()
	_clip.add_child(s)
	s.process_mode=Node.PROCESS_MODE_DISABLED
	s.set_process_input(false)
	s.set_process(false)
	# Only art, fonts and immutable bitmap masks are shared. Re-reading all
	# the laugh sheets from the GPU in Stage.setup() would stall each replay.
	s.texture_filter=live.texture_filter
	s.material=live.material
	s._tex=live._tex
	s._poses=live._poses
	s._props=live._props
	s.expressions=live.expressions
	s._alpha_cache=live._alpha_cache.duplicate()
	s._font=live._font if live._font else ThemeDB.fallback_font
	s._ready_for_stage=true
	s.silent=true
	s.social.enabled=story<0
	s.social._scan=INF
	s._next_story=INF
	s._rng.seed=24680
	var roam:=kind in FLOOR_SHOWS or actors.size()>Stage.MAX_CAST
	# A shallow desktop keeps the two rows legible across the wide album slot.
	var height:=260 if kind in ["march","storm","pileup"] else 360
	# One lane per hopper, so their faces don't overlap on the starting line.
	if kind=="jailbreak":height=clampi(215+32*(actors.size()-1),280,360)
	# Full-cast jumps can have up to 100 members. Keep separate rows and
	# reserve enough space to land without pushing the neighbours away.
	var rows:=ceili(actors.size()/10.) if story>=0 else 1
	var columns:=ceili(float(actors.size())/rows)
	var width:=maxi(700,columns*112) if story>=0 else 700
	if rows>1:height=250+135*(rows-1)
	s.configure(width if roam else width+106,height if roam else 245,"en" if live._english else "zh",false,false,0,0.,roam)
	s.sync_cast(actors,[prop] if prop>=0 else [])
	if prop>=0:s._prop_boxes[0]=Rect2(286.,s._ground-128.*.955,128.,128.)
	var pets:Array=s._buddies.duplicate()
	var spacing:=112. if story>=0 else minf(98.,590./maxi(1,pets.size()-1))
	for i in pets.size():
		var b=pets[i]
		var row:=floori(float(i)/columns)
		var count:=mini(columns,pets.size()-row*columns)
		b.x=width*.5+spacing*(i%columns-(count-1)*.5)
		b.previous_x=b.x
		b.target=b.x
		b.home=b.x
		if roam:
			b.floor_y=245.+row*135.
			b.goal_y=b.floor_y
		b.wait=INF
		b.next_idle=INF
		b.bless_in=INF
		s._pose(b)
	if story>=0:s.replay(story,true)
	if pets.size()!=actors.size() or (story<0 and not _setup.start(s,kind,pets,ending)):
		s.free()
		s=null
		return false
	_kind=kind
	_zoom=0.
	_running=true
	_frame_cast(0.)
	set_process(true)
	return true

func _process(delta:float) -> void:
	if not _running or is_queued_for_deletion():return
	if is_inside_tree() and Stage.minimized(get_window()):return
	var elapsed:=clampf(delta,0.,.10)
	if elapsed<=0.:return
	# Keep narrow gesture windows intact on slow frames.
	var steps:=ceili(elapsed*30.)
	for i in steps:
		_advance(elapsed/steps)
		var done:bool=s._scene<0 if _kind=="skit" else s.social.events.is_empty() and not s.has_meta("sequence_live")
		if done:
			_running=false
			set_process(false)
			finished.emit()
			return
	_frame_cast(elapsed)

func _advance(dt:float) -> void:
	s._clock+=dt
	if _kind=="skit":s._advance_scene(dt)
	else:_setup.tick(s,dt)
	s._update_moods(dt)
	var steps:int=s._contact_steps(dt)
	for i in steps:s._simulate(dt/steps,dt/steps)
	for i in range(s._puffs.size()-1,-1,-1):
		var puff=s._puffs[i]
		puff.t-=dt
		if puff.t<=0.:s._puffs.remove_at(i)
		else:
			puff.v.y+=238.*dt
			puff.p+=puff.v*dt

func _bounds() -> Rect2:
	var box:=Rect2()
	if s._prop_boxes.size()>0:box=s._prop_rect(0)
	for b in s._buddies:
		if s.social.hidden.has(b) or not b.box.has_area():continue
		var body:Rect2=b.box
		if b.collider.has_area():body=body.merge(b.collider)
		var floor_y:float=s._floor_y(b)
		body=body.expand(Vector2(b.center.x,floor_y+4.))
		if b.message_time>0. and b!=s._held:
			var width:float=s._font.get_string_size(b.message,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+28.
			body=body.merge(Rect2(b.center.x-width*.5,b.box.position.y-37.,width,37.))
		elif b.sleep or b.mood.mode=="angry":
			body=body.grow_individual(13.,23.,13.,0.)
		elif b.icon!="":
			var top:float=b.center.y-s._art_size(b).y*.32-(30. if b.icon=="bubbles" else 17.)
			body=body.grow_individual(13.,maxf(0.,body.position.y-top),13.,0.)
		box=body if not box.has_area() else box.merge(body)
	if not box.has_area():return box
	# The four chat bubbles in this act are drawn directly above the whale,
	# outside the normal actor.message rectangles.
	if _kind=="context":box=box.expand(Vector2(box.get_center().x,s._ground-182.))
	return box.grow(3.)

func _field_height() -> float:
	var high:float=HEADROOM.get(_kind,0.)
	var t:float=s._clock
	# Start widening the field just before a sudden scatter or high jump.
	match _kind:
		"skit":return 201. if s._scene in [0,7,10,15] else 148.
		"stack":return minf(254.,s._buddies.size()*71.+12.)
		"jailbreak":return s._height-70.
		"storm":return lerpf(high,259.,smoothstep(4.,4.63,t))
		"quantum":return lerpf(89.,130.,smoothstep(3.52,4.46,t))
		"catch":return lerpf(high,230.,smoothstep(.55,1.41,t)*(1.-smoothstep(1.82,2.5,t)))
		"purify":return lerpf(high,279.,smoothstep(.55,2.5,t))
		"bounce":
			if s._buddies[0].id==7:return lerpf(high,248.,smoothstep(3.63,4.66,t))
	return high

func _frame_cast(dt:float) -> void:
	s.queue_redraw()
	var box:=_bounds()
	if not box.has_area():return
	var area:=_frame_size-Vector2(16.,6.).min(_frame_size*.25)
	var limit:=minf(area.x/box.size.x,area.y/box.size.y)
	var high:=_field_height()
	var target:=minf(2.1,minf(limit,area.y/(high+10.)))
	var aim:=box.get_center()
	if not s._roam:
		# A fixed ground line preserves the perceived height of each jump.
		aim.y-=maxf(0.,high+10.-box.size.y)*.35
	# Pull back immediately to keep everyone inside the album. Drift in more
	# slowly as they gather, with a small dead band for idle breathing.
	if _zoom==0.:
		_center=aim
		_zoom=target
	else:
		if target>_zoom*1.045:_zoom=lerpf(_zoom,target,1.-exp(-1.55*dt))
		_zoom=minf(_zoom,target)
		_center=_center.lerp(aim,1.-exp(-7.*dt))
	var slack:Vector2=((area/_zoom-box.size)*.5).max(Vector2.ZERO)
	_center=_center.clamp(box.get_center()-slack,box.get_center()+slack)
	s.scale=Vector2.ONE*_zoom
	s.position=_frame_size*.5-_center*_zoom
