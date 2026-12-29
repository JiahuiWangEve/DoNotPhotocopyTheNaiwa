extends "res://tests/social_test.gd"
## Exercise the same desktop fragments, cameras, contact solver and atlas as play.
const Spectacle = preload("res://scripts/spectacle.gd")
const SPECIALS := [
	["march",9,0,3,13,7], ["storm",11,6,6,6,6],
	["miracle",14,14,0,2,7], ["jailbreak",16,16,16,16],
	["pileup",0,9,13,11,2], ["photobomb",0,9,1,16]
]
var shot:SubViewport
var photos:=0

func _capture(kind:String,_ids:Array) -> void:
	if DisplayServer.get_name()=="headless" or shot!=null:return
	shot=s.photo_frame(kind)
	_check(shot!=null,kind+" didn't produce a camera")
	if shot:root.add_child(shot)

func _inspect(kind:String) -> void:
	if not shot:return
	await RenderingServer.frame_post_draw
	var picture:=shot.get_texture().get_image()
	var box:=picture.get_used_rect()
	_check(box.has_area(),kind+" empty photo")
	_check(Rect2i(Vector2i.ZERO,picture.get_size()).encloses(box.grow(2)),kind+" clipped photo")
	if kind=="photobomb":
		_check(box.size.x>400 and box.size.x<740 and box.size.y>240,"standalone jumper face")
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if not folder.is_empty() and box.has_area():
		var name:="Milkyfrog-"+kind+".png"
		var crop:=box.grow(6).intersection(Rect2i(Vector2i.ZERO,picture.get_size()))
		_check(picture.get_region(crop).save_png(folder.path_join(name))==OK,name+" failed")
	photos+=1
	shot.queue_free()
	shot=null

func _fixture(data:Array) -> Array:
	var group:=_arrange(data.slice(1),true)
	s.social._scan=1000.
	if data[0]=="pileup":
		group[0].mood.set_mode("angry",12.)
		group[1].trait_id=s.Temper.Trait.HOTHEADED
		group[0].x=group[1].x-40.
		s._pose(group[0])
	return group

func _discover(data:Array) -> void:
	var kind:String=data[0]
	var group:=_fixture(data)
	if kind=="pileup":
		_check(Spectacle.chase(s,group[0],group[1])==group,"pileup uses successive neighbours")
		group[1].trait_id=s.Temper.Trait.NORMAL
		_check(Spectacle.chase(s,group[0],group[1]).is_empty(),"normal contact began a pileup")
		return
	var pick:=Spectacle.choose(s)
	_check(pick.size()==2 and pick[0]==kind and pick[1].size()==group.size(),kind+" eligible roster")
	s.social._until[kind]=s._clock+60.
	_check(Spectacle.choose(s).is_empty(),kind+" cooldown ignored")
	s.social._until.clear()
	s._roam=false
	_check(Spectacle.choose(s).is_empty(),kind+" triggered outside desktop roam")
	s._roam=true
	s.social.rules.spectacle_due=0.
	s.social._nearby(s)
	_check(s.social.events.size()==1 and s.social.events[0].kind==kind,kind+" not reachable during idle play")
	s.social.cancel_all(s)

func _performance(data:Array,stop:bool) -> void:
	var group:=_fixture(data)
	var kind:String=data[0]
	if not s.social.begin(s,kind,group,true):
		_check(false,kind+" didn't start")
		return
	var e:Dictionary=s.social.events[0]
	var went_right:=false
	var came_back:=false
	var gathered:=false
	var affected:=false
	var crossed:=false
	for n in 256:
		var x:float=group.back().x
		var lead_x:float=group[0].x
		_step()
		# The isolated headless physics helper doesn't process particles.
		for p in range(s._puffs.size()-1,-1,-1):
			var v=s._puffs[p]
			v.t-=DT
			if v.t<=0.:s._puffs.remove_at(p)
			else:
				v.v.y+=238.*DT
				v.p+=v.v*DT
		if s.social.events.is_empty():break
		for actor in group:
			_check(actor.center.is_finite() and actor.collider.has_area(),kind+" malformed actor")
			_check(actor.x>=0. and actor.x<=s._right and actor.floor_y>=0. and actor.floor_y<=s._ground,kind+" outside bounds")
			_check(absf(actor.x-actor.previous_x)<75.,kind+" teleport")
		match kind:
			"march":
				gathered=gathered or group.back().message=="等等我…"
			"storm":
				crossed=crossed or (group[1].x<lead_x and group[1].above>40.)
				affected=affected or (e.has("scatter") and group.back().motion>0.)
			"miracle":
				affected=affected or (group[2].above>60. and group.back().above<1. and group.back().squish.y>1.2)
			"jailbreak":
				if group.back().x-x>5. and group.back().above>34.:went_right=true
				if went_right and x-group.back().x>5. and group.back().above>34.:came_back=true
			"pileup":affected=affected or (e.count==group.size() and group.back().mood.mode=="angry")
			"photobomb":
				affected=affected or (group.back().zoom>3. and group[0].frame==s._poses.screen)
		if shot!=null:await _inspect(kind)
		if stop and e.age>e.shot*.69:
			s.social.cancel(s,group.back())
			break
	if not stop:
		match kind:
			"march":_check(gathered,"no straggler")
			"jailbreak":_check(went_right and came_back,"jumper didn't bounce off edge")
			"storm":_check(crossed and affected,"missing orbit or ejection")
			_:_check(affected,kind+" missing punchline")
	_check(s.social.events.is_empty() and s.social.active.is_empty(),kind+" did not finish")
	_check(s.social.front.is_empty() and s.social.hidden.is_empty(),kind+" leaked layers")
	_check(rewards.size()==(0 if stop else 1),kind+" wrong rewards")
	for actor in group:
		_check(actor.zoom<1.13 and actor.alpha!=null and actor.collider.has_area(),kind+" leaked pose")

func _run() -> void:
	s=load("res://scripts/stage.gd").new()
	root.add_child(s)
	s.set_process(false)
	var atlas=load("res://scripts/atlas.gd").new()
	atlas.setup()
	s.expressions=atlas.expressions
	s.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	s.silent=true
	s.encounter.connect(_on_encounter)
	s.encounter.connect(_capture)
	await process_frame
	for data in SPECIALS:
		_discover(data)
		await _performance(data,false)
		await _performance(data,true)
	if DisplayServer.get_name()!="headless":_check(photos==SPECIALS.size(),"missing album shots")
	print("SPECTACLE TEST: 6 casts, 6 shows, 6 interruptions, ",photos," photos, ",failures," failures")
	quit(1 if failures else 0)
