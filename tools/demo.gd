extends SceneTree
# Render the real desk in a fixed 30 Hz viewport. The returned frog gets
# a short hold after all 849 laugh frames so the last pose can be checked.
var s
var dst:=OS.get_environment("MILKYFROG_VERIFY")
const FRAMES := 870
func _init():
	_play.call_deferred()

func _play():
	var bank=load("res://scripts/atlas.gd").new()
	bank.setup()
	var zone:=SubViewport.new()
	zone.size=Vector2i(1050,200)
	zone.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(zone)
	var bg:=ColorRect.new()
	bg.color=Color("eee6d9")
	bg.size=zone.size
	zone.add_child(bg)
	s=load("res://scripts/stage.gd").new()
	zone.add_child(s)
	s.set_process(false)
	var font:=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","DengXian","Segoe UI"])
	s.setup(bank.pets,bank.props,bank.printer,font)
	s.expressions=bank.expressions
	s._rng.seed=7123
	s.silent=true
	s.configure(1174,200,"zh",false,false,0,0.08)
	s.furniture_positions={"7":0.028,"6":0.316,"8":0.991}
	s.sync_cast([0,16,7,0,2,1],[7,6,8])
	var worker=s._buddies[0]
	var hopper=s._buddies[1]
	var visitor=s._buddies[2]
	var frog=s._buddies[3]
	var egg=s._buddies[4]
	var mini=s._buddies[5]
	worker.x=s._work_x(worker,0)
	worker.prop=7
	worker.use_time=44.0
	worker.direction=-1
	hopper.x=195.0
	hopper.direction=1
	visitor.x=s._prop_boxes[1].get_center().x
	visitor.prop=6
	visitor.use_time=40.0
	visitor.direction=1
	frog.x=461
	frog.direction=-1
	egg.x=568
	egg.direction=1
	mini.x=744
	mini.direction=-1
	for b in s._buddies:
		b.wait=60.0
		b.target=b.x
		s._pose(b)
	DirAccess.make_dir_recursive_absolute(dst.path_join("frames"))
	await process_frame
	s._begin_laugh(frog)
	var jumping:={}
	var valid:=true
	var contacts:=[]
	var overlap_frames:=0
	for frame in FRAMES:
		# Only set walking destinations. The game itself handles all contact,
		# jumps, the visitor's box mask, typing and the complete laugh cycle.
		for b in s._buddies:
			b.wait=60.0
		if frame in [39,343,569,764]:
			egg.target=735
			mini.target=560
		if frame in [105,500,676]:
			egg.target=568
			mini.target=744
		if frame in [9,305,464,711]:hopper.target=238
		if frame in [98,387,604,812]:hopper.target=189
		if frame==138:s.replay(0)
		s.configure(1174,200,"zh",false,false,0,0.08+frame*0.90/FRAMES)
		s._process(0.0 if frame==0 else 1.0/30)
		if egg.impact_count>contacts.size():
			contacts.append(frame)
		if s._alpha_contact(egg,mini).x>0:
			overlap_frames+=1
		if frame<=848:
			valid=valid and frog.laugh_time>=0.0 and s._laugh_frame(frog.laugh_time)==424-absi(frame-424)
		elif frame>=851:
			valid=valid and frog.laugh_time<0
		for i in s._buddies.size():
			var b=s._buddies[i]
			if b.jump_offset>25:jumping[i]=true
			if i>0:
				var a=s._buddies[i-1]
				# Alpha contacts allow transparent corners to intersect. Check
				# the order and core spacing, not the rectangular margins.
				valid=valid and b.x-a.x>=(b.size.x+a.size.x)*0.28
		valid=valid and worker.use_time>0 and s._seat_index(worker)<0 and s._seat_index(visitor)==1
		await process_frame
		await RenderingServer.frame_post_draw
		var img:=zone.get_texture().get_image()
		if img.save_png(dst.path_join("frames/%04d.png"%frame))!=OK:
			printerr("Frame write failed: ",frame)
			quit(1)
			return
	valid=valid and jumping.size()==s._buddies.size() and egg.impact_count>=2 and mini.impact_count>=2 and overlap_frames==0
	print("Alpha contact frames ",contacts,". Remaining opaque overlaps: ",overlap_frames)
	print("Milkyfrog 1.2: ", FRAMES, " frames. All jumps: ",jumping.size(),". Pair impacts: ",egg.impact_count," / ",mini.impact_count,". 0 through 424 to 0 and desk checks: ",valid)
	zone.free()
	quit(0 if valid else 1)
