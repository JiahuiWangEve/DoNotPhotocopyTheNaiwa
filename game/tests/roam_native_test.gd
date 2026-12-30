extends SceneTree

# Opt-in regression test for the Windows release helper. The caller must supply
# a new, empty folder so no existing save or desktop flags can be touched.
var game
var failures:=0
var frames:=0
var longest_frame:=0
var moved_open:=0.
var moved_folded:=0.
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

func check_no_icon_files(folder:String):
	for name in ["roam.flag","icons.txt"]:
		check(not FileAccess.file_exists(folder.path_join(name)),"unexpected desktop icon file: "+name)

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
	check(game.model.unlock_space(3),"unlock desktop roaming")
	game._goto(3)
	game._activate("shop_scenes")
	game._activate("space3")
	game.d.placed=[7]
	game._sync_cast()
	var stage=game.stage
	stage._next_story=120.
	for b in stage._buddies:b.wait=20.
	game._activate("behind")
	game._fold()
	check(stage._roam and game.cfg.behind and stage._buddies.size()==3 and stage._furniture==[7],"three beans and a desk")
	var deadline:=Time.get_ticks_msec()+5500
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if game.desk_ready:break
	print("Desktop helper ready=",game.desk_ready,", zoom=",game.cfg.scale,", client=",root.size)
	check(game.desk_ready,"native helper ready in desktop mode")
	check_no_icon_files(folder)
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
		check_no_icon_files(folder)
		if turn%4==1:print("Layer cycle ",turn+1,"/14, helper=",game.desk_ready)
	check(moved_open>80. and moved_folded>80.,"rolling with menu open and closed")
	print("14 layer switches, tray opens=",tray_opens,", motion open/folded=",moved_open,"/",moved_folded,", sampled frames=",frames,", longest sampled frame ms=",longest_frame,", cycle ms=",Time.get_ticks_msec()-started)
	game._goto(3)
	game._activate("shop_scenes")
	game._activate("space1")
	check(not stage._roam,"left full desktop roaming")
	check_no_icon_files(folder)
	print("Native roaming check: ",failures==0,", restored ",root.size,", failures=",failures)
	game._finish()
	if failures>0:quit(1)
