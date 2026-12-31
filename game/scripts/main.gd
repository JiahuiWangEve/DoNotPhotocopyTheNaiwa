extends "res://scripts/panel.gd"

const Stage = preload("res://scripts/stage.gd")
const AlbumReplay = preload("res://scripts/album_replay.gd")
const Chimes = preload("res://scripts/chimes.gd")
var chimes := Chimes.new()
var clock_ms := 0
var refresh_time := 0.0
var save_time := 0.0
const ZOOM_STEPS := [70,80,90,100,110,120,130,140,150,160,175,200,225,250,275,300,325,350,375,400]
var actual_scale := 1.0
var folded_scale := 1.0
var drag_window := false
var drag_origin:=Vector2.ZERO
var drag_point := Vector2i.ZERO
var work_area := Rect2i()
var step_hold := ""
var step_delay := 0.0
var helper := ""
var handle := ""
var session_owner := false
var testing := false
var shutting_down := false
var taking_shot := false
var _pending_photos:={}
var session_generation := 0
var reward_notice := false
var reward_actor:=18
var desk_width := 864
var tray_pid := -1
var tray_front := false
var profile := "user://"
var profile_dir := ""
var screen_refresh := 0.
var desktop_stage:Stage
var _was_topmost:=false
var _release_pending:=false
const ROAM := 3

func _ready():
	if updater.install_requested():
		shutting_down=true
		get_tree().quit(updater.install())
		return
	testing = "--verify" in OS.get_cmdline_user_args()
	if "--test-profile" in OS.get_cmdline_user_args(): profile="user://test_profile/"
	profile_dir=ProjectSettings.globalize_path(profile).trim_suffix("/")
	DirAccess.make_dir_recursive_absolute(profile_dir)
	get_tree().auto_accept_quit = false
	get_viewport().transparent_bg = true
	get_window().title = "Milkyfrog · 请勿复印奶蛙"
	helper=OS.get_executable_path().get_base_dir().path_join("MilkyDesk.exe")
	if OS.has_feature("editor"):
		helper=ProjectSettings.globalize_path("res://../dist/MilkyDesk.exe").simplify_path()
	if not testing and not _single():
		shutting_down=true
		get_tree().quit()
		return
	setup_fonts()
	atlas.setup()
	if OS.get_name()=="Windows" and DisplayServer.get_name()!="headless":
		DisplayServer.set_native_icon("res://assets/milky-icon.ico")
	var offline:int = model.setup("" if testing else profile+"milkyfrog.json")
	inbox.bind(model)
	d = model.data
	cfg = d.ui
	var first := not cfg.has("panel")
	cfg.merge({"behind":false,"cast_traits":[0,0]})
	cfg.merge({"scale":100,"space":1,"limit":5,"screen":maxi(0,DisplayServer.get_primary_screen()),"mute":false,"fullscreen":true,"quiet":true,"newpet":true,"cast":[0,9],"album":[],"stories":[],"panel":true,"x":1.0,"y":1.0})
	for k in ["scale","space","limit","screen"]: cfg[k]=int(cfg[k])
	cfg.scale=clampi(cfg.scale,ZOOM_STEPS.front(),ZOOM_STEPS.back())
	if cfg.space not in [0,1,ROAM]: cfg.space=1
	cfg.merge({"limits":{"0":cfg.limit,"1":cfg.limit,"3":model.DEFAULT_ROAM_LIMIT},"hide_ui":false})
	cfg.limit=clampi(int(cfg.limits[str(cfg.space)]),1,model.cast_limit_for(cfg.space))
	if d.playground_owned and not cfg.has("play_limit"):cfg.play_limit=mini(model.MAX_PLAY_CAST,cfg.limit)
	cfg.screen=clampi(cfg.screen,0,maxi(0,DisplayServer.get_screen_count()-1))
	_restore_cast(offline)
	show_panel=cfg.panel
	selected=d.source
	add_child(chimes)
	if not cfg.get("furniture_positions") is Dictionary:
		cfg.furniture_positions = {}
	stage=_make_stage()
	model.printed.connect(_printed)
	model.phase_changed.connect(_phase_changed)
	if d.phase in ["extra","ready"] and not dock_hidden():
		quick.opened=true
		_clear_timer_cards()
	if not testing:
		DirAccess.make_dir_recursive_absolute(profile_dir.path_join("album"))
		_desktop()
	_stats()
	_layout()
	_sync_cast()
	if not testing and profile=="user://":updater.cleanup()
	_update_pointer()
	clock_ms=Time.get_ticks_msec()
	if first: toast(tx("奶蛙和奶鸡正在繁育。点头像可以换亲本。","Your first pair is ready. Click either parent to swap."),7.0)
	elif model.migrated:
		var msg:=tx("番茄钟和纪念册已移到商店，原记录已保留。","Focus and Album moved to the shop. History kept.")
		if model.refunded>0: msg+=tx(" 已退回 %d 奶币。"," Refunded %d coins.")%model.refunded
		toast(msg,8.)
	elif offline>0:queue_redraw()
	if "--milkyfrog-update-failed" in OS.get_cmdline_user_args():
		update_status="restored"
		toast(tx("更新未完成，已恢复原版。","Update failed. Previous version restored."),6.)
	elif "--milkyfrog-updated" in OS.get_cmdline_user_args():
		update_status="updated"
	if not testing and profile=="user://" and not OS.has_feature("editor") and not has_meta("external_test"):
		if "--offline-start" not in OS.get_cmdline_user_args():_check_release.call_deferred(true)
	if testing and not has_meta("external_test"): _verify.call_deferred()

func _single() -> bool:
	var path := profile+"session.pid"
	if FileAccess.file_exists(path):
		var other:=int(FileAccess.get_file_as_string(path))
		var active:=OS.execute(helper,["existing",profile_dir])==0 if FileAccess.file_exists(helper) else OS.is_process_running(other)
		if other>0 and other!=OS.get_process_id() and active:
			_touch_file("show.req")
			return false
	session_owner=true
	_touch_file("session.pid",str(OS.get_process_id()))
	return true

func _touch_file(file:String,content:="1"):
	var f:=FileAccess.open(profile+file,FileAccess.WRITE)
	if f:
		f.store_string(content)
		f.close()

func _remove(file:String):
	var file_path:=profile+file
	if FileAccess.file_exists(file_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))

func _flag():
	if testing: return
	if cfg.fullscreen and not playground: _remove("noauto.flag")
	else: _touch_file("noauto.flag")

func _window_layer():
	if testing:return
	# The tray can temporarily bring the controls forward. Folding them
	# restores the player's desktop layer without changing the saved choice.
	var behind:bool=cfg.behind and not tray_front and not playground and not release_open
	if get_window().always_on_top==behind:get_window().always_on_top=not behind
	if behind:_touch_file("desktop.flag")
	else:_remove("desktop.flag")

func _startup_command(command:String) -> int:
	# Never read or change login items from a development build, probe or test profile.
	if testing or profile!="user://" or OS.has_feature("editor") or has_meta("external_test"):
		return Startup.UNAVAILABLE
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless":
		return Startup.UNAVAILABLE
	if not FileAccess.file_exists(helper) or OS.get_executable_path().get_file().to_lower()!="milkyfrog.exe":
		return Startup.FAILED
	var result:=OS.execute(helper,["startup",command])
	return result if result in [Startup.ON,Startup.OFF,Startup.MOVED,Startup.CONFLICT] else Startup.FAILED

func _startup_clicked(update_path:bool):
	if not show_panel or page!=6:return
	var shown:=startup_state
	startup_state=_startup_command("status")
	var message:=""
	if shown!=startup_state:
		message=tx("启动项状态已刷新，请重新选择。","Startup status changed. Please choose again.")
	elif update_path and shown==Startup.MOVED:
		startup_state=_startup_command("update")
		message=tx("开机自启动已改为当前位置。","Startup now uses this copy of Milkyfrog.") if startup_state==Startup.ON else tx("未能更新启动路径。","Could not update the startup path.")
	elif not update_path and shown in [Startup.OFF,Startup.ON,Startup.MOVED]:
		var enable:=shown==Startup.OFF
		startup_state=_startup_command("enable" if enable else "disable")
		if enable and startup_state==Startup.ON:
			message=tx("已开启，下次登录 Windows 时启动。","Milkyfrog will open at your next Windows sign-in.")
		elif not enable and startup_state==Startup.OFF:
			message=tx("已关闭开机自启动。","Start at login is off.")
		else:
			message=tx("启动项已变化，请重新选择。","Startup changed. Please choose again.")
	match startup_state:
		Startup.UNAVAILABLE:
			message=tx("请在 Windows 正式版中设置开机自启动。","Use the Windows release to manage startup.")
		Startup.CONFLICT:
			message=tx("启动文件夹已有同名快捷方式，未改动。","Another Milkyfrog shortcut exists in Startup. Left unchanged.")
		Startup.FAILED:
			message=tx("启动项不可用，请检查程序文件和启动文件夹权限。","Check the game files and access to your Windows Startup folder.")
	if not message.is_empty():toast(message,4.)

func _desktop():
	if OS.get_name()!="Windows" or DisplayServer.get_name()=="headless": return
	if not FileAccess.file_exists(helper): return
	_remove("desk.visibility")
	_remove("study.pause")
	_remove("hide.req")
	_remove("show.req")
	_remove("desk.cmd")
	_flag()
	_window_layer()
	handle=str(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))
	tray_pid=OS.create_process(helper,[handle,profile_dir])

