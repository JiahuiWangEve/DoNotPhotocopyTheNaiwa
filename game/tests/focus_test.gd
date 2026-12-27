extends SceneTree
# Quiet focus animation. Run with --headless for motion checks only, or
# provide MILKYFROG_VERIFY and run on a GPU to capture real rendered frames.
var s
var atlas=load("res://scripts/atlas.gd").new()
var output:=OS.get_environment("MILKYFROG_VERIFY")
var zone:SubViewport
var failures:=0
var checks:=0
const SIZE:=Vector2i(1620,400)
const STEP:=1./30.
var capture:=false

func _init():
	_go.call_deferred()

func check(ok:bool,key:String):
	checks+=1
	if not ok:
		if failures<12:printerr("focus ",key)
		failures+=1

func place(ids:Array,props:Array):
	s.configure(1174,200,"zh",false,false,0,0.45)
	s.sync_cast([],[])
	s.sync_cast(ids,props)
	s._clock=0.
	s._next_story=200.
	for i in ids.size():
		var b=s._buddies[i]
		b.x=67.+135.*i
		b.phase=0.3+i*1.04
		b.direction=s.FACING[b.id]
		b.wait=100
		b.target=b.x
		s._pose(b)

func shot()->Image:
	s.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return zone.get_texture().get_image()

func check_soles(tex:Texture2D):
	var img:=tex.get_image()
	var w:=img.get_width()
	var h:=img.get_height()
	for y in range(floori(.955*h),h):
		for x in range(floori(.46*w),ceili(.54*w)):
			check(img.get_pixel(x,y).a==0.,"shadow between mini feet")
	for x in [.27,.73]:
		check(img.get_pixel(roundi(w*x),roundi(h*.98)).a>.9,"missing mini foot")

func check_junior_focus(bg:ColorRect):
	# Capture both directions on a dark surface so any remaining studio
	# backdrop in the gap between the legs is easy to spot.
	zone.size=Vector2i(1280,392)
	zone.canvas_transform=Transform2D(0.,Vector2(4.,4.),0.,Vector2(-560.,-392.))
	bg.color=Color("252528")
	place([1,1,1,1],[])
	for i in 4:
		var b=s._buddies[i]
		b.x=180.+80.*i
		b.target=b.x
		b.direction=1 if i<2 else -1
		b.phase=.3
	s.configure(1174,200,"zh",true,false,0,.45)
	for frame in 41: s._process(STEP)
	s._buddies[0].lid=0.
	s._buddies[3].lid=0.
	var img:=await shot()
	img.save_png(output.path_join("Milkyfrog-Junior-Focus.png"))
	for i in [1,2]:
		var b=s._buddies[i]
		check(b.lid>.97,"closed eyelids on tilted head")
		var to_screen:Transform2D=zone.canvas_transform*b.to_pixel.affine_inverse()
		for eye in [Vector2(38.5,106.5),Vector2(127.5,48.5)]:
			for side in [-1.,1.]:
				var local:=Vector2(11.*side,4.5).rotated(Vector2(89.,-58.).angle())
				var along:=img.get_pixelv(Vector2i(to_screen*(eye+local)))
				check(along.r<.63,"crease not aligned with the tilted face")

