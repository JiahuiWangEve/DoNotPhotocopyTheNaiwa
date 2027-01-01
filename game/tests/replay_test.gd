extends "res://tests/social_test.gd"
## Run the album's real playback clock with a paused but occupied live desktop.
## No user save, tray, network, or graphics device required.
const Replay=preload("res://scripts/album_replay.gd")
const Social=preload("res://scripts/social.gd")
const SECOND_WAVE=preload("res://tests/new_encounters_test.gd").SHOW
const COMEDY=preload("res://tests/comedy_test.gd").BITS
const SEQUELS=preload("res://tests/sequels_test.gd").ENTRIES
const LARGE=preload("res://tests/spectacle_test.gd").SPECIALS
const MORE:=[
	["race",19,13],
	["waitup",19,16],
	["belt",19],
	["tenant",19,3],
	["knock",19,11],
	["stolen",19,5],
	["kin",19,7],
	["villa",19,17],
	["wrongegg",19,9],
	["peek",19,0],
	["ping",19,18],
	["lightspeed",19,14],
	["parcel",19,1],
	["castle",19,15,1,6,16],
	["rearend",19,19],
	["giggles",9,6,0],["relay",9,1],
	["flop",1,9],["pluck",2,9],["cursor",3,11],["brake",11,6],["poweroff",14,15],
	["flop",1],["brake",11],["pluck",6,9],["pluck",16,9],
	["nest",9,6],["nest",9,16],["parade",14,15,15,0,7],["chain",3,6,11,5],
	["online",18,18,18],["stack",7,17],["stack",7,17,7,17,7],["bounce",17,2,6],
	["nursery",9,16,6],["overload",18,18,18,18,18,18],["jailbreak",16,16,16],
	["storm",11,6,6,6,6,6,6],["march",9,3,13,7],["miracle",14,14,0,7],
	["photobomb",0,5,16],["pileup",9,13,6]
]
var ended:=0
var coverage:={}
var count:=0
var stories:=0
var baseline:Array=[]

func _state() -> Array:
	var state:=[s._buddies.duplicate(),s._clock,s._rng.state,s._scene,s._actors.duplicate(),
		s._age,s._marks.duplicate(),s._shuffle.duplicate(),s._next_story,s.last_story,s._captured,
		s._furniture.duplicate(),s._prop_boxes.duplicate(),s.social._until.duplicate(),
		s._held,s._quiet,s._roam,s.social.enabled,s._puffs.size(),s._width,s._height]
	for actor in s._buddies:
		state.append([actor.id,actor.x,actor.y,actor.floor_y,actor.mood.mode,actor.mood.remaining,
			actor.center,actor.box,actor.zoom,actor.frame,actor.message,actor.motion,actor.trait_id])
	for event in s.social.events:state.append([event.kind,event.age,event.cast.duplicate()])
	return state

func _finished() -> void:
	ended+=1

func _player():
	var replay=Replay.new()
	root.add_child(replay)
	replay.finished.connect(_finished)
	ended=0
	return replay

func _reject(kind:String,ids:Array) -> void:
	var replay=_player()
	_check(not replay.play(s,kind,ids),"accepted invalid photo "+kind+" "+str(ids))
	replay.free()
	_check(_state()==baseline and rewards.is_empty(),"bad photo changed desktop")

func _play(kind:String,ids:Array,ending:="") -> void:
	var replay=_player()
	var label:=kind+" "+str(ids)+" "+ending
	var source:=ids.duplicate()
	if not replay.play(s,kind,ids,ending):
		_check(false,"refused "+label)
		replay.free()
		return
	replay.set_process(false)
	var stage=replay.s
	if stage==null or stage==s:
		_check(false,label+" missing private stage")
		replay.free()
		return
	_check(stage.silent and not stage.is_processing_input(),label+" handles live input or sound")
	_check(stage._buddies.size()>=ids.size(),label+" truncated cast")
	for actor in stage._buddies:_check(actor not in s._buddies,label+" borrowed a live actor")
	var fetched:Dictionary={}
	var visible:=false
	var frames:=0
	# The longest authored act is deep thinking (12.9 s). Fail runaway
	# timers deterministically, independent of real frame rate or visibility.
	while ended==0 and frames<600:
		replay._process(DT)
		frames+=1
		if ended!=0:break
		if kind=="fetch" and not stage.social.events.is_empty():fetched=stage.social.events[0]
		if frames%6==1:
			for actor in stage._buddies:
				_check(actor.center.is_finite() and actor.box.is_finite() and is_finite(actor.zoom),label+" invalid transform")
				if actor.box.has_area() and actor not in stage.social.hidden:
					visible=true
					var body:Rect2=stage.transform*actor.box
					_check(Rect2(Vector2.ZERO,Replay.WINDOW).grow(.01).encloses(body),label+" cropped actor "+str(actor.id))
	_check(ended==1 and frames>5,label+" completion count "+str(ended)+" at frame "+str(frames))
	_check(visible,label+" empty performance")
	if kind=="fetch":
		var crash:=ending=="crash"
		_check(fetched.has("pickup") and fetched.has("returned"),label+" incomplete return")
		_check(fetched.get("swap")==(ending in ["reverse","crash"]),label+" wrong carrier")
		_check((fetched.get("roll",0.)>=.95)==crash,label+" wrong ending")
		if fetched.has("pickup"):
			var home_time:float=fetched.pickup+.61+fetched.run
			_check((fetched.shot>home_time)==crash and fetched.shot<fetched.duration,label+" wrong shutter timing")
	_check(ids==source,label+" rewrote album metadata")
	replay.free()
	_check(_state()==baseline and rewards.is_empty(),label+" changed live session")
	count+=1
	coverage[kind]=true