func _messages():
	if testing or tray_pid<=0: return
	if FileAccess.file_exists(profile+"desk.cmd"):
		var msg:=FileAccess.get_file_as_string(profile+"desk.cmd")
		_remove("desk.cmd")
		if msg=="quit": _finish()
		elif msg=="open":
			if release_open:return
			if playground:_leave_playground()
			if cfg.behind:
				tray_front=true
				_window_layer()
			_goto(page)
	desk_ready=FileAccess.file_exists(profile+"desk.ready") and FileAccess.get_file_as_string(profile+"desk.ready")==handle

func _stats():
	week=model.week() if d.focus_owned else []
	if history.opened:history.refresh(model)

static func _layout_metrics(available:Vector2i, zoom:int, space:int, _expanded:bool) -> Dictionary:
	# Only pets use this logical canvas. The panel and widget are arranged
	# independently in work-area pixels, so opening them never resizes pets.
	var wanted:=clampi(zoom,ZOOM_STEPS.front(),ZOOM_STEPS.back())*0.01
	var factor:=minf(wanted,minf(available.x/864.,available.y/(710. if space==ROAM else 200.)))
	var logical:=Vector2i(864,200)
	var pixels:=Vector2i((Vector2(logical)*factor).round()).min(available)
	if space==ROAM:
		logical=Vector2i((Vector2(available)/factor).round())
		pixels=available
	elif space==0:
		logical.x=maxi(864,floori(available.x/factor+0.000001))
		pixels.x=available.x
	return {"factor":factor,"folded":factor,"desk":logical.x,"logical":logical,"pixels":pixels}

static func _anchored_position(area:Rect2i, pixels:Vector2i, anchor:Vector2) -> Vector2i:
	var free:=(area.size-pixels).max(Vector2i.ZERO)
	return area.position+Vector2i((Vector2(free)*anchor.clamp(Vector2.ZERO,Vector2.ONE)).round())

func _make_stage(masks:Dictionary={}) -> Stage:
	var scene:=Stage.new()
	scene.social.enabled=not testing
	scene.process_priority=-1
	add_child(scene)
	scene.expressions=atlas.expressions
	scene.playground=playground
	scene.set_furniture_layout(cfg.playground_layout.positions if playground else cfg.furniture_positions)
	scene.furniture_moved.connect(_save_layout)
	if playground:scene.z_index=-1
	else:scene.choose_source.connect(_use)
	scene.setup(atlas.pets,atlas.props,atlas.printer,ui_font,masks)
	scene.touched.connect(_touched)
	scene.story.connect(_story)
	scene.encounter.connect(_encounter)
	return scene

func _enter_playground():
	if playground or not d.playground_owned:return
	_stop_replay()
	drag_window=false
	step_hold=""
	note_time=0.
	playground=true
	play_tab_time=6.
	play_shelf=false
	play_item=-1
	show_panel=false
	desktop_stage=stage
	desktop_stage.hide()
	desktop_stage.process_mode=Node.PROCESS_MODE_DISABLED
	stage=_make_stage(desktop_stage._alpha_cache)
	var win:=get_window()
	_was_topmost=win.always_on_top
	_flag()
	_window_layer()
	_update_pointer()
	win.always_on_top=false
	win.current_screen=cfg.screen
	win.mode=Window.MODE_FULLSCREEN
	_layout()
	_sync_cast()
	win.grab_focus()
	_update_pointer()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func _leave_playground():
	if not playground:return
	if stage.drag_prop_active:_save_layout()
	play_item=-1
	play_shelf=false
	play_tab_time=0.
	hits.clear()
	stage.hide()
	stage.process_mode=Node.PROCESS_MODE_DISABLED
	stage.queue_free()
	stage=desktop_stage
	desktop_stage=null
	stage.process_mode=Node.PROCESS_MODE_INHERIT
	stage.show()
	playground=false
	show_panel=cfg.panel
	if show_panel and page==4:_load_photo()
	note_time=0.
	var win:=get_window()
	win.mode=Window.MODE_WINDOWED
	win.always_on_top=_was_topmost
	_layout()
	_sync_cast()
	_flag()
	_window_layer()
	_update_pointer()

func _play_input_block()->Rect2:
	# The stage gets input before its parent. A pending drop must never
	# pick up a pet or the piece of furniture underneath the preview.
	if play_item>=0:return Rect2(0,0,width,top+200)
	return _play_bounds()

func _play_shelf_changed():
	hits.clear()
	stage.ui_block=_play_input_block()
	queue_redraw()

func _toggle_shelf():
	if stage._held!=null or stage.drag_prop_index>=0:return
	play_item=-1
	play_shelf=not play_shelf
	play_tab_time=0. if not play_shelf else 2.
	_play_shelf_changed()

func _place_play_item(point:Vector2):
	var placed:Array=cfg.playground_layout.placed
	if play_item not in d.owned or placed.size()>=model.MAX_FURNITURE:return
	var rect:Rect2=stage.placement_box(play_item,point)
	var relative:=rect.get_center()/Vector2(width,top+200)
	placed.append(play_item)
	var key:String=stage._prop_keys(placed).back()
	cfg.playground_layout.positions[key]=[relative.x,relative.y]
	play_item=-1
	_sync_cast()
	_play_shelf_changed()
	_save_layout()

func _store_play_item(id:int):
	var placed:Array=cfg.playground_layout.placed
	var slot:=placed.rfind(id)
	if slot<0:return
	cfg.playground_layout.positions.erase(stage._prop_keys(placed)[slot])
	placed.remove_at(slot)
	_sync_cast()
	queue_redraw()
	_save_layout()

func _play_input(event:InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_B:_toggle_shelf()
		elif event.keycode==KEY_F8:_leave_playground()
		elif event.keycode==KEY_ESCAPE:
			if play_item>=0:
				play_item=-1
				_play_shelf_changed()
			elif play_shelf:_toggle_shelf()
			else:_leave_playground()
		else:return
	elif event is InputEventMouseMotion:
		if play_item<0:return
		play_point=event.position
		queue_redraw()
	elif event is InputEventMouseButton:
		var id:=_hit(event.position)
		var inside:=_play_bounds().has_point(event.position)
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			if play_item>=0:
				play_item=-1
				_play_shelf_changed()
			elif id.begins_with("play_prop"):_store_play_item(int(id.trim_prefix("play_prop")))
			elif play_shelf:_toggle_shelf()
			else:_leave_playground()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if play_item>=0 and not inside:
				# Both dragging a thumbnail out and clicking a destination work.
				_place_play_item(event.position)
			elif not event.pressed or not inside:return
			elif id in ["play_open","play_close"]:_toggle_shelf()
			elif id.begins_with("play_prop") and cfg.playground_layout.placed.size()<model.MAX_FURNITURE:
				var chosen:=int(id.trim_prefix("play_prop"))
				play_item=-1 if chosen==play_item else chosen
				play_point=event.position
				_play_shelf_changed()
		else:return
	else:return
	get_viewport().set_input_as_handled()

func _screen_area(screen:int)->Rect2i:
	if playground:return Rect2i(DisplayServer.screen_get_position(screen),DisplayServer.screen_get_size(screen))
	return DisplayServer.screen_get_usable_rect(screen)

func _layout():
	cfg.screen=clampi(cfg.screen,0,maxi(0,DisplayServer.get_screen_count()-1))
	work_area=_screen_area(cfg.screen)
	if work_area.size.x<100 or work_area.size.y<100:work_area=Rect2i(0,0,1366,768)
	var win:=get_window()
	var client:=work_area.size
	# A work-area sized borderless window is treated as maximized on Windows.
	if not playground and OS.get_name()=="Windows":client.y-=1
	var fit:=_layout_metrics(client,cfg.scale,ROAM if playground else cfg.space,false)
	actual_scale=fit.factor
	folded_scale=fit.folded
	desk_width=fit.desk
	top=fit.logical.y-200
	stage.z_index=-1
	view_offset=Vector2.ZERO
	if playground:
		width=fit.logical.x
		win.content_scale_size=fit.logical
		stage.position=Vector2.ZERO
		stage.scale=Vector2.ONE
	else:
		stage.scale=Vector2(fit.pixels)/Vector2(fit.logical)
		stage.position=Vector2(_anchored_position(Rect2i(Vector2i.ZERO,client),fit.pixels,windows.strip_anchor(cfg)))
		windows.arrange(cfg,Vector2(client),Rect2(stage.position,Vector2(fit.pixels)),d.focus_owned and d.phase!="idle")
		_desktop_view()
		_metrics()
	_configure()
	hits.clear()
	hover=""
	queue_redraw()

func _desktop_view():
	# While idling in a strip, submit only the part of a high-DPI screen
	# needed for the actors, dock and notification. Grow before a UI drag.
	var win:=get_window()
	var bounds:=Rect2(Vector2.ZERO,windows.area)
	if not show_panel and not drag_window and cfg.space!=ROAM:
		var padding:=36. if dock_hidden() else 102.*clampf(windows.dock_zoom,1.,1.7)+10.
		var occupied:=windows.strip.grow_individual(3,padding,3,padding)
		if not dock_hidden():
			var room:=windows.dock.grow_individual(2,32.*windows.dock_zoom+88,2,88)
			var side:=minf(1.7,maxf(1.,windows.dock_zoom))*320.+20.
			if windows.dock.get_center().x>=bounds.size.x*.5:room=room.grow_side(SIDE_LEFT,side)
			else:room=room.grow_side(SIDE_RIGHT,side)
			occupied=occupied.merge(room)
		bounds=bounds.intersection(occupied)
	view_offset=bounds.position.floor()
	stage.position=windows.cast_origin()-view_offset
	var client:=Vector2i(bounds.end.ceil()-view_offset)
	width=client.x
	if win.mode==Window.MODE_MAXIMIZED:win.mode=Window.MODE_WINDOWED
	if win.content_scale_size!=client:win.content_scale_size=client
	if win.size!=client:win.size=client
	var origin:=work_area.position+Vector2i(view_offset)
	if win.position!=origin:win.position=origin

func _stage_rect(r:Rect2)->Rect2:
	return Rect2((r.position-stage.position)/stage.scale,r.size/stage.scale)

func _configure():
	var quiet:bool=cfg.quiet and d.phase in ["focus","extra"] and not d.paused
	if quiet and album_replay:_stop_replay()
	stage.silent=cfg.mute or d.phase in ["focus","extra"]
	stage.partner_id=d.partner if d.mode==1 else -1
	stage.drop_slot=next_parent
	var roam:bool=playground or cfg.space==ROAM
	var gutter:float=0. if roam else windows.gutter()/stage.scale.x
	stage.configure(desk_width,top+200 if roam else 200,d.lang,quiet,false,d.source,clampf(d.progress/model.duration(),0,1),roam,gutter)
	if playground:
		stage.ui_block=_play_input_block()
		return
	windows.set_timer(d.focus_owned and d.phase!="idle")
	stage.ui_block=_stage_rect(windows.panel.grow(2)) if show_panel else Rect2()
	stage.dock_block=_stage_rect(dock_rect().grow(2)) if not dock_hidden() else Rect2()
	stage.nursery_box=_stage_rect(avatar_rect()) if not dock_hidden() else Rect2()
	stage.notice_block=_stage_rect(_card_rect())

func _restore_cast(offline:int):
	# Each slot is one individual. Repeated species IDs are intentional.
	var saved:Array=[]
	var saved_traits:Array=[]
	var previous:Array=cfg.get("cast_traits",[])
	if cfg.cast is Array:
		for slot in cfg.cast.size():
			var value:Variant=cfg.cast[slot]
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT]: continue
			var id:=int(value)
			if value==id and id in model.ACTIVE and saved.count(id)<d.counts[id]:
				saved.append(id)
				var t:=int(previous[slot]) if slot<previous.size() else 0
				saved_traits.append(t if model.has_trait(id,t) else 0)
			if saved.size()>=model.MAX_ROAM_CAST: break
	cfg.cast=saved if not saved.is_empty() else model.STARTERS.duplicate()
	cfg.cast_traits=saved_traits
	_align_traits()
	if offline>0:
		var last:int=d.last_id
		_print_cast(last,d.counts[last]==1,offline)
	_welcome_reward()