func _go():
	atlas.setup()
	for tex in [atlas.pets[1],atlas.poses_by_name.mini_heart,atlas.poses_by_name.mini_fury]:
		check_soles(tex)
	var junior:Image=atlas.pets[1].get_image()
	for eye in [Vector2i(38,106),Vector2i(127,48)]:
		for dx in range(-18,19):
			for dy in range(-18,19):
				if dx*dx+dy*dy<=18*18:
					check(junior.get_pixelv(eye+Vector2i(dx,dy)).a==1.,"transparent eye socket")
	check(junior.get_pixel(15,129).a==0.,"eye mask extends beyond cheek")
	capture=DisplayServer.get_name()!="headless" and not output.is_empty()
	zone=SubViewport.new()
	zone.size=SIZE
	zone.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(zone)
	zone.canvas_transform=Transform2D(0.,Vector2(2.,2.),0.,Vector2.ZERO)
	var bg:=ColorRect.new()
	bg.color=Color("877b6a")
	bg.size=SIZE
	zone.add_child(bg)
	s=load("res://scripts/stage.gd").new()
	zone.add_child(s)
	s.set_process(false)
	s.silent=true
	s.expressions=atlas.expressions
	s.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	s._rng.seed=101
	await process_frame
	var stills:=Image.create(SIZE.x,3*SIZE.y,false,Image.FORMAT_RGBA8)
	for row in 3:
		place(range(row*6,row*6+6),[])
		var starts:=PackedFloat32Array()
		var lows:=PackedFloat32Array()
		var highs:=PackedFloat32Array()
		for b in s._buddies:
			starts.append(b.x)
			lows.append(2.)
			highs.append(0.)
		s.configure(1174,200,"zh",true,false,0,0.45)
		for frame in 361:
			s._process(STEP)
			for i in 6:
				var b=s._buddies[i]
				check(absf(b.x-starts[i])<.001,"drift "+str(b.id))
				check(not b.sleep and b.icon=="","falling asleep "+str(b.id))
				if frame==40:check(b.lid>.97 and s._focus_glow(b)>.4,"first breath "+str(b.id))
				if frame>100:
					check(is_zero_approx(s._focus_glow(b)),"long lived motes")
					if b.id in [12,14,15]:
						check(b.above>9.0 and b.above<19.0,"hover "+str(b.id))
					else:
						var pivot:Vector2=b.center+Vector2(0,b.size.y*b.zoom*.5).rotated(b.lean)
						check(absf(pivot.x-b.x)<.15 and absf(pivot.y-s._ground)<.2,"sliding feet "+str(b.id))
					lows[i]=minf(lows[i],b.zoom)
					highs[i]=maxf(highs[i],b.zoom)
			if frame==40 and capture:
				var img:=await shot()
				stills.blit_rect(img,Rect2i(Vector2i.ZERO,SIZE),Vector2i(0,row*SIZE.y))
		for i in 6:
			check(highs[i]-lows[i]>.025,"missing breath "+str(i))
		s.configure(1174,200,"zh",false,false,0,0.45)
		for j in 35:s._process(STEP)
		for b in s._buddies:
			check(is_zero_approx(b.focus_weight) and is_zero_approx(b.lid),"failed to wake")
	if capture:stills.save_png(output.path_join("focus-all.png"))
	# A real workstation keeps its one visitor. Bystanders remain in place.
	place([0,9],[7])
	s._buddies[1].x=685.
	s._buddies[1].target=685.
	var visitor=s._buddies[0]
	visitor.x=s._work_x(visitor,0)
	visitor.target=visitor.x
	visitor.prop=7
	visitor.use_time=4.
	s._pose(visitor)
	s.configure(1174,200,"zh",true,false,0,.45)
	for k in 120:s._process(STEP)
	check(visitor.use_time>0. and visitor.prop==7,"real desk evicted worker")
	check(s._actor_at(visitor.center)==visitor,"worker is not clickable")
	check(visitor.lid==0. and visitor.lean<0.,"work posture lost")
	place([0,9,2,15,14,1],[])
	s.replay(0)
	for k in 47:s._process(STEP)
	check(s._buddies[0].jump_offset>10,"jump setup")
	s.configure(1174,200,"zh",true,false,0,.45)
	for k in 55:s._process(STEP)
	check(s._scene<0 and s._buddies[0].jump_offset==0,"jump didn't settle")
	s.configure(1440,900,"zh",true,false,0,.45,true)
	for k in 70:s._process(STEP)
	check(s._buddies[0].focus_weight==1.,"roam focus stopped")
	check(s._actor_at(s._buddies[0].center)==s._buddies[0],"roam focus unclickable")
	if capture: await check_junior_focus(bg)
	print("FOCUS TEST ",checks," checks, ",failures," failures.")
	zone.free()
	quit(1 if failures else 0)
