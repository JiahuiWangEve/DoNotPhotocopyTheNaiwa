extends SceneTree

# Offline recording of the real game, with an in-memory profile and a virtual
# monitor. No Windows desktop capture, tray, actual save or hardware input.
# Set MILKYFROG_VERIFY to a scratch folder. Use --fixed-fps 30 -- --verify.
const N := 840
const SAMPLE := [0,78,92,128,165,210,241,282,300,370,420,460,504,568,642,677,704,752,830]
const VIEW := Vector2i(912,760)
const HD := Vector2i(1368,1140)
var game
var s
var taps
var valid:=true
var marks:={}
var dst:=OS.get_environment("MILKYFROG_VERIFY")

class Recorder extends "res://scripts/main.gd":
	func _layout():
		# Use the game's physical placement calculation, changing only the
		# destination from the topmost OS window to a fixed recording viewport.
		var size_px:=Vector2i(1920,1080)
		var fit:=_layout_metrics(size_px,100,1,show_panel)
		desk_width=fit.desk
		width=fit.logical.x
		var spot:=_placement(Rect2i(Vector2i.ZERO,size_px),fit.pixels,fit.logical,desk_width,Vector2(0.55,0.16))
		top=spot.strip.y
		panel_x=width-864
		panel_y=spot.panel_y
		dock_edge=spot.strip.x+desk_width
		stage.position=Vector2(spot.strip)
		_configure()
		hits.clear()
		hover=""
		queue_redraw()

class Tap extends Node2D:
	var t:=0.
	func show_at(p:Vector2):
		position=p
		t=1.
	func _draw():
		if t>0.:
			var radius:=20.*(1.-t)+6.
			draw_arc(Vector2.ZERO,radius,0,TAU,52,Color(1.,.99,.87,t*.91),4.,true)
			draw_arc(Vector2.ZERO,radius,0,TAU,52,Color(.74,.38,.01,t*.96),2.,true)

func _init():
	if "--verify" not in OS.get_cmdline_user_args() or dst.is_empty():
		quit(2)
		return
	_run.call_deferred()

func _check(ok:bool,msg:String):
	if not ok:
		printerr(msg)
		valid=false

func _click(key:String):
	_check(game.hits.has(key),"missing control "+key)
	if game.hits.has(key):
		var p:Vector2=game.hits[key].get_center()
		_check(game._hit(p)==key,"missed control "+key)
		taps.show_at(p+game.position)
	game._activate(key)

func _slot(id:int) -> String:
	return "actor%d"%game.cfg.cast.find(id)

func _birth(id:int,fresh:bool):
	_check(fresh,"expected a discovery")
	marks[id]=true
	var a=s._buddies[game.cfg.cast.find(id)]
	# Each newcomer has a free space to land; other positions are unaffected.
	a.x={15:337.,2:557.,7:144.,5:415.}[id]
	a.target=a.x
	a.direction=-1 if a.x>305. else 1
	a.wait=80.
	a.size=a.get_meta("natural_size")
	s._pose(a)
	game.note_time=1.1