func _welcome_reward()->bool:
	# The award is already in the collection. Auto-show follows the same
	# preference as other new arrivals, including on a returning save.
	if model.snail_pending:
		model.snail_pending=false
		reward_actor=model.SNAIL
		reward_notice=true
		var added:=_print_cast(model.SNAIL,true)
		if not model.reward_pending:return added
		model.reward_pending=false
		return _print_cast(model.REWARD,true) or added
	if not model.reward_pending:return false
	reward_actor=model.REWARD
	model.reward_pending=false
	reward_notice=true
	return _print_cast(model.REWARD,true)

func _print_cast(id:int,fresh:bool,copies:=1)->bool:
	if not cfg.newpet: return false
	if fresh and id not in cfg.cast:
		cfg.cast.push_front(id)
		cfg.cast_traits.push_front(0)
		if cfg.cast.size()>model.MAX_ROAM_CAST: _remove_slot(cfg.cast.size()-1)
		return true
	var available:int=cfg.limit-cfg.cast.size()
	if available<=0: return false
	var exact:bool=d.mode==0 and id==d.source
	if not exact and id in cfg.cast: return false
	available=mini(available,d.counts[id]-cfg.cast.count(id))
	if available<=0:return false
	for _i in mini(available,copies if exact else 1):
		cfg.cast.append(id)
		cfg.cast_traits.append(0)
	return true

func _align_traits():
	if not cfg.has("cast_traits"):cfg.cast_traits=[]
	while cfg.cast_traits.size()<cfg.cast.size():cfg.cast_traits.append(0)
	if cfg.cast_traits.size()>cfg.cast.size():cfg.cast_traits.resize(cfg.cast.size())

func _remove_slot(slot:int):
	cfg.cast.remove_at(slot)
	cfg.cast_traits.remove_at(slot)

func _swap_trait(id:int,target:int,source:=-1)->bool:
	if not model.has_trait(id,target):return false
	var choices:=_trait_sources(id,target)
	if choices.is_empty():return false
	if source<0:
		if choices.size()>1:
			# Wait for an explicit choice. Neither the reserve list nor the
			# ordering of the active pets should decide who loses a trait.
			if id!=selected:return false
			trait_target=target
			note_time=0.
			hits.clear()
			queue_redraw()
			return true
		source=choices[0]
	if source not in choices:return false
	for slot in mini(cfg.limit,cfg.cast.size()):
		if cfg.cast[slot]!=id or cfg.cast_traits[slot]!=source:continue
		cfg.cast_traits[slot]=target
		# Change this individual in place, preserving its pose and activity.
		if slot<stage._buddies.size() and stage._buddies[slot].id==id:
			stage._buddies[slot].trait_id=target
		_sync_cast()
		return true
	return false

func _change_cast(id:int,adding:bool,trait_id:=-1):
	if not model.has_trait(id,maxi(0,trait_id)): return
	var active:Array=cfg.cast.slice(0,cfg.limit)
	if adding:
		var chosen:=maxi(0,trait_id)
		var full:bool=active.size()>=cfg.limit
		var exhausted:bool=active.count(id)>=d.counts[id]
		if full or exhausted:
			if trait_id>=0:
				if _swap_trait(id,chosen):return
				if cfg.limit==1 and active[0]!=id:
					_pin(id)
					cfg.cast_traits[0]=chosen
					_sync_cast()
					return
			toast(tx("已全部出场","All copies are out") if exhausted else tx("桌上满员了","Desk full"))
			return
		cfg.cast.append(id)
		cfg.cast_traits.append(chosen)
	else:
		var slot:=-1
		for index in active.size():
			if cfg.cast[index]==id and (trait_id<0 or cfg.cast_traits[index]==trait_id):
				slot=index
		if slot<0: return
		if cfg.cast.size()==1:
			toast(tx("桌上至少留一位同事吧！","Keep one pet at work."))
			return
		_remove_slot(slot)
	_sync_cast()

# Rebuild a short set of species only when the cast changes. Account whole
# intervals, not each sprite or each frame. No per-pet timestamps on disk.
var _company_ids:Array=[]
var _company_elapsed:=0.
var _away:=false

func _credit_company():
	if _company_elapsed<=0.:return
	for key in _company_ids:
		d.companions[key]=float(d.companions.get(key,0.))+_company_elapsed
	_company_elapsed=0.

func _count_company(seconds:float,hidden:bool):
	if hidden or _away or seconds>10.:
		_credit_company()
		return
	_company_elapsed+=seconds
	if _company_elapsed>=1.:_credit_company()

func _check_presence(elapsed:float):
	if testing:return
	var interrupt:=false
	if tray_pid>0 and (refresh_time<=0. or elapsed>2.):
		_away=FileAccess.file_exists(profile+"desk.visibility") and FileAccess.get_file_as_string(profile+"desk.visibility")!="0"
		if FileAccess.file_exists(profile+"study.pause"):
			interrupt=FileAccess.get_file_as_string(profile+"study.pause")==handle
			_remove("study.pause")
	if interrupt and d.phase not in ["idle","ready"] and not d.paused:
		d.paused=true
		quick.interrupted=true
		quick.opened=true
		quick.summary=false
		save_time=31.
		queue_redraw()

func _sync_cast():
	trait_target=-1
	while cfg.cast.size()>model.MAX_ROAM_CAST: cfg.cast.pop_back()
	if cfg.cast.is_empty(): cfg.cast.append(0)
	_align_traits()
	var cap:=scene_limit(-1) if playground else int(cfg.limit)
	_credit_company()
	_company_ids.clear()
	var current:Array=cfg.cast.slice(0,cap)
	for member in current:
		var key:=str(member)
		if not _company_ids.has(key):_company_ids.append(key)
	stage.sync_cast(current,cfg.playground_layout.placed if playground else d.placed,cfg.cast_traits.slice(0,cap))

func _save_layout():
	if not testing and not shutting_down: model.save()

func _pin(id:int):
	if id<0 or id>=d.counts.size() or d.counts[id]<=0: return
	var slot:int=cfg.cast.find(id)
	var chosen:=int(cfg.cast_traits[slot]) if slot>=0 else 0
	if slot>=0:_remove_slot(slot)
	cfg.cast.push_front(id)
	cfg.cast_traits.push_front(chosen)
	_sync_cast()

func _put_parent(id:int,slot:int):
	if slot==0:
		if not model.set_job(id,d.partner,d.mode):return
	elif not model.set_pair(0 if d.source not in model.BREEDABLE else d.source,id):return
	next_parent=1-slot if d.mode==1 else 0
	selecting=-1
	recipe_page=-1
	selected=id

func _use(id:int):
	if id not in model.ACTIVE or d.counts[id]<=0:return
	if id not in model.BREEDABLE or d.mode==0:
		if not model.set_job(id,d.partner,0):return
		next_parent=0
		selected=id
		toast(tx("原样复印","Clone")+"  ·  "+model.name_of(id))
	else:
		var slot:=next_parent
		_put_parent(id,slot)
		toast(tx("已放入亲本 ","Loaded parent ")+("A" if slot==0 else "B")+"  ·  "+model.name_of(id))
	_goto(0)

