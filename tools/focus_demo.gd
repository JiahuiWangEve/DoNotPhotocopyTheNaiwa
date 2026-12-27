extends SceneTree
# Optional in-engine recording of quiet focus. Render actual stage actors,
# with no player profile, desktop capture, window helper or audio.
const FPS:=30
const RES:=Vector2i(1740,360)
var output:=OS.get_environment("MILKYFROG_VERIFY")

func _init():
	run.call_deferred()

func run():
	if output.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	var folder:=output.path_join("focus-frames")
	DirAccess.make_dir_recursive_absolute(folder)
	var zone:=SubViewport.new()
	zone.size=RES
	zone.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(zone)
	zone.canvas_transform=Transform2D(0.,Vector2(2.,2.),0.,Vector2(0.,-40.))
	var bg:=TextureRect.new()
	var lighting:=GradientTexture2D.new()
	lighting.gradient=Gradient.new()
	lighting.gradient.colors=PackedColorArray([Color("a79883"),Color("7e715f")])
	lighting.fill=GradientTexture2D.FILL_RADIAL
	lighting.fill_from=Vector2(.4,.6)
	lighting.fill_to=Vector2(1.,1.)
	lighting.width=128
	lighting.height=128
	bg.texture=lighting
	bg.size=Vector2(870,200)
	zone.add_child(bg)
	var bank=load("res://scripts/atlas.gd").new()
	bank.setup()
	var s=load("res://scripts/stage.gd").new()
	zone.add_child(s)
	s.set_process(false)
	s.silent=true
	s.expressions=bank.expressions
	s.setup(bank.pets,bank.props,bank.printer,ThemeDB.fallback_font)
	s._rng.seed=546
	s.configure(1280,200,"zh",false,false,0,0.2)
	s.sync_cast([0,2,14,9,16],[8,3,9])
	for i in s._prop_boxes.size():
		s._prop_boxes[i].position.x=[175.,495.,714.][i]-.5*s._prop_boxes[i].size.x
	for i in s._buddies.size():
		var b=s._buddies[i]
		b.x=[70.,272.,384.,606.,793.][i]
		b.target=b.x
		b.phase=[0.2,1.3,4.1,2.8,5.2][i]
		b.direction=[1,-1,1,-1,-1][i]
		b.wait=45.
		b.above=14. if b.id==14 else 0.
		s._pose(b)
	await process_frame
	for frame in 300:
		if frame==28: s.configure(1280,200,"zh",true,false,0,.3)
		if frame==255: s.configure(1280,200,"zh",false,false,0,.45)
		s._process(1./FPS)
		await process_frame
		await RenderingServer.frame_post_draw
		var img:=zone.get_texture().get_image()
		if img.save_png(folder.path_join("%04d.png"%frame))!=OK:
			quit(1)
			return
	print("Focus preview complete")
	zone.free()
	quit()
