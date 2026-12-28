extends SceneTree
## An elevated pet's footprint is visible on bare ground, but moving it
## across an opaque belly must leave every pixel of the belly unchanged.
const Stage=preload("res://scripts/stage.gd")
const Atlas=preload("res://scripts/atlas.gd")
var vp:SubViewport
var stage:Stage
var failures:=0

func _init():
	_run.call_deferred()

func _render() -> Image:
	stage.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

func _check(ok:bool, message:String):
	if not ok:
		failures+=1
		printerr("FAIL ",message)

func _run():
	if "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var atlas:=Atlas.new()
	atlas.setup()
	vp=SubViewport.new()
	vp.size=Vector2i(640,400)
	vp.transparent_bg=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	stage=Stage.new()
	vp.add_child(stage)
	stage.set_process(false)
	stage.set_process_input(false)
	stage.silent=true
	stage.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
	stage.configure(640.,400.,"zh",false,false,0,0.,true)
	for test in ["walking","held","front","frog","dog"]:
		stage.reset_session()
		stage.sync_cast([2,0 if test=="frog" else (5 if test=="dog" else 1)],[])
		var egg=stage._buddies[0]
		var actor=stage._buddies[1]
		egg.x=200.
		egg.floor_y=340.
		stage._pose(egg)
		var y:=roundi(egg.center.y)
		actor.floor_y=y+1.
		actor.y=96.
		if test in ["frog","dog"]:actor.laugh_time=1.
		if test=="held":stage._held=actor
		if test=="front":stage.social.front[actor]=true
		var before:Image
		for x in [430,200]:
			actor.x=x
			if actor.laugh_time>=0.:stage._laugh_pose(actor)
			else:stage._pose(actor)
			var frame:=await _render()
			if x==430:
				_check(frame.get_pixel(430,y).a>.04,test+" missing floor shadow")
				_check(frame.get_pixel(200,y).a>.98,test+" egg should be opaque")
				before=frame
			else:
				var zone:=Rect2i(195,y-1,10,3)
				_check(frame.get_region(zone).get_data()==before.get_region(zone).get_data(),test+" shadow on egg")
				_check(frame.get_pixel(430,y).a<.02,test+" stale floor shadow")
		stage.social.front.erase(actor)
	print("SHADOW TEST: 5 cases, failures ",failures)
	vp.free()
	quit(1 if failures else 0)
