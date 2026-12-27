extends SceneTree
# Reproducible, timed stage recording. Only render this SubViewport.
var stage
var view:SubViewport
var cast:Array
var out:=OS.get_environment("MILKYFROG_VERIFY")

func _init():
	run.call_deferred()

func place(ids:Array,xs:Array,wide:=false):
	stage.reset_session()
	stage.configure(864,200,"zh",false,false,0,0.)
	stage.sync_cast(ids,[])
	cast=stage._buddies
	var k:=2. if wide else 2.8
	view.canvas_transform=Transform2D(0.,Vector2(k,k),0.,Vector2(600.-k*305.,400.-200.*k))
	for i in ids.size():
		var b=cast[i]
		b.x=xs[i]
		b.target=b.x
		b.wait=60.
		b.phase=1.+i*.8
		b.direction=1 if i==0 else -1
		stage._pose(b)

func cue(frame:int):
	match frame:
		0:
			place([0,1,6],[177.,339.,449.])
		15:
			for i in 3:
				stage.set_mood(i,"angry")
				cast[i].wait=60.
		81: place([1,0],[235.,378.])
		87: stage._start_idle(cast[1])
		170: stage._start_idle(cast[0])
		261:
			place([6,1],[136.,306.])
			cast[0].vx=315.
			cast[0].motion=.95
			cast[0].spin=4.
		341:
			place([2,6,16],[215.,358.,50.],true)
			stage._start_idle(cast[0])
		386: stage._start_idle(cast[1])
		422: stage._start_idle(cast[2])
		483:
			place([6,7,17,14],[126.,237.,357.,468.])
			cast[1].target=277.
			cast[2].target=326.
		546:
			cast[0].vx=295.
			cast[0].motion=.95
			cast[0].spin=4.
		582: stage._bless(cast[3])

func cue_leap(frame:int):
	match frame:
		0:
			place([16,2,1,6],[44.,211.,313.,416.],true)
			var k:=1200./float(stage._right)
			view.canvas_transform=Transform2D(0.,Vector2(k,k),0.,Vector2.ZERO)
		15,116,300:
			if not stage._start_idle(cast[0]):
				push_error("Leap did not start at frame %d"%frame)
				quit(3)
		209: cast[0].target=113.

func cue_junior(frame:int):
	match frame:
		0: place([1],[206.])
		36: cast[0].target=404.
		247: cast[0].target=206.

func cue_reactions(frame:int):
	match frame:
		0:
			place([1,6,6,1],[188.,267.,343.,422.])
			view.canvas_transform=Transform2D(0.,Vector2(2.4,2.4),0.,Vector2(-132.,-80.))
		24:
			for i in [1,2]:
				cast[i].vx=-195. if i==1 else 195.
				cast[i].motion=.95
				cast[i].spin=cast[i].vx*.025
		183:
			place([5,0,6],[190.,382.,485.])
			stage.set_mood(1,"lazy")
		205: cast[0].mood.set_mode("happy",9.,false)
		516:
			# Choose an example of an angry wake-up without changing the game's odds.
			var sample:=RandomNumberGenerator.new()
			for seed_value in 40:
				sample.seed=seed_value
				if sample.randf()<stage.WAKE_ANGER_CHANCE:
					stage._rng.seed=seed_value
					break
			cast[2].vx=-180.
			cast[2].motion=.9
			cast[2].spin=-4.

func cue_cat(frame:int):
	match frame:
		0: place([0,11,6],[179.,305.,428.])
		17: stage._start_idle(cast[1])
		96: place([11],[305.])
		112: stage._start_idle(cast[0])
		300:
			place([1,0],[162.,367.])
			view.canvas_transform=Transform2D(0.,Vector2(2.35,2.35),0.,Vector2(-116.75,-70.))
			stage.furniture_positions["7"]=.47
			stage.sync_cast([1,0],[7])
			cast=stage._buddies
			stage._walk_to_prop(cast[1],0)
			cast[1].x=cast[1].target
			cast[0].target=464.

func run():
	if out.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var dest:=out.path_join("frames")
	DirAccess.make_dir_recursive_absolute(dest)
	view=SubViewport.new()
	view.size=Vector2i(1200,400)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var bg:=TextureRect.new()
	var light:=GradientTexture2D.new()
	light.gradient=Gradient.new()
	light.gradient.colors=PackedColorArray([Color("fff9eb"),Color("c9bca6")])
	light.fill=GradientTexture2D.FILL_RADIAL
	light.fill_from=Vector2(.5,.38)
	light.fill_to=Vector2(.95,1.1)
	light.width=128
	light.height=128
	bg.texture=light
	bg.size=Vector2(640,210)
	view.add_child(bg)
	var bank=load("res://scripts/atlas.gd").new()
	bank.setup()
	stage=load("res://scripts/stage.gd").new()
	view.add_child(stage)
	stage.set_process(false)
	stage.silent=true
	stage.expressions=bank.expressions
	stage.setup(bank.pets,bank.props,bank.printer,ThemeDB.fallback_font)
	stage._rng.seed=55
	await process_frame
	var leaps:=OS.get_cmdline_user_args().has("--leap")
	var junior:=OS.get_cmdline_user_args().has("--junior")
	var reactions:=OS.get_cmdline_user_args().has("--reactions")
	var cat:=OS.get_cmdline_user_args().has("--cat")
	var frames:=460 if junior else (465 if leaps else 651)
	if reactions: frames=786
	if cat: frames=430
	for frame in frames:
		if cat:
			cue_cat(frame)
			stage._process(1./90. if frame>=96 and frame<300 else 1./30.)
			if frame==428 and (cast[0].x<=cast[1].x or cast[0].impact_count>0 or cast[1].use_time<=0.):
				push_error("Interrupted visit")
				quit(6)
				return
		elif reactions:
			cue_reactions(frame)
			stage._process(1./60.)
			if frame==89 and not (cast[0].fallen>0. and cast[0].flip and cast[3].fallen>0. and not cast[3].flip):
				quit(4)
				return
			if frame==571 and (not cast[0].joy_laugh or cast[1].mood.mode!="angry"):
				quit(5)
				return
		elif junior:
			cue_junior(frame)
			stage._process(1./60.)
		elif leaps:
			cue_leap(frame)
			stage._process(1./60. if frame<300 else 1./120.)
		else:
			cue(frame)
			stage._process(1./30.)
		await process_frame
		await RenderingServer.frame_post_draw
		if view.get_texture().get_image().save_png(dest.path_join("%04d.png"%frame))!=OK:
			quit(1)
			return
	view.free()
	print("Playback verified, %d frames"%frames)
	quit()
