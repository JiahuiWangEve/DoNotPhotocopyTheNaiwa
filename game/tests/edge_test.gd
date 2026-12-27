extends SceneTree

# Read only an isolated transparent render target. A static unfiltered draw of
# the same pose is the control for edge opacity and unchanged interior detail.
const Stage=preload("res://scripts/stage.gd")
const Model=preload("res://scripts/model.gd")
const Atlas=preload("res://scripts/atlas.gd")
const SIDE:=310
var checks:=0
var failures:=0
var edge_pixels:=0
var vp:SubViewport
var rows:Array=[]
var skin:Material

class AtlasProbe extends Node2D:
	var tex:Texture2D
	var ink:Color
	func _draw():
		# The central green frame has bright red neighbours on every side.
		draw_texture_rect_region(tex,Rect2(3.1,3.2,77.75,77.75),Rect2(8,8,8,8),ink)
		draw_texture_rect_region(tex,Rect2(90,30,5,5),Rect2(8,8,8,8),ink)
		draw_texture_rect_region(tex,Rect2(108,30,18,18),Rect2(8,8,8,8),Color.WHITE)

func _init():
	_run.call_deferred()

func check(ok:bool,why:String):
	checks+=1
	if not ok:
		if failures<16:printerr("Edge check failed: ",why)
		failures+=1

func capture()->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()

func inspect_pose(raw:Image, image:Image, center:Vector2, size:Vector2, angle:float, id:int):
	var radius:=ceili(size.length()*.5)+2
	var c:=cos(angle)
	var s:=sin(angle)
	var dark:=0
	var before:=0
	var changed:=0
	var inside:=0
	var worst:=0.
	for y in range(int(center.y)-radius,int(center.y)+radius+1):
		for x in range(int(center.x)-radius,int(center.x)+radius+1):
			var dx:=x+.5-center.x
			var dy:=y+.5-center.y
			var edge:=minf(size.x*.5-absf(dx*c+dy*s),size.y*.5-absf(dy*c-dx*s))
			if edge<-.03:continue
			var original:=raw.get_pixel(x,y).a
			var color:=image.get_pixel(x,y)
			if edge<.42:
				if original>.55:before+=1
				if color.a>.45:dark+=1
				worst=maxf(worst,color.a)
			elif edge>2.4:
				if original>.85:inside+=1
				if absf(original-color.a)>.015:changed+=1
	edge_pixels+=before
	check(dark==0,"id %d at %.2f radians, peak outer opacity %.3f"%[id,angle,worst])
	check(inside>12 and changed==0,"interior id %d, opaque %d, changed %d"%[id,inside,changed])

func _run():
	if "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var path:=OS.get_environment("MILKYFROG_VERIFY")
	var bank:=Atlas.new()
	bank.setup()
	vp=SubViewport.new()
	vp.size=Vector2i(7*SIDE,2*SIDE)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.transparent_bg=true
	root.add_child(vp)
	for row in 2:
		var stage:=Stage.new()
		vp.add_child(stage)
		stage.position.y=row*SIDE
		stage.set_process(false)
		stage.silent=true
		stage.setup(bank.pets,bank.props,bank.printer,ThemeDB.fallback_font)
		stage.expressions=bank.expressions
		stage.configure(2400.,850.,"zh",true,false,0,0.)
		stage.sync_cast(Model.ACTIVE.slice(7*row,7*row+7),[])
		skin=stage.material
		rows.append(stage)
	for pass_id in 4:
		var scale_px:float=[.58,1.,1.75,1.25][pass_id]
		var angle:float=[.36,PI*.25,-1.21,2.67][pass_id]
		for stage in rows:
			stage.material=null
			for col in stage._buddies.size():
				var b=stage._buddies[col]
				var tex:Texture2D=bank.pets[b.id]
				b.size=tex.get_size()*(Stage.HEIGHTS[b.id]*scale_px/tex.get_height())
				b.center=Vector2((col+.5)*SIDE+.21+pass_id*.11,SIDE*.5+.43)
				b.frame=tex
				b.zoom=1.
				b.squish=Vector2.ONE
				b.flip=(col+pass_id)%2==0
				b.lean=angle
				b.icon=""
				b.lid=0.
				b.mirror=false
			stage.queue_redraw()
		var raw:=await capture()
		for stage in rows:
			stage.material=skin
			stage.queue_redraw()
		var filtered:=await capture()
		if pass_id==1 and not path.is_empty():filtered.save_png(path.path_join("rotated-pets.png"))
		for stage in rows:
			for b in stage._buddies:
				inspect_pose(raw,filtered,stage.position+b.center,b.size,angle,b.id)
	var probe:=AtlasProbe.new()
	var sample:=Image.create(24,24,false,Image.FORMAT_RGBA8)
	sample.fill(Color.RED)
	sample.fill_rect(Rect2i(8,8,8,8),Color.GREEN)
	sample.generate_mipmaps()
	probe.tex=ImageTexture.create_from_image(sample)
	probe.material=skin
	probe.ink=rows[0]._mood_ink(rows[0]._buddies[0])
	probe.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for stage in rows:stage.hide()
	vp.add_child(probe)
	var frame:=await capture()
	for r in [Rect2i(4,4,76,76),Rect2i(90,30,5,5)]:
		for x in range(r.position.x,r.end.x):
			for y in range(r.position.y,r.end.y):
				var color:=frame.get_pixel(x,y)
				# RGB in a transparent viewport can be premultiplied by alpha.
				check(color.r<.015 and color.g>=color.a-.015 and color.a>.1,"atlas bleed (%d, %d) %s"%[x,y,color])
	check(frame.get_pixel(108,30).a>.99,"untagged non-character quad left intact")
	check(edge_pixels>100,"control must expose clipped edges")
	print("Rotated sprite checks: ",checks,", corrected opaque edge samples ",edge_pixels,", failures ",failures)
	quit(1 if failures else 0)