func _run():
	var proof:bool="--proof" in OS.get_cmdline_user_args()
	var zone:=SubViewport.new()
	zone.size=HD
	zone.size_2d_override=VIEW
	zone.size_2d_override_stretch=true
	zone.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(zone)
	var paper:=ColorRect.new()
	paper.size=VIEW
	paper.color=Color("f0e7d8")
	zone.add_child(paper)
	game=Recorder.new()
	game.set_meta("external_test",true)
	game.position=Vector2(24,24)
	zone.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.note_time=0.
	game.cfg.mute=true
	game.cfg.limit=6
	s=game.stage
	s.set_process(false)
	s.set_process_input(false)
	s.silent=true
	s._rng.seed=3119
	s.sync_cast([],[])
	s.furniture_positions={"8":0.}
	game._sync_cast()
	game.model.printed.connect(_birth)
	taps=Tap.new()
	zone.add_child(taps)
	for a in s._buddies:
		a.x=223. if a.id==0 else 487.
		a.target=a.x
		a.direction=1 if a.id==0 else -1
		a.wait=90.
		s._pose(a)
	_check(game.cfg.cast==[0,9] and game.model.preview()==15,"starter preview")
	_check(game.top==0 and game.panel_y==200,"panel below actors")
	DirAccess.make_dir_recursive_absolute(dst.path_join("frames13"))
	await process_frame
	await RenderingServer.frame_post_draw
	var sequence:={114:"book",149:"route1",218:"book",236:"route3",297:"parent0",318:"choose7",329:"parent1",349:"choose7",451:"pg7",464:"frog",478:"feel_happy",546:"feel_angry",603:"chicken",618:"feel_lazy",664:"collapse",688:"watch",714:"start"}
	var frog:bool=false
	var chicken:bool=false
	for frame in N:
		if sequence.has(frame):
			var key:String=sequence[frame]
			if key=="frog":key=_slot(0)
			if key=="chicken":key=_slot(9)
			_click(key)
		for when in sequence:
			if when-frame in range(1,9):
				var name:String=sequence[when]
				if name=="frog":name=_slot(0)
				if name=="chicken":name=_slot(9)
				game.hover=name if game.hits.has(name) else ""
		var dt:=1./30.
		# Advance the actual machine clock for four recipe demonstrations.
		# All animations and the focus timer run at normal speed.
		for interval in [[0,75],[149,187],[236,269],[349,400]]:
			if frame>=interval[0] and frame<=interval[1]:
				dt=(game.model.copy_seconds_left()+0.000001)/(interval[1]+1-frame)
		game.model.tick(dt)
		game.note_time-=1./30.
		game._configure()
		s._process(1./30.)
		if frame==368:_check(game.d.source==7 and game.d.partner==7 and game.model.preview()==5,"double poo recipe")
		if frame==423:_check(game.d.last_id==5 and s._buddies.size()==6,"puppy arrival")
		if frame==480: frog=s.mood_of(game.cfg.cast.find(0))=="happy"
		if frame==553: frog=frog and s.mood_of(game.cfg.cast.find(0))=="angry"
		if frame==620: chicken=s.mood_of(game.cfg.cast.find(9))=="lazy"
		if frame==702:_check(game.panel_y==200 and game.page==1 and game.top==0,"open timer below pets")
		if frame==810:
			_check(game.d.phase=="focus" and s._quiet,"focus did not activate")
			for b in s._buddies:_check(b.focus_weight>.94,"focus actor "+str(b.id))
		taps.t=maxf(taps.t-.088,0.)
		taps.queue_redraw()
		game.queue_redraw()
		if proof and frame not in SAMPLE and not sequence.has(frame+1): continue
		await process_frame
		await RenderingServer.frame_post_draw
		if not proof or frame in SAMPLE:
			var img:=zone.get_texture().get_image()
			if frame in [0,420]:
				# Both parents and the new arrival contain saturated gold pixels.
				for x in ([280,440,740] if frame==420 else [280,440]):
					var count:=0
					for u in range(x-32,x+32,2):
						for v in range(103,208,2):
							var color:=img.get_pixel(roundi((24+u)*1.5),roundi((224+v)*1.5))
							if color.r-color.b>.25: count+=1
					_check(count>128,"missing preview sprite x="+str(x)+" at frame "+str(frame))
			if img.save_png(dst.path_join("frames13/%04d.png"%frame))!=OK:
				printerr("PNG output failure at ",frame)
				quit(1)
				return
	_check(frog and chicken,"mood changes")
	_check(marks.keys()==[15,2,7,5],"recipe progression")
	print("1.3, ",N," ticks. Offscreen: ",zone.size,". New discoveries: ",marks.keys(),". Moods, upper strip and focus: ",valid)
	zone.free()
	quit(0 if valid else 1)
