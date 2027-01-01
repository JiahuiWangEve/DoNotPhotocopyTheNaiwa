extends RefCounted
## The desktop stage is parked, not cloned. This module owns the paired
## transitions; the panel retains references for input and quit handling.
static func enter(h):
	if h.playground or not h.d.playground_owned:return
	h._stop_replay()
	h.drag_window=false
	h.step_hold=""
	h.note_time=0.
	h.playground=true
	h.play_tab_time=6.
	h.play_shelf=false
	h.play_item=-1
	h.show_panel=false
	h.desktop_stage=h.stage
	h.desktop_stage.hide()
	h.desktop_stage.process_mode=Node.PROCESS_MODE_DISABLED
	h.stage=h._make_stage(h.desktop_stage._alpha_cache)
	var win:Window=h.get_window()
	h._was_topmost=win.always_on_top
	h._flag()
	h._window_layer()
	h._update_pointer()
	win.always_on_top=false
	win.current_screen=h.cfg.screen
	win.mode=Window.MODE_FULLSCREEN
	h._layout()
	h._sync_cast()
	win.grab_focus()
	h._update_pointer()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

static func leave(h):
	if not h.playground:return
	if h.stage.drag_prop_active:h._save_layout()
	h.play_item=-1
	h.play_shelf=false
	h.play_tab_time=0.
	h.hits.clear()
	h.stage.hide()
	h.stage.process_mode=Node.PROCESS_MODE_DISABLED
	h.stage.queue_free()
	h.stage=h.desktop_stage
	h.desktop_stage=null
	h.stage.process_mode=Node.PROCESS_MODE_INHERIT
	h.stage.show()
	h.playground=false
	h.show_panel=h.cfg.panel
	if h.show_panel and h.page==4:h._load_photo()
	h.note_time=0.
	var win:Window=h.get_window()
	win.mode=Window.MODE_WINDOWED
	win.always_on_top=h._was_topmost
	h._layout()
	h._sync_cast()
	h._flag()
	h._window_layer()
	h._update_pointer()
