extends SceneTree
# Render the actual stage in an isolated viewport. No desktop/window recording.
const FPS:=30
var out:=OS.get_environment("MILKYFROG_VERIFY")
var stage
var ring:Node2D
var where:=Vector2.ZERO
var flash:=0.

func _init():
	run.call_deferred()

func place(ids:Array,xs:Array):
	stage.reset_session()
	stage.configure(960,200,"zh",false,false,0,0.)
	stage.sync_cast(ids,[])
	for i in ids.size():
		var b=stage._buddies[i]
		b.x=xs[i]
		b.target=b.x
		b.wait=60.
		b.phase=1.
		b.direction=1 if i==0 else -1
		stage._pose(b)

func tap(i:int):
	var b=stage._buddies[i]
	where=b.box.get_center()
	flash=1.
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=stage.get_global_transform_with_canvas()*where
		e.pressed=down
		stage._input(e)

func draw_ring():
	if flash>0.:
		ring.draw_arc(where,4.+(1.-flash)*12.,0.,TAU,32,Color(1.,1.,.92,flash*.9),1.25,true)

func run():
	if out.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var dest:=out.path_join("frames")
	DirAccess.make_dir_recursive_absolute(dest)
	var view:=SubViewport.new()
	view.size=Vector2i(1200,540)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.canvas_transform=Transform2D(0.,Vector2(3.,3.),0.,Vector2(-360.,-60.))
	var bg:=TextureRect.new()
	var light:=GradientTexture2D.new()
	light.gradient=Gradient.new()
	light.gradient.colors=PackedColorArray([Color("eae1ca"),Color("ad977c")])
	light.fill=GradientTexture2D.FILL_RADIAL
	light.fill_from=Vector2(.52,.41)
	light.fill_to=Vector2(.82,1.1)
	light.width=128
	light.height=128
	bg.texture=light
	bg.size=Vector2(640,200)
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
	ring=Node2D.new()
	view.add_child(ring)
	ring.draw.connect(draw_ring)
	place([5,0],[247,396])
	await process_frame
	for frame in 441:
		if frame in [25,34,43,139]:tap(0)
		if frame==43 and not stage._buddies[0].joy_laugh:quit(3);return
		if frame==109 and not stage._buddies[1].joy_laugh:quit(4);return
		if frame==345:
			place([2,9],[180,316])
			stage.set_mood(1,"lazy")
			stage.set_mood(0,"angry")
			stage._buddies[0].wait=.85
		stage._process(1./FPS)
		if frame==412 and stage.mood_of(1)=="lazy":quit(5);return
		flash=maxf(0.,flash-.125)
		ring.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		if view.get_texture().get_image().save_png(dest.path_join("%04d.png"%frame))!=OK:
			quit(1)
			return
	view.free()
	print("Playback verified, 441 frames")
	quit()