func _touched(id:int):
	d.touches[id]+=1
	if id!=0 and not cfg.mute and d.phase not in ["focus","extra"]: chimes.play_cue("tap")

func _printed(id:int,fresh:bool):
	var changed:=_print_cast(id,fresh)
	if _welcome_reward() or changed: _sync_cast()
	if d.phase!="focus" and d.phase!="extra":
		stage.celebrate(id)
		if not cfg.mute: chimes.play_cue("print")
		if not fresh:
			var count:=maxi(1,inbox.repeat_count(id))
			var number:=" ×%d"%count if count>1 else ""
			toast(tx("复印完成 · ","Copied · ")+model.name_of(id)+number+"   +%d"%(model.REPEAT_COINS*count),3.)
	queue_redraw()
	_stats()
	if not testing: model.save()

func _clear_timer_cards():
	for item in d.inbox:
		if item.kind in ["focus","break"]:item.pin=false

func _timer_action(id:String):
	if not d.focus_owned:return
	if id in ["watch","quick_menu"]:
		if quick.opened:quick.close()
		else:quick.opened=true
	elif id in ["quick_close","quick_close_done"]:
		quick.close()
	elif id in ["quick_details","quick_settings"]:
		quick.close()
		_goto(1)
		if id=="quick_details":
			history.handle(model,"history_open")
			history.handle(model,"history_runs")
	elif id in ["pause","watch_toggle","focus_tomato","quick_pause","quick_toggle"]:
		if d.phase=="ready":quick.opened=true
		elif d.phase!="idle":
			d.paused=not d.paused
			quick.interrupted=false
	elif id.begins_with("pace"):
		d.auto_next=id=="pace1"
		d.overtime=id=="pace0"
	else:
		quick.close()
		match id:
			"start","quick_start":model.start_focus()
			"break","quick_break":model.start_break()
			"skip":model.skip_timer()
			"stop","quick_end":
				model.stop_timer()
				if not model.study_book.undo.is_empty():quick.show_result(d)
			"quick_undo":model.study_book.resume(d)
	_clear_timer_cards()
	hits.clear()
	_configure()
	if not testing:model.save()
	queue_redraw()

func _phase_changed(_old:String):
	if not cfg.mute:chimes.play_cue("done")
	if not dock_hidden():
		_clear_timer_cards()
		quick.close()
		if d.phase=="idle" and _old=="focus":quick.show_result(d)
		else:quick.opened=true
		hits.clear()
	queue_redraw()

func _legacy_view(kind:String,story_id:int=-1) -> bool:
	# The newest matching picture wins. Never re-award a discovery or
	# repopulate photos already evicted by the album's 60-picture limit.
	for item in cfg.album:
		if not item is Dictionary:continue
		if not kind.is_empty():
			if item.get("encounter","")!=kind:continue
		elif item.has("encounter") or int(item.get("story",-1))!=story_id:continue
		return not item.get("closeup",false)
	return false

func _story(title:String,cast_ids:Array):
	if not d.album_owned: return
	var no:int=stage.last_story
	if no<0 or no>=stage.ACTS.size():return
	if no in cfg.stories and not _legacy_view("",no):return
	if testing and no not in cfg.stories:cfg.stories.append(no)
	if not testing: _take_picture(title,no,cast_ids)

func _encounter(kind:String,cast_ids:Array):
	if shutting_down or kind not in ENCOUNTER_TITLES:return
	var in_focus:bool=d.phase in ["focus","extra"]
	if kind=="gold" and not cfg.mute and not in_focus:chimes.play_cue("gold")
	var fresh:bool=model.discover_encounter(kind)
	if fresh:
		_save_layout()
		queue_redraw()
	var generation:=session_generation
	var title:=local(ENCOUNTER_TITLES[kind])
	if d.album_owned and not testing:
		# Fetch keeps one discovery and one reward. Its three visual endings
		# can be photographed independently, including simultaneous throws.
		var ending:=""
		var recorded_cast:=cast_ids.duplicate()
		if kind in ["fetch","purify","flop"] and not stage._photo_cast.is_empty():
			var event:Dictionary=stage.social.active.get(stage._photo_cast[0],{})
			if kind=="flop":
				# The dragged pet may have left the close-up before the shutter.
				if recorded_cast.size()==1 and event.has("driver"):recorded_cast.append(event.driver.id)
			elif kind=="purify":
				ending="healed" if event.get("heal",true) else "failed"
			else:
				var roll:float=event.get("roll",0.)
				ending="crash" if roll>=.95 else ("reverse" if roll>=.75 else "return")
		var new_fetch:bool=kind=="fetch" and not ending.is_empty() and not cfg.get("fetch_"+ending,false)
		if not d.encounters[kind] or new_fetch or _legacy_view(kind):
			await _take_picture(title,-1,recorded_cast,kind,ending)
	if fresh and not in_focus and not shutting_down and generation==session_generation:
		toast(title+tx("   +%d 奶币","   +%d coins")%model.ENCOUNTER_COINS,2.)

func toast(s:String,t:=3.5):
	note_time=t
	notice=s
	queue_redraw()

func _goto(i:int):
	quick.close()
	history.opened=false
	_stop_replay()
	if i!=page:settings_more=false
	if not PAGES.has(i): return
	trait_target=-1
	if not page_available(i):
		i=3
		shop_tab=Shop.TOOLS
	elif i==3 and page!=3:
		shop_tab=Shop.SCENES
	if reset_pending:_reset_prompt(false)
	selecting=-1
	recipe_page=-1
	family_pick=-1
	prop_pick=-1
	page=i
	show_panel=true
	cfg.panel=true
	_stats()
	if i==4: _load_photo()
	else:album_texture=null
	if i==6: startup_state=_startup_command("status")
	_layout()

func _fold():
	_stop_replay()
	album_texture=null
	trait_target=-1
	if reset_pending:_reset_prompt(false)
	if tray_front:
		tray_front=false
		_window_layer()
	show_panel=false
	cfg.panel=false
	note_time=0
	_layout()

func _take_picture(title:String,story_id:=-1,cast_ids:=[],encounter_id:="",ending:=""):
	if not d.album_owned or DisplayServer.get_name()=="headless":return
	var generation:=session_generation
	var automatic:=story_id>=0 or not encounter_id.is_empty()
	var img:Image
	if automatic:
		# Give simultaneous discoveries their own frame at the actual cue.
		# The regular desktop and its toolbar remain visible and interactive.
		var key:String=encounter_id+ending if story_id<0 else "story%d"%story_id
		if _pending_photos.has(key):return
		var view:SubViewport=stage.photo_frame(encounter_id)
		if view==null:return
		_pending_photos[key]=true
		add_child(view)
		await RenderingServer.frame_post_draw
		view.queue_free()
		if generation!=session_generation or shutting_down:return
		_pending_photos.erase(key)
		img=view.get_texture().get_image()
	else:
		if taking_shot:return
		taking_shot=true
		# A manual snapshot deliberately includes the whole game stage.
		note_time=0
		queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if generation!=session_generation or shutting_down:return
		var snap:=get_viewport().get_texture().get_image()
		var sx:=snap.get_width()/float(width)
		var sy:=snap.get_height()/float(get_window().content_scale_size.y)
		var crop:=Rect2i(roundi(stage.position.x*sx),roundi(stage.position.y*sy),floori(stage._right*sx*stage.scale.x),floori(stage._height*sy*stage.scale.y))
		taking_shot=false
		queue_redraw()
		img=snap.get_region(crop)
	var bounds:=img.get_used_rect()
	if not bounds.has_area():
		toast(tx("当前没有可拍的角色","No pets in frame"))
		return
	var padding:=maxi(8,roundi(bounds.size.y*.035)) if automatic else 3
	img=img.get_region(bounds.grow(padding).intersection(Rect2i(Vector2i.ZERO,img.get_size())))
	var stamp:=Time.get_datetime_string_from_system(false,true)
	var photo_id:=int(Time.get_unix_time_from_system()*1000)
	var folder:=profile_dir.path_join("album")
	while FileAccess.file_exists(folder.path_join(str(photo_id)+".png")):
		photo_id+=1
	var file_name:=str(photo_id)+".png"
	var path:=folder.path_join(file_name)
	if testing:
		print("PHOTO OK ",img.get_size())
	elif img.save_png(path)==OK:
		var item:={"file":file_name,"title":title,"date":stamp,"story":story_id,"actors":cast_ids}
		if automatic:item.closeup=true
		if story_id>=0 and story_id not in cfg.stories:cfg.stories.append(story_id)
		if not encounter_id.is_empty():
			item.encounter=encounter_id
			d.encounters[encounter_id]=true
			if not ending.is_empty():
				item.ending=ending
				if encounter_id=="fetch":cfg["fetch_"+ending]=true
		cfg.album.push_front(item)
		if cfg.album.size()>60:
			var old:Dictionary=cfg.album.pop_back()
			if str(old.file).get_basename().is_valid_int() and str(old.file).ends_with(".png"): _remove("album/"+str(old.file))
		# New, unrelated desktop discoveries shouldn't interrupt playback.
		if album_replay and album_index+1<cfg.album.size():
			album_index+=1
			queue_redraw()
		else:
			album_index=0
			# Keep the PNG on disk until its album page is visible.
			if show_panel and page==4:_load_photo()
			else:album_texture=null
		model.save()
		if not automatic:toast(tx("已收进纪念册，可在里面复制图片","Saved. Copy the PNG from Album."))
	else: toast(tx("保存失败，请检查磁盘空间","Could not save photo"))

