extends SceneTree
## Static design comparison only. No game scene, player settings or save data.
## Run with --path game --script <absolute path to this file> -- --verify

const SIZE := Vector2i(896, 632)
const SCALE := 2

class Sheet extends Node2D:
	const Icons = preload("res://scripts/icons.gd")
	const INK := Color("43371f")
	const MUTED := Color("6f6754")
	const SHELL := Color("f5e8ce")
	const LCD := Color("484f36")
	const LIME := Color("ffface")
	const GOLD := Color("ffbd48")
	const HERB := Color("52603b")
	const FONT_NAMES := ["Microsoft YaHei UI","Microsoft YaHei","DengXian","Noto Sans CJK SC","Segoe UI"]
	const PROGRESS := .65
	var bank = preload("res://scripts/atlas.gd").new()
	var regular := SystemFont.new()
	var heavy := SystemFont.new()
	var digits := SystemFont.new()
	var brand := SystemFont.new()
	var origin := Vector2.ZERO

	func _ready():
		bank.setup()
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var enamel:=ShaderMaterial.new()
		enamel.shader=preload("res://scripts/enamel.gdshader")
		material=enamel
		for font in [regular,heavy]:
			font.font_names=PackedStringArray(FONT_NAMES)
			font.allow_system_fallback=true
		heavy.font_weight=700
		digits.font_names=PackedStringArray(["Bahnschrift","Segoe UI"])
		digits.font_weight=600
		brand.font_names=PackedStringArray(["Trebuchet MS","Segoe UI"])
		brand.font_italic=true
		brand.font_weight=700

	func place(p:Vector2):
		origin=p
		draw_set_transform(origin)

	func text(s:String,x:float,y:float,font:Font,size:int,c:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
		# Draw glyphs at the final resolution without upsampling their raster.
		size*=SCALE
		x*=SCALE
		y*=SCALE
		draw_set_transform(origin,0.,Vector2.ONE/SCALE)
		var span:=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		if align==HORIZONTAL_ALIGNMENT_CENTER: x-=span*.5
		var baseline:=y+(font.get_ascent(size)-font.get_descent(size))*.5
		draw_string(font,Vector2(roundf(x),roundf(baseline)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
		draw_set_transform(origin)

	func art(image:Texture2D,x:float,y:float,s:float):
		var dims:=image.get_size()
		dims*=s/maxf(dims.x,dims.y)
		draw_texture_rect(image,Rect2(Vector2(x,y)-dims*.5,dims),false)

	# Feed the same rounded surfaces as panel.gd to the game's material.
	func surface(r:Rect2,color:Color,finish:int,radius:float):
		var half:=r.size*.5+Vector2(8,8)
		var p:=PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),half,Vector2(-half.x,half.y)])
		var uv:=PackedVector2Array()
		var offset:=Vector2(2048.*finish+1024.,2048.*roundf(radius)+1024.)
		for i in 4:
			uv.append(p[i]-offset)
			p[i]+=r.get_center()
		draw_primitive(p,PackedColorArray([color,color,color,color]),uv)

	func grip(x:float,y:float,vertical:=false):
		for j in 4:
			var p:=Vector2(x,y)+(Vector2.DOWN if vertical else Vector2.RIGHT)*(j-1.5)*6.
			draw_circle(p+Vector2.DOWN,1.65,Color("fffce9"),true,-1.,true)
			draw_circle(p,1.65,Color("b7a37e"),true,-1.,true)

	func tools(mid:Vector2,full:bool,step:float):
		var names:=["menu","camera","hide"] if full else ["menu","hide"]
		for j in names.size():
			Icons.draw(self,names[j],mid+Vector2.RIGHT*(j-(names.size()-1)*.5)*step,15.,INK)

	func timer(x:float,y:float,w:float):
		surface(Rect2(x,y,w,28),LCD,3,10)
		art(bank.tomato,x+15,y+14,22)
		text("18:24",x+16+w*.47,y+13.5,digits,17 if w<91 else 19,LIME,HORIZONTAL_ALIGNMENT_CENTER)

	func meter(x:float,y:float,w:float):
		surface(Rect2(x,y,w,35),LCD,3,11)
		art(bank.pets[11],x+19,y+17,29)
		text("繁育",x+39,y+12,heavy,11,LIME)
		text("65%",x+w-9-29,y+12,digits,14,LIME)
		var left:=Vector2(x+41,y+25)
		draw_line(left,left+Vector2.RIGHT*(w-54),Color("292e21"),5.,true)
		draw_line(left,left+Vector2.RIGHT*(w-54)*PROGRESS,GOLD,4.,true)
		for p in [left,left+Vector2.RIGHT*(w-54)*PROGRESS]:
			draw_circle(p,2.,GOLD,true,-1.,true)

	func card(cx:float,cy:float,full:bool):
		var h:=121. if full else 88.
		place(Vector2(cx-64,roundf(cy-h*.5)))
		surface(Rect2(0,0,128,h),SHELL,1,19)
		grip(64,10)
		meter(9,19,110)
		if full: timer(9,60,110)
		tools(Vector2(64,h-17),full,36.)

	func pendant(cx:float,cy:float,full:bool):
		var h:=136. if full else 104.
		place(Vector2(cx-46,roundf(cy-h*.5)))
		surface(Rect2(0,0,92,h),SHELL,1,26)
		grip(46,10)
		var p:=Vector2(46,47)
		surface(Rect2(14,15,64,64),Color("f9efdc"),4,32)
		draw_arc(p,27.,0,TAU,120,Color("d0c4a3"),4.5,true)
		draw_arc(p,27.,-PI*.5,TAU*PROGRESS-PI*.5,104,HERB,4.5,true)
		for a in [-PI*.5,TAU*PROGRESS-PI*.5]:
			draw_circle(p+Vector2.from_angle(a)*27.,2.25,HERB,true,-1.,true)
		surface(Rect2(23,61,46,9),Color(.36,.24,.10,.38),5,0)
		art(bank.pets[11],46,46,37)
		if full: timer(6,81,80)
		tools(Vector2(46,h-14),full,24.)

	func strip(cx:float,cy:float,full:bool):
		var w:=322. if full else 202.
		place(Vector2(cx-w*.5,cy-26))
		surface(Rect2(0,0,w,52),SHELL,1,19)
		grip(11,26,true)
		meter(21,8,110)
		if full: timer(139,12,94)
		tools(Vector2(w-(46 if full else 36),26),full,27.)

	func heading(mark:String,title:String,hint:String,y:int):
		text(mark,32,y-10,brand,24,HERB)
		text(title,65,y-10,heavy,20,INK)
		text(hint,33,y+17,regular,13,MUTED)

	func _draw():
		draw_rect(Rect2(0,0,896,632),Color("f7f3e8"))
		draw_rect(Rect2(0,104,896,528),Color("e7e7d9"))
		art(bank.icon,50,36,38)
		text("Milkyfrog",76,36,brand,22,INK)
		text("桌面挂件方案",733,35,heavy,22,INK)
		text("布局",33,84,heavy,15,HERB)
		text("初始状态",375,84,heavy,15,HERB,HORIZONTAL_ALIGNMENT_CENTER)
		text("解锁番茄钟和纪念册后",694,84,heavy,15,HERB,HORIZONTAL_ALIGNMENT_CENTER)
		for y in [104,291,484]:
			draw_line(Vector2(25,y),Vector2(871,y),Color("cbccbb"),1.,true)
		heading("A","双行小卡","繁育和专注分两行显示",196)
		heading("B","头像进度环","繁育进度绕着头像走",386)
		heading("C","横向细条","贴着任务栏横向摆放",551)
		for full in [false,true]:
			var x:=694. if full else 375.
			card(x,196.,full)
			pendant(x,386.,full)
			strip(x,551.,full)
		place(Vector2.ZERO)

func _init():
	render.call_deferred()

func render():
	if "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var view:=SubViewport.new()
	view.size=SIZE*SCALE
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.canvas_transform=Transform2D.IDENTITY.scaled(Vector2.ONE*SCALE)
	view.add_child(Sheet.new())
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://../preview/Milkyfrog-Dock-Concepts.png").simplify_path()
	var err:=view.get_texture().get_image().save_png(path)
	print("Dock concepts ",path," ",error_string(err))
	view.free()
	quit(0 if err==OK else 1)
