extends SceneTree

# Opt-in regression test for the Windows release helper. The caller must supply
# a new, empty folder so no existing save or desktop flags can be touched.
var game
var failures:=0
var frames:=0
var longest_frame:=0
var moved_open:=0.
var moved_folded:=0.
var detected:=0
var tray_opens:=0

func _init():
	run.call_deferred()

func check(condition:bool,description:String):
	if not condition:
		printerr("FAIL: ",description)
		failures+=1

func observe(ms:int):
	var now:=Time.get_ticks_msec()
	var end:=now+ms
	var pet=game.stage._buddies[2]
	while now<end:
		var before:=Vector2(pet.x,pet.floor_y)
		await process_frame
		var travel:=before.distance_to(Vector2(pet.x,pet.floor_y))
		if game.show_panel:moved_open+=travel
		else:moved_folded+=travel
		longest_frame=maxi(longest_frame,Time.get_ticks_msec()-now)
		now=Time.get_ticks_msec()
		frames+=1

func try_real_contact() -> bool:
	# Approach a free edge of a real icon. No OS mouse or keyboard input.
	var stage=game.stage
	var b=stage._buddies[0]
	var radius:float=b.size.x*.40
	for r:Rect2 in stage.roam_icons:
		var y:=r.get_center().y
		var foot:float=y+b.size.y*.48
		if foot<stage._top_edge(b) or foot>stage._ground-5.:continue
		for side in [1.,-1.]:
			var edge:=r.end.x if side>0. else r.position.x
			var start:float=edge+side*(radius+17.)
			if start<stage._fit_x(b,0.) or start>stage._fit_x(b,stage._right):continue
			if stage.dock_block.grow(75.).has_point(Vector2(start,y)):continue
			var clear:=true
			for item:Rect2 in stage.roam_icons:
				if item==r:continue
				if item.grow(radius+4.).has_point(Vector2(start,y)):
					clear=false
					break
			if not clear:continue
			for j in [1,2]:
				var other=stage._buddies[j]
				other.x=stage._width*(.70 if start<stage._width*.5 else .30)
				other.target=other.x
				other.floor_y=stage._height*(.28 if j==1 else .72)
				other.goal_y=other.floor_y
				other.wait=30.
				stage._pose(other)
			b.x=start
			b.floor_y=foot
			b.goal_y=foot
			b.target=r.get_center().x
			b.vx=0.
			stage._pose(b)
			var deadline:=Time.get_ticks_msec()+2000
			while Time.get_ticks_msec()<deadline and b.icon_grace<=0.:await process_frame
			print("Real icon bounce: travel=",absf(start-b.x),", rebound=",b.vx*side,", lift=",b.vy)
			return b.icon_grace>0. and b.vx*side>0. and b.vy>0. and absf(b.x-start)>5.
	return false

func run():
	var folder:=OS.get_environment("MILKYFROG_VERIFY").replace("\\","/")
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless" or "--test-roaming" not in OS.get_cmdline_user_args() or not folder.is_absolute_path() or not folder.get_file().begins_with("roam-") or not DirAccess.dir_exists_absolute(folder) or DirAccess.get_files_at(folder).size()>0 or DirAccess.get_directories_at(folder).size()>0:
		quit(2)
		return
	game=load("res://main.tscn").instantiate()
	game.profile=folder+"/"
	root.add_child(game)
	game.cfg.mute=true
	game.cfg.fullscreen=false
	game.cfg.scale=175
	game.d.auto_print=false
	game.d.counts[6]=3
	game.cfg.cast=[6,6,6]
	game.cfg.cast_traits=[0,0,0]
	game.d.owned.append(7)
	game.note_time=0.
	game._flag()
	game._goto(6)
	game._activate("space3")
	game.d.placed=[7]
	game._sync_cast()
	var stage=game.stage
	stage._next_story=120.
	for b in stage._buddies:b.wait=20.
	game._activate("behind")
	game._fold()
	check(game.icon_watch and game.cfg.behind and stage._buddies.size()==3 and stage._furniture==[7],"three beans and a desk")
	var deadline:=Time.get_ticks_msec()+5500
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if game.desk_ready and not stage.roam_icons.is_empty():break
	detected=stage.roam_icons.size()
	print("Desktop helper ready=",game.desk_ready,", visible icon rectangles=",detected,", zoom=",game.cfg.scale,", client=",root.size)
	check(game.desk_ready and FileAccess.file_exists(folder.path_join("icons.txt")),"native helper publishes geometry")
	if detected>0:check(await try_real_contact(),"real desktop icon collision")
	else:print("No visible icons on this display. Skipping real contact.")
	var started:=Time.get_ticks_msec()
	var direction:=1.
	var runner=stage._buddies[2]
	# Keep all three rolling while the real helper switches windows. The
	# tray request has the same effect as double-clicking this game's icon.
	for turn in 14:
		var before:bool=game.cfg.behind
		for pet in stage._buddies:
			if pet.prop>=0:stage._leave_prop(stage._visitor_slot(pet))
			stage._stop_idle(pet)
			pet.wait=12.
			pet.target=stage._width*(.84 if pet.x<stage._width*.5 else .16)
			pet.goal_y=stage._height*(.80 if pet.floor_y<stage._height*.5 else .20)
		runner.goal_y=stage._height*(.24 if direction>0. else .85)
		direction=-direction
		if before:
			game._touch_file("show.req")
			deadline=Time.get_ticks_msec()+2500
			while Time.get_ticks_msec()<deadline and not game.tray_front:await process_frame
			check(game.tray_front and game.show_panel,"tray restores menu %d"%turn)
			if game.tray_front:tray_opens+=1
			if not game.show_panel:game._goto(6)
		else:game._goto(6)
		await observe(420)
		game._activate("behind")
		await observe(540)
		check(game.cfg.behind!=before and not game.tray_front,"layer switched %d"%turn)
		game._fold()
		await observe(910)
		check(OS.is_process_running(game.tray_pid) and game.desk_ready,"helper remained alive %d"%turn)
		check(game.cfg.behind==FileAccess.file_exists(folder.path_join("desktop.flag")),"desktop flag matches %d"%turn)
		check(root.mode==Window.MODE_WINDOWED and root.visible,"visible window %d"%turn)
		if detected>0:check(not stage.roam_icons.is_empty(),"icons retained after switch %d"%turn)
		if turn%4==1:print("Layer cycle ",turn+1,"/14, helper=",game.desk_ready,", icons=",stage.roam_icons.size())
	check(moved_open>80. and moved_folded>80.,"rolling with menu open and closed")
	print("14 layer switches, tray opens=",tray_opens,", motion open/folded=",moved_open,"/",moved_folded,", sampled frames=",frames,", longest sampled frame ms=",longest_frame,", cycle ms=",Time.get_ticks_msec()-started)
	game._goto(6)
	game._activate("icon_bounce")
	for frame in 60:
		await process_frame
		if not FileAccess.file_exists(folder.path_join("icons.txt")):break
	check(not game.icon_watch and game.stage.roam_icons.is_empty() and not FileAccess.file_exists(folder.path_join("icons.txt")) and not FileAccess.file_exists(folder.path_join("roam.flag")),"icon monitoring cleaned up")
	game._activate("space1")
	print("Native roaming check: ",failures==0,", restored ",root.size,", failures=",failures)
	game._finish()
	if failures>0:quit(1)