func _photo_path()->String:
	if cfg.album.is_empty():return ""
	return profile_dir.path_join("album").path_join(str(cfg.album[album_index].file).get_file())

func _stop_replay() -> void:
	if not album_replay:return
	album_replay.hide()
	album_replay.queue_free()
	album_replay=null
	queue_redraw()

func _replay_photo() -> void:
	if not show_panel or page!=4:return
	var story_id:=_album_story()
	if story_id<0 and not _can_replay_encounter():
		toast(tx("请选择互动或小剧场照片","Pick an encounter or skit photo."))
		return
	var item:Dictionary=cfg.album[album_index]
	var player:=AlbumReplay.new()
	add_child(player)

	var started:bool
	if story_id>=0:
		started=player.play_story(stage,story_id,item.actors)
	else:
		started=player.play(stage,item.encounter,item.actors,str(item.get("ending","")))
	if not started:
		player.queue_free()
		toast(tx("无法重演这张照片","Replay unavailable"))
		return
	album_replay=player
	_metrics()
	player.finished.connect(_stop_replay,CONNECT_ONE_SHOT)
	queue_redraw()

func _load_photo():
	_stop_replay()
	album_texture=null
	var path:=_photo_path()
	if not path.is_empty() and FileAccess.file_exists(path):
		var img:=Image.load_from_file(path)
		if img!=null: album_texture=ImageTexture.create_from_image(img)
	queue_redraw()

# On Windows a minimized window still reports visible, but stops presenting.
# Keep wall-clock jobs and save/tray polling independent of the visual frame.
var _saved_frame_cap:=-1

func _minimized_tick(minimized:bool) -> bool:
	if minimized:
		if _saved_frame_cap<0:
			_saved_frame_cap=Engine.max_fps
			if _saved_frame_cap==0 or _saved_frame_cap>5:Engine.max_fps=5
		return true
	if _saved_frame_cap>=0:
		Engine.max_fps=_saved_frame_cap
		_saved_frame_cap=-1
		queue_redraw()
		stage.queue_redraw()
	return false

func _process(delta):
	if shutting_down or not stage: return
	var minimized:=_minimized_tick(Stage.minimized(get_window()))
	if not minimized and _release_pending:_present_release()
	var now:=Time.get_ticks_msec()
	var elapsed:=clampf((now-clock_ms)*0.001,0,28800)
	clock_ms=now
	refresh_time-=delta
	_check_presence(elapsed)
	if not testing:_count_company(elapsed,minimized)
	# Don't multiply a large catch-up interval after Windows resumes from sleep.
	if not testing: model.tick(elapsed, elapsed < 10.0)
	if not minimized:_configure()
	save_time+=elapsed
	note_time-=delta
	if not minimized and reward_notice and note_time<=0 and not dock_hidden() and d.phase not in ["focus","extra"] and not reset_pending and trait_target<0:
		reward_notice=false
		stage.celebrate(reward_actor)
		queue_redraw()
	if refresh_time<=0:
		refresh_time=0.25
		_messages()
		if not minimized:
			if show_panel and page==1: _stats()
			queue_redraw()
	if save_time>30 and not testing:
		save_time=0
		if not model.save(): toast(tx("暂时无法写入存档","Save unavailable"))
	if minimized:return
	if not step_hold.is_empty():
		step_delay-=delta
		if step_delay<=0:
			step_delay=0.09
			_step(step_hold)
	if DisplayServer.get_name()=="headless": return
	screen_refresh-=delta
	if screen_refresh<=0. and not drag_window and stage._held==null and stage.drag_prop_index<0:
		screen_refresh=2.
		var screen:=clampi(cfg.screen,0,maxi(0,DisplayServer.get_screen_count()-1))
		var area:=_screen_area(screen)
		if area.has_area() and (screen!=cfg.screen or area!=work_area):
			_layout()
	var mouse:=DisplayServer.mouse_get_position()
	if drag_window:
		_resize_ui(drag_origin+Vector2(mouse-drag_point))
		_update_pointer()
		return
	var vp:=Vector2(mouse-get_window().position)*Vector2(get_window().content_scale_size)/Vector2(get_window().size)
	hovered=vp
	if playground and not play_shelf:
		var visible_before:=play_tab_time>0.
		if stage._held==null and stage.drag_prop_index<0 and (vp.y<=5. or _play_bounds().has_point(vp)):
			play_tab_time=2.5
		else:play_tab_time=maxf(0.,play_tab_time-delta)
		if visible_before!=(play_tab_time>0.):_play_shelf_changed()
	var h:=_hit(vp)
	if h!=hover:
		hover=h
		queue_redraw()
		var shape:=Input.CURSOR_ARROW
		if h in ["title","drag"]:shape=Input.CURSOR_MOVE
		elif h.begins_with("grip"):shape=Input.CURSOR_FDIAGSIZE if h.right(1) in ["0","2"] else Input.CURSOR_BDIAGSIZE
		elif not h.is_empty():shape=Input.CURSOR_POINTING_HAND
		Input.set_default_cursor_shape(shape)
	_update_pointer(vp)

# MilkyDesk mirrors this flag across Windows processes. Leave the display
# canvas intact, including transparent gaps around rotated and moving pets.
func _wants_pointer(pos:Vector2)->bool:
	if playground:return true
	if drag_window or stage._held!=null or stage.drag_prop_index>=0 or not step_hold.is_empty():
		return true
	if show_panel and windows.panel.grow(2.).has_point(pos):return true
	if not dock_hidden() and dock_rect().grow(2.).has_point(pos):return true
	if _card_rect().has_point(pos):return true
	var local:Vector2=(pos-stage.position)/stage.scale
	return stage._actor_at(local)!=null or stage._drop_target(local)>=0

func _update_pointer(pos:=Vector2.INF):
	if DisplayServer.get_name()=="headless":return
	var win:=get_window()
	if win.mode==Window.MODE_MINIMIZED or win.size.x<=0 or win.size.y<=0:return
	# The global pointer is still available while mouse events go to the desktop.
	if pos==Vector2.INF:
		pos=Vector2(DisplayServer.mouse_get_position()-win.position)*Vector2(win.content_scale_size)/Vector2(win.size)
	var through:=not _wants_pointer(pos)
	if win.get_flag(Window.FLAG_MOUSE_PASSTHROUGH)!=through:
		win.set_flag(Window.FLAG_MOUSE_PASSTHROUGH,through)
	if through:stage._hover=null

func _hit(pos:Vector2)->String:
	if quick.opened and _card_rect().has_point(pos):
		for key in hits:
			if key.begins_with("quick_") and hits[key].has_point(pos):return key
		return ""
	if not playground and not _modal():
		if show_panel and windows.panel.grow(2.).has_point(pos):
			var corner:=windows.corner(pos,true)
			if corner>=0:return "gripp"+str(corner)
			for key in hits:
				if key not in ["title","drag","toggle","shot","hide","watch","watch_toggle","nursery","dock_mail"] and hits[key].has_point(pos):return key
			if hits.has("title") and hits.title.has_point(pos):return "title"
			return ""
		if not dock_hidden() and dock_rect().grow(2.).has_point(pos):
			var corner:=windows.corner(pos+view_offset,false)
			if corner>=0:return "gripd"+str(corner)
	for key in hits:
		if key!="title" and hits[key].has_point(pos):return key
	return ""

func _resize_ui(pos:Vector2):
	windows.move(pos)
	if windows.action=="band" or windows.action.begins_with("dock"):
		stage.position=windows.cast_origin()-view_offset
	elif windows.action.begins_with("panel"):_metrics()
	_configure()
	queue_redraw()

func _end_drag():
	if not drag_window:return
	drag_window=false
	windows.finish(cfg)
	_layout()
	_save_layout()
	_update_pointer()

func _help_topic()->String:
	if page==0 and recipe_page>=0:return "recipe"
	if page==3:
		match shop_tab:
			Shop.PROPS:return "furn"
			Shop.TRAITS:return "trait"
			Shop.SCENES:return "desk"
	return {0:"nursery",1:"timer",2:"family",3:"shop",4:"album",6:"settings"}.get(page,"index")

func _reader(opened:bool):
	_stop_replay()
	stage.set_process_input(not opened)
	if not opened:
		handbook.close()
		mail_open=false
		news.opened=false
	step_hold=""
	hits.clear()
	queue_redraw()

func _open_guide(topic:String):
	_reader(true)
	handbook.open(topic)

func _mail_action(id:String):
	if id in ["mail_open","dock_mail","mail_card"]:
		if not show_panel:_goto(page)
		_reader(true)
		inbox.page=0
		mail_open=true
		return
	var result:=inbox.activate(id)
	hits.clear()
	if result.get("close",false) or result.has("page"):_reader(false)
	if result.has("page"):
		if result.id in model.ACTIVE:selected=result.id
		_goto(result.page)
		if result.page==3:shop_tab=Shop.TOOLS
	_save_layout()
	queue_redraw()

func _reader_input(e):
	var id:=""
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:id=_hit(e.position)
			MOUSE_BUTTON_RIGHT:id="close"
			MOUSE_BUTTON_WHEEL_UP:id="prev"
			MOUSE_BUTTON_WHEEL_DOWN:id="next"
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:id="close"
			KEY_LEFT,KEY_PAGEUP:id="prev"
			KEY_RIGHT,KEY_PAGEDOWN:id="next"
	if id in ["close","next","prev"]:id=("news_" if news.opened else ("mail_" if mail_open else "guide_"))+id
	if not id.is_empty():_activate(id)
	get_viewport().set_input_as_handled()

