extends SceneTree

# Render both approaches with the real textures, pose transforms and furniture.
const Stage = preload("res://scripts/stage.gd")
const Model = preload("res://scripts/model.gd")
const Atlas = preload("res://scripts/atlas.gd")

func _init():
	_run.call_deferred()

func _run():
	var path:=OS.get_environment("MILKYFROG_VERIFY")
	if path.is_empty() or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var bank:=Atlas.new()
	bank.setup()
	var zone:=SubViewport.new()
	zone.size=Vector2i(7*194,420)
	zone.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(zone)
	var bg:=ColorRect.new()
	bg.size=zone.size
	bg.color=Color("f7eddb")
	zone.add_child(bg)
	var failures:=0
	for slot in Model.ACTIVE.size():
		var id:int=Model.ACTIVE[slot]
		var s:=Stage.new()
		zone.add_child(s)
		s.set_process(false)
		s.silent=true
		s.setup(bank.pets,bank.props,bank.printer,ThemeDB.fallback_font)
		s.expressions=bank.expressions
		s.configure(864,200,"zh",false,false,0,0.)
		s.sync_cast([id],[2])
		var b=s._buddies[0]
		var center:Vector2=s._prop_boxes[0].get_center()
		s.position=Vector2(97+194*(slot%7)-center.x,4+207*(slot/7))
		s._walk_to_prop(b,0)
		b.direction=-1 if slot%2 else 1
		b.x=b.target-.3*b.direction
		for step in 35:
			s._simulate(1./60.,1./60.)
			if b.use_time<=0. or b.direction!=1 or b.lean<0.:
				failures+=1
		b.mood.set_mode("calm")
		s._pose(b)
		s.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var result:=zone.get_texture().get_image().save_png(path.path_join("Milkyfrog-Runners.png"))
	if result!=OK:failures+=1
	print("Treadmill checks: ",Model.ACTIVE.size()*35,", failures: ",failures)
	quit(failures)