func _story(index:int,ids:Array) -> void:
	var replay=_player()
	var label:String=s.ACTS[index][0]
	var source:=ids.duplicate()
	if not replay.play_story(s,index,ids):
		_check(false,label+" refused recorded cast "+str(ids))
		replay.free()
		return
	replay.set_process(false)
	var stage=replay.s
	if stage==null or stage==s:
		_check(false,label+" missing private stage")
		replay.free()
		return
	_check(stage.silent and not stage.is_processing_input(),label+" handles live input or sound")
	var frames:=0
	var spoke:=false
	var checked_cast:=false
	var left:=false
	var right:=false
	while ended==0 and frames<300:
		replay._process(DT)
		frames+=1
		if ended!=0:break
		if stage._actors.is_empty():continue
		var lead=stage._actors[0]
		if lead.message_time>0. and lead.message==s.ACTS[index][2]:spoke=true
		if index==2:
			left=left or lead.lean<-.05
			right=right or lead.lean>.05
		if not checked_cast and stage._age>=2.51:
			checked_cast=true
			_check(stage._scene==index and stage._actors.size()==source.size(),label+" wrong skit or cast size")
			var seen:=[]
			for i in stage._actors.size():
				var actor=stage._actors[i]
				_check(i<source.size() and actor.id==int(source[i]),label+" randomized order")
				_check(actor not in seen and actor not in s._buddies,label+" reused an actor")
				seen.append(actor)
				var body:Rect2=stage.transform*actor.box
				_check(body.has_area() and Rect2(Vector2.ZERO,Replay.WINDOW).grow(.01).encloses(body),label+" actor outside album")
			_check(_state()==baseline and rewards.is_empty(),label+" changed live session mid-playback")
	_check(checked_cast and spoke,label+" missing actors or speech cue")
	if index==2:_check(left and right,label+" never swung both ways")
	_check(frames*DT>=5.15 and ended==1,label+" ended early or timed out at frame "+str(frames))
	replay._process(DT)
	_check(ended==1,label+" repeated completion")
	replay.free()
	_check(ids==source and _state()==baseline and rewards.is_empty(),label+" changed photo or live session")
	stories+=1

func _stories() -> void:
	# These members are absent from the live cast. Each copy must be
	# reconstructed in the order saved, including duplicate species.
	for index in s.ACTS.size():
		var ids:=[6,1,6]
		if index==0:ids=[6,1,6,13,17,3,11,16,2,14,15]
		elif index in [1,7,8,9,14]:ids=[13]
		elif index in [6,10,16,18]:ids=[6,6]
		_story(index,ids)
	_check(stories==s.ACTS.size(),"missing skit replays")
	var old:Dictionary=JSON.parse_string('{"story":2,"actors":[6,1,6]}')
	_story(int(old.story),old.actors)
	# Previously retired species still have artwork. They can appear in old
	# photos but should never be added back to the player's active roster.
	_story(2,[4,8,10])
	var crowd:Array=[]
	for slot in s.MAX_ROAM_CAST:crowd.append(slot%s._tex.size())
	_story(0,crowd)
	for index in [-1,s.ACTS.size()]:
		var replay=_player()
		_check(not replay.play_story(s,index,[6,1,6]),"invalid story index accepted")
		replay.free()
	for invalid in [[],[1.5],["3"],[-1],[s._tex.size()],crowd+[1]]:
		var replay=_player()
		_check(not replay.play_story(s,2,invalid),"invalid recorded cast accepted")
		replay.free()
	_check(_state()==baseline and rewards.is_empty(),"invalid story changed live session")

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
	s.story.connect(_on_encounter)
	await process_frame
	var pets:=_arrange([5,7,0,9],false,[6,11])
	_check(s.social.start(s,pets[0],pets[1]),"live act failed")
	_step()
	baseline=_state()
	_reject("unknown",[5,7])
	_reject("ear",[13,6])
	_reject("snack",[])
	_reject("snack",[-1,7])
	_reject("snack",[5,9999])
	for row in CASES+SECOND_WAVE+SEQUELS+LARGE+MORE:_play(row[0],row.slice(1))
	for row in COMEDY:_play(row[0],row[1].duplicate())
	for ending in ["return","reverse","crash"]:_play("fetch",[5,6],ending)
	_play("fetch",[5,5],"return")
	_play("online",[18,18,18,18,18,18,18,18,18,18,18])
	# Legacy album entries have no ending field. JSON numbers may be floats.
	var old:Dictionary=JSON.parse_string('{"encounter":"snack","actors":[5,7]}')
	for repeat in 2:_play(old.encounter,old.actors)
	for problem in Social.Catalog.validate(load("res://scripts/model.gd").ACTIVE):_check(false,problem)
	for kind in Social.TITLES:_check(kind in coverage,"unplayed "+kind)
	_check(coverage.size()==Social.TITLES.size(),"unexpected playback title")
	_stories()
	_step()
	_check(s.social.events.size()==1 and s.social.events[0].age>DT,"live act failed to resume")
	print("REPLAY TEST: ",coverage.size()," encounters, ",count," performances, ",s.ACTS.size()," skits, ",stories," skit performances, ",failures," failures")
	quit(1 if failures else 0)