func _input(e):
	if shutting_down or not stage: return
	if playground:
		_play_input(e)
		return
	if handbook.is_open() or mail_open or news.opened:
		_reader_input(e)
		return
	if drag_window:
		if e is InputEventMouseMotion:_resize_ui(e.position)
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:_end_drag()
		get_viewport().set_input_as_handled()
		return
	if release_open:
		if e is InputEventKey and e.pressed and not e.echo:
			match e.keycode:
				KEY_ESCAPE:_release_action("release_later")
				KEY_RIGHT,KEY_PAGEDOWN:_release_action("release_next")
				KEY_LEFT,KEY_PAGEUP:_release_action("release_prev")
		elif e is InputEventMouseButton and e.pressed:
			match e.button_index:
				MOUSE_BUTTON_LEFT:_release_action(_hit(e.position))
				MOUSE_BUTTON_RIGHT:_release_action("release_later")
				MOUSE_BUTTON_WHEEL_UP:_release_action("release_prev")
				MOUSE_BUTTON_WHEEL_DOWN:_release_action("release_next")
		get_viewport().set_input_as_handled()
		return
	if trait_target>=0 or reset_pending:
		var cancel:="reset_cancel" if reset_pending else "swap_cancel"
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
			_activate(cancel)
		elif e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_RIGHT:_activate(cancel)
			elif e.button_index==MOUSE_BUTTON_LEFT:_activate(_hit(e.position))
		get_viewport().set_input_as_handled()
		return
	if quick.opened and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		_timer_action("quick_close")
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if show_panel and page==1 and history.opened and e.keycode in [KEY_LEFT,KEY_PAGEUP,KEY_RIGHT,KEY_PAGEDOWN]:
			var left:bool=e.keycode in [KEY_LEFT,KEY_PAGEUP]
			if history.by_run:_activate("history_run_newer" if left else "history_run_older")
			else:_activate("history_prev" if left else "history_next")
			get_viewport().set_input_as_handled()
			return
		if show_panel and page==4 and e.keycode in [KEY_LEFT,KEY_PAGEUP,KEY_RIGHT,KEY_PAGEDOWN]:
			_activate("prev" if e.keycode in [KEY_LEFT,KEY_PAGEUP] else "next")
			get_viewport().set_input_as_handled()
			return
		if e.keycode==KEY_ESCAPE and show_panel:
			if page==1 and history.opened:_activate("history_back")
			elif selecting>=0 or recipe_page>=0:_activate("back")
			elif page==6 and settings_more:_activate("settings_more")
			elif windows.maximized:_activate("maximize")
			else:_fold()
		if e.keycode==KEY_F1 and show_panel:_activate("help")
		if e.keycode==KEY_F6: _activate("debug")
		if e.keycode==KEY_F7 and model.debug_enabled:
			if stage._quiet:
				toast(tx("请先退出安静专注","Leave quiet focus first."))
			else:
				note_time=0
				stage.replay(0)
		if e.keycode==KEY_F8: _toggle()
		return
	if not e is InputEventMouseButton: return
	if e.pressed and quick.opened and _card_rect().has_point(e.position):
		var key:=_hit(e.position)
		if e.button_index==MOUSE_BUTTON_RIGHT:_timer_action("quick_close")
		elif e.button_index==MOUSE_BUTTON_LEFT and key.begins_with("quick_"):_timer_action(key)
		get_viewport().set_input_as_handled()
		return
	if e.pressed and not dock_hidden() and d.focus_owned and dock_rect().has_point(e.position) and not (show_panel and windows.panel.has_point(e.position)) and e.button_index==MOUSE_BUTTON_RIGHT:
		_timer_action("quick_menu")
		get_viewport().set_input_as_handled()
		return
	if e.pressed and quick.opened and _hit(e.position) not in ["watch","watch_toggle"]:
		quick.close()
		queue_redraw()
	if e.pressed and show_panel and page==3 and shop_tab==Shop.PROPS and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var cell:=_hit(e.position)
		if cell.begins_with("prop_view"):
			var picked:=int(cell.substr(9))
			prop_selected=picked
			if e.button_index==MOUSE_BUTTON_RIGHT:
				prop_pick=-1
				_activate("store_prop%d"%picked)
			elif prop_pick==picked and picked in d.owned:
				_activate("furn%d"%picked)
			else:
				prop_pick=picked
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
	# Gallery shortcuts take priority over the global right-click fold.
	# Only a previous portrait click on this visit can enable adding a pet.
	# The initial preview, including one opened from the Nursery, is read-only.
	if e.pressed and show_panel and page==2 and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var cell:=_hit(e.position)
		if cell.begins_with("pet"):
			selected=int(cell.substr(3))
			var repeat_pick:bool=family_pick==selected
			var known:bool=d.counts[selected]>0
			family_pick=selected if known and e.button_index==MOUSE_BUTTON_LEFT else -1
			if known and e.button_index==MOUSE_BUTTON_RIGHT:
				_activate("cast_remove")
			elif known and repeat_pick and not e.shift_pressed:
				_activate("cast_add")
			else:queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if cell.begins_with("variant") and e.button_index==MOUSE_BUTTON_RIGHT:
			_activate("recall"+cell.right(1))
			get_viewport().set_input_as_handled()
			return
		if e.button_index==MOUSE_BUTTON_RIGHT and windows.panel.has_point(e.position):
			return
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		_toggle()
		return
	if e.button_index!=MOUSE_BUTTON_LEFT:return
	if not e.pressed:
		step_hold=""
		return
	var id:=_hit(e.position)
	if id=="title" and e.double_click:
		_activate("maximize")
	elif id in ["title","drag"] or id.begins_with("grip"):
		var kind:="panel" if id=="title" else "dock"
		if id.begins_with("grip"):kind=("panel" if id[4]=="p" else "dock")+id.right(1)
		drag_window=true
		drag_origin=e.position+view_offset
		drag_point=DisplayServer.mouse_get_position()
		windows.begin(kind,drag_origin)
		_desktop_view()
		_configure()
		queue_redraw()
		_update_pointer()
	elif not id.is_empty():_activate(id,e.shift_pressed)

func _toggle():
	if show_panel: _fold()
	else: _goto(page)

static func _zoom_step(current:int, direction:int) -> int:
	var index:=ZOOM_STEPS.bsearch(current,direction<0)
	if direction<0: index-=1
	return ZOOM_STEPS[clampi(index,0,ZOOM_STEPS.size()-1)]

func _step(id:String,shift:=false):
	var k:=id.left(-1)
	var n:=1 if id.ends_with("+") else -1
	if k in ["cap0","cap1","cap3","cap_play"]:
		if not show_panel or page!=3 or shop_tab!=Shop.SCENES:return
		var target:=-1 if k=="cap_play" else int(k.right(1))
		if not (d.playground_owned if target==-1 else model.has_space(target)):return
		if shift and target in [-1,0,ROAM]:n*=5
		var maximum:int=model.cast_limit_for(target)
		var value:=clampi(scene_limit(target)+n,1,maximum)
		if target==-1:cfg.play_limit=value
		else:
			cfg.limits[str(target)]=value
			if target==cfg.space:
				cfg.limit=value
				_sync_cast()
	elif k in ["focus_min","short_min","long_min"]: d[k]=clampi(d[k]+n,1,240)
	else:
		match k:
			"scale": cfg.scale=_zoom_step(cfg.scale,n)
			"screen": cfg.screen=posmod(int(cfg.screen)+n,maxi(1,DisplayServer.get_screen_count()))
		_layout()
		_sync_cast()
	queue_redraw()

func _choose_update():
	if not updater._state.is_empty() or release_open:return
	if testing or not updater._supported():
		_update_result("unsupported")
		return
	var result:=DisplayServer.file_dialog_show(tx("选择奶蛙更新包","Select a Milkyfrog update"),OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS),"",false,DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,PackedStringArray(["*.zip;Milkyfrog ZIP"]),_zip_selected)
	if result!=OK:_update_result("disk")

func _zip_selected(ok:bool,paths:PackedStringArray,_filter:int):
	if not ok or paths.size()!=1 or shutting_down:return
	var result:=await updater.import_zip(self,paths[0])
	if not shutting_down and result!="busy":_release_checked(result,false)

func _check_release(automatic:bool):
	if not updater._state.is_empty() or release_open:return
	var result:="unsupported"
	if not automatic:update_status=""
	if not testing and profile=="user://" and not OS.has_feature("editor") and not has_meta("external_test"):
		result=await updater.check_release(self)
	if shutting_down or result=="busy":return
	_release_checked(result,automatic)

func _release_checked(result:String,automatic:bool):
	if result=="available":
		update_status=result
		# Don't prompt in a loop when the installer just restored this version.
		_release_pending=not automatic or "--milkyfrog-update-failed" not in OS.get_cmdline_user_args()
		if _release_pending:_present_release()
	elif not automatic:
		_update_result(result)
	elif update_status.is_empty() and result!="unsupported":
		update_status=result
	queue_redraw()

func _present_release():
	# Never interrupt a drag, a confirmation dialog, or full-screen play.
	if Stage.minimized(get_window()):return
	if playground or _modal() or reset_pending or trait_target>=0 or drag_window or not step_hold.is_empty():return
	if stage._held!=null or stage.drag_prop_index>=0 or taking_shot or updater.offer.is_empty():return
	_release_pending=false
	_stop_replay()
	_prepare_release_notes()
	release_open=true
	show_panel=true
	hits.clear()
	stage.set_process_input(false)
	_window_layer()
	_layout()
	_update_pointer()

func _close_release():
	if not release_open:return
	release_open=false
	show_panel=cfg.panel
	stage.set_process_input(true)
	hits.clear()
	_window_layer()
	_layout()
	_update_pointer()

func _release_action(id:String):
	if not release_open:return
	match id:
		"release_later":_close_release()
		"release_prev":release_page=maxi(0,release_page-1)
		"release_next":release_page=mini(_release_pages()-1,release_page+1)
		"release_install":
			if update_status!="available" or not updater._state.is_empty():return
			update_status=""
			hits.erase("release_install")
			queue_redraw()
			var result:="unsupported"
			if not testing and profile=="user://" and not OS.has_feature("editor") and not has_meta("external_test"):
				if not model.save():result="save"
				else:result=await updater.accept_release(self,tray_pid)
			if shutting_down:return
			if result=="restart":
				_finish()
				return
			_close_release()
			_update_result(result)
	queue_redraw()

func _update_result(result:String):
	update_status=result
	var message:=updater.message(result,d.lang=="en")
	toast(_update_hint() if message.is_empty() else message,4.)

func _reset_prompt(open:bool):
	reset_pending=open
	stage.set_process_input(not open)
	stage.set_process(not open)
	drag_window=false
	step_hold=""
	note_time=0
	hits.clear()
	queue_redraw()

func _reset_save():
	quick.close()
	_company_elapsed=0.
	var result:int=model.reset_progress()
	if result==model.ResetResult.REFUSED:return
	if result==model.ResetResult.WRITE_FAILED:
		toast(tx("无法写入新存档，重置已取消。","Save failed. Reset cancelled."),5.)
		return
	session_generation+=1
	taking_shot=false
	_pending_photos.clear()
	chimes.stop()
	d=model.data
	cfg=d.ui
	album_texture=null
	album_index=0
	selected=d.source
	next_parent=0
	reward_notice=false
	shop_tab=Shop.SCENES
	prop_selected=1
	show_legacy=false
	stage.reset_session()
	stage.set_furniture_layout(cfg.furniture_positions)
	_goto(0)
	_sync_cast()
	save_time=0.
	clock_ms=Time.get_ticks_msec()
	if result==model.ResetResult.CLEANUP_FAILED:
		toast(tx("进度已重置，部分旧照片或备份未能删除。","Reset complete. Could not remove some photos or backups."),7.)
	else:
		toast(tx("已重置。点播放键开始繁育。","Reset complete. Press Play to start breeding."),4.)

func _activate(id:String,shift:=false):
	if id.is_empty() or playground: return
	if news.opened or id=="news_open":
		var was_open:bool=news.opened
		news.handle(self,id)
		if news.opened!=was_open:_reader(news.opened)
		hits.clear()
		queue_redraw()
		return
	if release_open:
		_release_action(id)
		return
	if trait_target>=0:
		if id=="swap_cancel" or id.begins_with("swap_from"):
			var target:=trait_target
			trait_target=-1
			hits.clear()
			if id!="swap_cancel":
				_swap_trait(selected,target,int(id.right(1)))
				_save_layout()
			queue_redraw()
		return
	if reset_pending:
		if id in ["reset_cancel","reset_confirm"]:
			_reset_prompt(false)
			if id=="reset_confirm" and model.debug_enabled and show_panel and page==6:_reset_save()
		return
	if handbook.is_open():
		if id.begins_with("guide_"):
			handbook.handle(id)
			if not handbook.is_open():_reader(false)
			hits.clear()
			queue_redraw()
		return
	if mail_open or id.begins_with("mail_") or id=="dock_mail":
		_mail_action(id)
		return
	if id in ["guide_index","help","money"]:
		_open_guide({"help":_help_topic(),"money":"money","guide_index":"index"}[id])
		return
	if id=="maximize":
		windows.maximize()
		_layout()
		_save_layout()
		return
	if id=="settings_more":
		settings_more=not settings_more
		hits.clear()
		queue_redraw()
		return
	if id=="restore_windows" and page==6 and settings_more:
		cfg.windows.clear()
		_layout()
		_save_layout()
		return
	if d.focus_owned and (id.begins_with("quick_") or id.begins_with("pace") or id in ["watch","watch_toggle","focus_tomato","start","pause","break","skip","stop"]):
		_timer_action(id)
		return
	if id.begins_with("history_"):
		if show_panel and page==1 and d.focus_owned:
			history.handle(model,id)
			hits.clear()
			queue_redraw()
		return
	if id in ["prev","next"] and show_panel and page==4 and d.album_owned:
		var rows:=Wide.album_rows(self)
		var pages:=ceili(float(cfg.album.size())/rows)
		if pages>1:
			var current:=floori(float(album_index)/rows)
			album_index=posmod(current+(1 if id=="next" else -1),pages)*rows
			_load_photo()
		return
	if id.begins_with("photo_") and page==4:
		album_index=clampi(int(id.substr(6)),0,maxi(0,cfg.album.size()-1))
		_load_photo()
		return
	if id in ["reset_confirm","reset_cancel"]:return
	# Guard shortcuts, pending clicks and direct calls as well as the navigation.
	if not d.focus_owned and (id in ["watch","start","break","stop","skip","pause","auto_next","overtime","quiet"] or id.left(-1) in ["focus_min","short_min","long_min"]):
		_goto(1)
		return
	if not d.album_owned and id in ["shot","shoot","folder","copy","prev","next","replay"]:
		_goto(4)
		return
	if id=="update":
		if update_status=="available" and not updater.offer.is_empty():
			_release_pending=true
			_present_release()
		else:_check_release(false)
		return
	if id=="import_zip":
		_choose_update()
		return
	if id in ["github_page","gitee_page"]:
		if not testing:
			var base:String=updater.GITEE_HOME if id=="gitee_page" else "https://github.com/"+updater.REPO
			OS.shell_open(base+"/releases")
		return
	if id in ["startup","startup_update"]:
		_startup_clicked(id=="startup_update")
		return
	if id=="debug_reset":
		if model.debug_enabled and show_panel and page==6:_reset_prompt(true)
		return
	if id=="debug" or id.begins_with("boost"):
		if id=="debug":
			model.debug_enabled=not model.debug_enabled
		else:
			model.debug_rate=model.DEBUG_RATES[int(id.substr(5))]
			model.debug_enabled=true
		toast(tx("复印调试加速  %d×","Copier debug speed  %d×")%model.debug_rate if model.debug_enabled else tx("复印速度已恢复","Copier back to normal"),2.0)
		return
	if id.begins_with("pg"):
		_goto(int(id.substr(2)))
	elif id in ["md0","md1"]:
		var source:int=0 if id=="md1" and d.source not in model.BREEDABLE else d.source
		model.set_job(source,d.partner,int(id.right(1)))
		next_parent=0
	elif id.begins_with("parent"):
		selecting=int(id.right(1))
	elif id.begins_with("choose"):
		var c:=int(id.substr(6))
		if c not in model.ACTIVE or (c not in model.BREEDABLE and d.mode!=0):return
		if d.counts[c]>0:_put_parent(c,selecting)
		else:
			selected=c
			_goto(2)
	elif id.begins_with("turn"):
		var slot:=int(id.substr(4,1))
		var ids:=discovered(d.mode==1)
		var old:int=d.source if slot==0 else d.partner
		_put_parent(ids[posmod(ids.find(old)+(1 if id.ends_with("1") else -1),ids.size())],slot)
	elif id.begins_with("route"):
		var pair:Array=model.PAIRS[int(id.substr(5))]
		if model.set_pair(pair[0],pair[1]):
			recipe_page=-1
			next_parent=0
		else:
			selected=pair[0] if d.counts[pair[0]]==0 else pair[1]
			_goto(2)
			toast(tx("先找到这个亲本。","Find this parent first."))
	elif id.begins_with("pet"):
		selected=int(id.substr(3))
	elif id in ["space0","space1","space3"]:
		var space:=int(id.right(1))
		if not model.has_space(space):
			if not show_panel or page!=3 or shop_tab!=Shop.SCENES:return
			if not model.unlock_space(space):
				toast(tx("还差 %d 枚奶币","Need %d more coins")%(model.space_price(space)-d.coins))
				return
		if model.switch_space(space):
			stage.set_furniture_layout(cfg.furniture_positions)
		_layout()
		_sync_cast()
	elif id in ["shop_tools","shop_props","shop_traits","family_traits","shop_scenes","scenes"]:
		prop_pick=-1
		if id in ["family_traits","scenes"]:_goto(3)
		match id:
			"shop_scenes","scenes":shop_tab=Shop.SCENES
			"shop_tools":shop_tab=Shop.TOOLS
			"shop_props":shop_tab=Shop.PROPS
			_:shop_tab=Shop.TRAITS
		if shop_tab==Shop.TRAITS and not model.has_trait(selected,0):selected=d.source
	elif id in ["species_prev","species_next"]:
		var ids:=discovered()
		selected=ids[posmod(ids.find(selected)+(1 if id=="species_next" else -1),ids.size())]
	elif id.begins_with("unlock_trait"):
		if not show_panel or page!=3 or shop_tab!=Shop.TRAITS: return
		var t:=int(id.right(1))
		if model.has_trait(selected,t):return
		if model.buy_trait(selected,t):
			toast(tx("已解锁%s%s","Unlocked %s %s")%[model.trait_name(t),model.name_of(selected)])
		else:
			toast(tx("还差 %d 枚奶币。","Need %d more coins.")%maxi(0,model.TRAIT_COST-d.coins))
	elif id.begins_with("trade"):
		_swap_trait(selected,int(id.right(1)))
	elif id.begins_with("variant") or id.begins_with("recall"):
		_change_cast(selected,id.begins_with("variant"),int(id.right(1)))
	elif id=="tool_playground":
		if not show_panel or page!=3 or shop_tab!=Shop.SCENES:return
		if d.playground_owned or model.unlock("playground"):
			if not cfg.has("play_limit"):cfg.play_limit=mini(model.MAX_PLAY_CAST,cfg.limit)
			_enter_playground()
		else:toast(tx("还差 %d 枚奶币","Need %d more coins")%(model.PLAYGROUND_COST-d.coins))
	elif id in ["tool_focus","tool_album"]:
		if not show_panel or page!=3 or shop_tab!=Shop.TOOLS: return
		var focus:=id=="tool_focus"
		var which:=1 if focus else 4
		var cost:int=model.FOCUS_COST if focus else model.ALBUM_COST
		if page_available(which):
			_goto(which)
		elif model.unlock("focus" if focus else "album"):
			_goto(which)
			toast(tx("已解锁","Unlocked") + " · " + local(PAGES[which]))
		else:
			toast(tx("还差 %d 枚奶币，挂机每分钟得 1 枚","Need %d more coins. Earn 1 per minute.")%(cost-d.coins))
	elif id=="legacy_props":
		prop_pick=-1
		var retired:=legacy_props()
		show_legacy=not show_legacy and not retired.is_empty()
		prop_selected=retired[0] if show_legacy else 1
	elif id.begins_with("prop_view"):
		prop_selected=int(id.substr(9))
		prop_pick=prop_selected
	elif id.begins_with("store_prop"):
		if not show_panel or page!=3 or shop_tab!=Shop.PROPS:return
		var slot:int=d.placed.rfind(int(id.substr(10)))
		if slot>=0:
			d.placed.remove_at(slot)
			_sync_cast()
	elif id.begins_with("furn"):
		var i:=int(id.substr(4))
		if not show_panel or page!=3 or shop_tab!=Shop.PROPS:return
		if i not in model.SHOP_PROPS and i not in d.owned:return
		if i not in d.owned and not model.buy(i):
			toast(tx("还差 %d 枚奶币，挂机每分钟得 1 枚。","Need %d more coins. Earn 1 per minute.")%(model.price(i)-d.coins))
		else:
			prop_pick=i
			if d.placed.size()>=model.MAX_FURNITURE:
				var stored:int=d.placed.pop_front()
				toast(tx("已收起最早摆放的%s，可在商店重新摆放。","Stored %s to make space. Place it again in the shop.")%model.prop_name(stored))
			d.placed.append(i)
		_sync_cast()
	elif id.ends_with("+") or id.ends_with("-"):
		_step(id,shift)
		if id.contains("_min"):
			step_delay=0.46
			step_hold=id
	else:
		match id:
			"lang":
				d.lang="en" if d.lang=="zh" else "zh"
				note_time=0
				_stats()
			"collapse":_fold()
			"toggle":_toggle()
			"nursery":_goto(0)
			"run": d.auto_print=not d.auto_print
			"rush":
				if show_panel and page==0 and model.rush_price()>0:
					if not model.rush(): toast(tx("奶币不足","Not enough coins"))
			"hide_ui":cfg.hide_ui=not cfg.hide_ui
			"sound","mute":
				cfg.mute=not cfg.mute
				if not cfg.mute: chimes.play_cue("tap")
				else: chimes.stop()
			"fullscreen","newpet","quiet":
				cfg[id]=not cfg[id]
				_flag()
			"behind":
				if testing or (tray_pid>0 and OS.is_process_running(tray_pid)):
					cfg.behind=not cfg.behind
					tray_front=false
					_window_layer.call_deferred()
				else:toast(tx("请将 MilkyDesk.exe 放在游戏目录后重启。","Restore MilkyDesk.exe next to the game and restart."))
			"hide","hidetray":
				if desk_ready: _touch_file("hide.req")
				elif not testing: get_window().mode=Window.MODE_MINIMIZED
			"offspring":
				if model.preview()>=0:
					selected=model.preview()
					_goto(2)
			"book":recipe_page=0
			"book_prev":recipe_page=posmod(recipe_page-1,ceili(model.PAIRS.size()/8.))
			"book_next":recipe_page=posmod(recipe_page+1,ceili(model.PAIRS.size()/8.))
			"back":
				recipe_page=-1
				selecting=-1
			"new_pair":
				if model.next_pair():next_parent=0
			"try_clue":
				var path:Array=model.route_for(selected)
				if not path.is_empty() and model.set_pair(path[0],path[1]):
					next_parent=0
					_goto(0)
			"clone_reward":
				if selected not in model.BREEDABLE:_use(selected)
			"use","use_b":
				if selected not in model.BREEDABLE:return
				if id=="use":
					model.set_job(selected,d.partner,1)
					next_parent=1
				else:_put_parent(selected,1)
				_goto(0)
			"cast_add":_change_cast(selected,true)
			"cast_remove":_change_cast(selected,false)
			"pin":
				if selected in cfg.cast.slice(0,cfg.limit): _change_cast(selected,false)
				else: _pin(selected)
			"shot","shoot":
				_stop_replay()
				_take_picture(tx("桌角快照","Desk snapshot"))
			"folder":OS.shell_open(profile_dir.path_join("album"))
			"copy":
				if not album_texture: toast(tx("先拍一张照片吧","Take a picture first."))
				elif FileAccess.file_exists(helper) and OS.execute(helper,["copy",_photo_path()])==0: toast(tx("图片已复制","Image copied."))
				else: toast(tx("未能复制，请从相册目录打开 PNG","Open the PNG from the album folder."))
			"replay":
				if d.phase in ["focus","extra"] and cfg.quiet and not d.paused:
					toast(tx("请先退出安静专注","Leave quiet focus first."))
				elif album_replay:_stop_replay()
				else:_replay_photo()
			"exit":_finish()
	queue_redraw()
	if not testing and not shutting_down: model.save()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST: _finish()
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if quick.opened and not quick.interrupted and not quick.summary and d.phase not in ["extra","ready"]:
			quick.close()
			queue_redraw()
		step_hold=""
		if drag_window:_end_drag()

func _finish():
	if shutting_down:return
	shutting_down=true
	if session_owner:
		_credit_company()
		model.save()
		_remove("session.pid")
	get_tree().quit()

func _exit_tree():
	if _saved_frame_cap>=0:Engine.max_fps=_saved_frame_cap
	updater._transfer.cancel()
	if session_owner and not shutting_down:
		model.save()
		_remove("session.pid")

# Integration probe uses a temporary in-memory session. No player saves or clipboard.
func _verify():
	cfg.mute=true
	var pictures := DisplayServer.get_name()!="headless"
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	if folder.is_empty(): folder=OS.get_user_data_dir()
	await get_tree().process_frame
	note_time=0
	model.tick(12)
	d.coins=600
	_goto(3)
	_activate("shop_tools")
	_activate("tool_focus")
	_goto(3)
	_activate("shop_tools")
	_activate("tool_album")
	if not d.focus_owned or not d.album_owned:
		get_tree().quit(1)
		return
	for i in [0,1,2,3,4,6]:
		_goto(i)
		if i==1:
			_activate("start")
			model.tick(2)
			_activate("pause")
		if i==2:
			model.stop_timer()
			d.coins=600
			for c in model.ACTIVE: d.counts[c]=1
			_sync_cast()
			_activate("pet13")
		if i==3:
			_activate("shop_props")
			_activate("furn0")
			_activate("furn5")
			_activate("shop_traits")
			_activate("unlock_trait1")
			_activate("variant1")
			if not model.has_trait(selected,1) or 1 not in cfg.cast_traits:
				get_tree().quit(1)
				return
			_activate("shop_props")
		if i==4:
			_pin(1)
			_pin(2)
			_pin(7)
		await get_tree().process_frame
		await get_tree().process_frame
		print("VIEW ",i," buttons=",hits.size())
		if pictures:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(folder.path_join("view%d.png"%i))
	_activate("lang")
	_goto(0)
	model.set_pair(7,7)
	model.tick(31.0)
	note_time=0
	await get_tree().process_frame
	if pictures:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("view-en.png"))
		await _take_picture("test")
	_fold()
	cfg.scale=175
	d.lang="zh"
	cfg.cast=[]
	for i in model.MAX_ROAM_CAST:
		var id:int=model.REWARD if i==0 else model.BREEDABLE[(i-1)%model.BREEDABLE.size()]
		cfg.cast.append(id)
		d.counts[id]=maxi(d.counts[id],cfg.cast.count(id))
	cfg.limits["3"]=model.MAX_ROAM_CAST
	cfg.cast_traits=[]
	model.unlock_space(3)
	_activate("space3")
	d.placed=[7,8,7,8]
	cfg.furniture_positions.merge({"7":[.24,.27],"8":[.32,.82],"7:1":[.77,.51],"8:1":[.91,.82]},true)
	stage.set_furniture_layout(cfg.furniture_positions)
	_sync_cast()
	if stage._buddies.size()!=model.MAX_ROAM_CAST:
		push_error("Free roam roster incomplete")
		get_tree().quit(1)
		return
	print("ROAM ",stage._buddies.size()," pets on one canvas")
	await get_tree().process_frame
	if pictures:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("view8.png"))
		# Capture the settings panel alone, without pets peeking around its edges.
		stage.hide()
		_goto(6)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image:=get_viewport().get_texture().get_image()
		var ratio:=Vector2(get_window().size)/Vector2(get_window().content_scale_size)
		image.get_region(Rect2i(windows.panel.position*ratio,windows.panel.size*ratio)).save_png(folder.path_join("Settings.png"))
		stage.show()
	print("PROBE COMPLETE ", d.total, " copies, phase=",d.phase, " last=",d.last_id)
	get_tree().quit()
