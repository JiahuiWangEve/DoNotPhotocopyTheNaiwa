extends Node2D
# A single lightweight canvas keeps the control panel crisp on mixed-DPI displays.
const Icons = preload("res://scripts/icons.gd")
const ENCOUNTER_TITLES = preload("res://scripts/social.gd").TITLES
const ReplaySetup = preload("res://scripts/replay_setup.gd")
const ALBUM_FRAME := Rect2(221,91,596,164)
const INK := Color("43371f")
const SOFT := Color("716348")
const LINE := Color("cdb791")
const PAPER := Color("f5e8ce")
const MILK := Color("e8d8ba")
const WHITE := Color("fbefd7")
const GREEN := Color("57603a")
const MINT := Color("dedfbb")
const SUN := Color("ffbd48")
const CORAL := Color("ec8750")
const RED := Color("973f21")
const LCD := Color("484f36")
const GLOW := Color("ffface")
# Stable page IDs, in the order in which they appear in the sidebar.
const PAGES := {
	0:["繁育室","Nursery"], 2:["家族图鉴","Family"], 3:["商店","Shop"],
	1:["番茄钟","Focus"], 4:["纪念册","Album"], 6:["设置","Settings"]
}
var selecting:=-1
var recipe_page:=-1
var next_parent:=0
var reset_pending := false
# Read from the current user's Windows Startup folder, never from a save file.
enum Startup { OFF=40, ON, MOVED, FAILED, CONFLICT, UNAVAILABLE }
var startup_state:int = Startup.UNAVAILABLE
var updater := preload("res://scripts/updater.gd").new()
var update_status := ""
var release_open:=false
var release_page:=0
var release_lines:=PackedStringArray()
var release_info:Dictionary={}
const RELEASE_ROWS:=8
enum Finish {SHELL=1, KEY, GLASS, BED, SHADOW, LAMP}
var digits:=SystemFont.new()
var brand:=SystemFont.new()
var model = preload("res://scripts/model.gd").new()
var atlas = preload("res://scripts/atlas.gd").new()
var d: Dictionary
var cfg: Dictionary
var ui_font := SystemFont.new()
var bold := SystemFont.new()
var stage
var hits := {}
var hover := ""
var page := 0
var show_panel := true
var playground:=false
var play_shelf:=false
var play_tab_time:=0.
var play_item:=-1
var play_point:=Vector2.ZERO
var selected := 0
var family_pick := -1
var trait_target := -1
var width := 864
var top := 510
var panel_x := 0
var panel_y := 0
var dock_edge := 864
var notice := ""
var note_time := 0.0
var album_texture: Texture2D
var album_index := 0
var album_replay:Node2D
enum Shop { TOOLS, PROPS, TRAITS }
var shop_tab:=Shop.TOOLS
var prop_selected:=1
var prop_pick:=-1
var show_legacy:=false
var desk_ready := false
var week: Array = []
var hovered := Vector2.ZERO
var _styles := {}

func setup_fonts():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var enamel:=ShaderMaterial.new()
	enamel.shader=preload("res://scripts/enamel.gdshader")
	material=enamel
	digits.font_names=PackedStringArray(["Bahnschrift","Segoe UI","Microsoft YaHei UI"])
	digits.font_weight=600
	brand.font_names=PackedStringArray(["Trebuchet MS","Segoe UI","Microsoft YaHei UI"])
	brand.font_weight=700
	brand.font_italic=true
	for f in [ui_font,bold]:
		f.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","DengXian","Noto Sans CJK SC","Segoe UI"])
		f.allow_system_fallback = true
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	bold.font_weight = 700

func tx(zh: String, en: String) -> String:
	return en if d.lang=="en" else zh

func local(row: Array) -> String:
	return row[int(d.lang=="en")]

func fmt(seconds: float) -> String:
	var s := ceili(maxf(0,seconds))
	return "%02d:%02d" % [s/60, s%60]

func watch() -> String:
	if d.phase=="idle": return fmt(60*d.focus_min)
	return ("+" if d.phase=="extra" else "") + fmt(d.remaining)

func phase_label() -> String:
	if d.paused: return tx("已暂停","Paused")
	match d.phase:
		"focus": return tx("专注中","In focus")
		"short": return tx("短休息","Break")
		"long": return tx("长休息","Long break")
		"extra": return tx("正计时","Overtime")
	return tx("准备专注","Ready")

func surface(r:Rect2, color:Color, finish:int, radius:float):
	var half:=r.size*0.5+Vector2(8,8)
	var p:=PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),half,Vector2(-half.x,half.y)])
	var uv:=PackedVector2Array()
	var offset:=Vector2(2048.0*finish+1024.,2048.0*roundf(radius)+1024.)
	for i in 4:
		uv.append(p[i]-offset)
		p[i]+=r.get_center()
	draw_primitive(p,PackedColorArray([color,color,color,color]),uv)

func well(r:Rect2,color:=MILK,radius:=13):
	surface(r,color,Finish.BED,radius)

func keycap(r:Rect2,color:Color,hot:=false,radius:=10):
	surface(r,color.lightened(.11) if hot else color,Finish.KEY,radius)

func lamp(x:float,y:float,on:bool,size:=4.0):
	surface(Rect2(x-size,y-size,size*2,size*2),Color("e1fb77") if on else Color("ad9b74"),Finish.LAMP,size)

func shadow(x:float,y:float,w:float,h:=9.0):
	surface(Rect2(x-w,y-h,w*2,h*2),Color(.32,.20,.08,.42),Finish.SHADOW,0)

func _unknown_pet(x:float,y:float,size:int):
	# Size comes from the slot alone, so even the shadow gives no clue.
	shadow(x,y+size*.61,size*.46,size*.085)
	display("?",Rect2(x-size*.5,y-size*.5,size,size),size,SOFT)

func rule(x:float,y:float,w:float):
	draw_line(Vector2(x,y),Vector2(x+w,y),Color(.41,.30,.15,.25),1.)
	draw_line(Vector2(x,y+1),Vector2(x+w,y+1),Color(1,.99,.88,.86),1.)

func display(s:String,area:Rect2,size:int,fg:=GLOW):
	while size>10 and digits.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>area.size.x: size-=1
	var baseline:=roundf(area.get_center().y+(digits.get_ascent(size)-digits.get_descent(size))/2.)
	draw_string(digits,Vector2(area.position.x,baseline),s,HORIZONTAL_ALIGNMENT_CENTER,area.size.x,size,fg)

func box(rect: Rect2, fill: Color, radius:=10, edge:=Color.TRANSPARENT, border:=0, drop:=0):
	var key := str(fill.to_html(),radius,edge.to_html(),border,drop)
	if not _styles.has(key):
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(radius)
		style.bg_color = fill
		style.border_color = edge
		style.set_border_width_all(border)
		if drop:
			style.shadow_offset = Vector2(0,drop)
			style.shadow_color = Color(0.08,0.12,0.09,0.17)
			style.shadow_size = 1
		_styles[key] = style
	draw_style_box(_styles[key], rect)

func label(s: String, x: float, y: float, size:=16, c:=INK, span:=200.0, centered:=false, heavy:=false):
	var font := bold if heavy else ui_font
	while size>10 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > span:
		size -= 1
	var baseline := roundf(y+(font.get_ascent(size)-font.get_descent(size))/2.0)
	draw_string(font, Vector2(x,baseline), s, HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT,span,size,c)

func ico(key: String,x:float,y:float,s:=20,c:=INK):
	Icons.draw(self,key,Vector2(x,y),s,c)

func art(texture:Texture2D, area:Rect2, mod:=Color.WHITE):
	if texture==null: return
	var original := texture.get_size()
	var dims := original*minf(area.size.x/original.x,area.size.y/original.y)
	draw_texture_rect(texture,Rect2(area.get_center()-dims*0.5,dims),false,mod)

func action(id: String,r:Rect2):
	hits[id]=Rect2(r.position+Vector2(panel_x,panel_y),r.size)

func btn(id:String,r:Rect2,s:String,fill:=WHITE,fg:=INK,icon:="",sz:=15):
	var hot:=hover==id
	var face:=Color("8b9368") if fill==GREEN else fill
	keycap(r,face,hot,mini(12,int(r.size.y*.32)))
	var mid:=r.get_center()
	if s.is_empty():
		ico(icon,mid.x,mid.y,17,fg)
	else:
		var coin:=icon=="coin"
		if coin: _coin(r.position.x+17,mid.y,7.)
		var gap:=20 if coin else 0
		label(s,r.position.x+gap+3,mid.y,sz,fg,r.size.x-gap-6,true,true)
	action(id,r)

func _coin(x:float,y:float,r:float):
	surface(Rect2(x-r,y-r,2*r,2*r),Color("ffc454"),Finish.KEY,r)
	label("¥",x-r,y,maxi(10,int(r*1.37)),Color("79501e"),r*2,true,true)

func tickbox(id:String,x:float,y:float,state:bool,s:String,w:float):
	var r:=Rect2(x,y-15,w,30)
	surface(Rect2(x+3,y-9,34,18),GREEN if state else Color("ae9b7a"),Finish.GLASS,9)
	keycap(Rect2(x+(21 if state else 5),y-7.5,14,14),SUN if state else WHITE,hover==id,7)
	label(s,x+46,y,14,INK,w-47,false,hover==id and id!="hide_ui")
	action(id,r)

func discovered(parents_only:=false) -> Array:
	var ls := []
	for i in (model.BREEDABLE if parents_only else model.ACTIVE):
		if d.counts[i]>0: ls.append(i)
	return ls

func page_available(i:int) -> bool:
	return PAGES.has(i) and (i!=1 or d.focus_owned) and (i!=4 or d.album_owned)

func dock_hidden()->bool:
	return playground or (not show_panel and cfg.get("hide_ui",false))

func _draw():
	if not d or not stage: return
	hits.clear()
	if playground:
		_draw_play_shelf()
		return
	if dock_hidden() or (cfg.space==3 and get("taking_shot")):return
	if show_panel:
		draw_set_transform(Vector2(panel_x,panel_y))
		_frame()
		match page:
			0: _copier()
			1: _focus()
			2: _family()
			3: _shop()
			4: _album()
			6: _options()
		draw_set_transform(Vector2.ZERO)
	_dock()
	if release_open:
		hits.clear()
		draw_set_transform(Vector2(panel_x,panel_y))
		_release_dialog()
		draw_set_transform(Vector2.ZERO)
		return
	if (reset_pending or trait_target>=0) and show_panel:
		# The confirmation takes over the entire panel, including dock hit targets.
		hits.clear()
		draw_set_transform(Vector2(panel_x,panel_y))
		if reset_pending:_reset_dialog()
		else:_trait_dialog()
		draw_set_transform(Vector2.ZERO)
		return
	if note_time>0 and not notice.is_empty():
		var span := minf(width-14, maxf(160,ui_font.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+44))
		var pos := Vector2((width-span)/2,top+3)
		box(Rect2(pos,Vector2(span,37)),INK,18,Color.TRANSPARENT,0,2)
		label(notice,pos.x+10,pos.y+18,15,PAPER,span-20,true,true)

func _play_bounds()->Rect2:
	if not play_shelf:
		return Rect2(roundf(width*.5)-64,12,128,37) if play_tab_time>0. else Rect2()
	var w:=maxi(420,26+68*d.owned.size())
	return Rect2(roundf((width-w)*.5),12,w,132)

func _draw_play_shelf():
	var bar:=_play_bounds()
	if not bar.has_area():return
	if not play_shelf:
		keycap(bar,PAPER,hover=="play_open",16)
		label(tx("家具","Furniture"),bar.position.x+7,30,15,INK,83,true,true)
		well(Rect2(bar.end.x-35,19,24,23),MILK,6)
		display("B",Rect2(bar.end.x-35,19,24,23),14,GREEN)
		hits.play_open=bar
		return
	var placed:Array=cfg.playground_layout.placed
	var full:bool=placed.size()>=model.MAX_FURNITURE
	surface(bar,PAPER,Finish.SHELL,22)
	var x:=bar.position.x+19
	label(tx("家具  %d / %d","Furniture  %d / %d")%[placed.size(),model.MAX_FURNITURE],x,38,16,INK,114,false,true)
	var hint:=tx("拖出摆放 · 右键收回","Drag out · Right-click to store")
	if full:hint=tx("已放满 · 右键收回","Full · Right-click to store")
	elif play_item>=0:hint=tx("点空地摆放 · 右键取消","Click to place · Right-click to cancel")
	label(hint,x+116,38,14,RED if full else GREEN,bar.size.x-204,true)
	var close:=Rect2(bar.end.x-47,24,31,28)
	keycap(close,WHITE,hover=="play_close",9)
	ico("close",close.get_center().x,38,15)
	hits.play_close=close
	var start:=roundf((width-68*d.owned.size())*.5)
	for index in d.owned.size():
		var id:int=d.owned[index]
		var key:="play_prop%d"%id
		var slot:=Rect2(start+index*68+3,61,62,70)
		if id==play_item or hover==key:keycap(slot,SUN if id==play_item else WHITE,false,10)
		else:well(slot,MILK,10)
		art(atlas.props[id],Rect2(slot.position+Vector2(6,4),Vector2(50,44)))
		label(model.prop_name(id),slot.position.x+2,slot.end.y-12,13,INK,58,true,true)
		var count:=placed.count(id)
		if count:
			var center:=Vector2(slot.end.x-5,slot.position.y+5)
			draw_circle(center,10,LCD,true,-1.,true)
			display(str(count),Rect2(center-Vector2(9,9),Vector2(18,18)),13,GLOW)
		hits[key]=slot
	if play_item>=0 and not bar.has_point(play_point):
		var box_rect:Rect2=stage.placement_box(play_item,play_point)
		var art_rect:Rect2=stage.prop_art_rect(play_item,box_rect,box_rect.position.y+box_rect.size.y*.955)
		shadow(box_rect.get_center().x,box_rect.end.y-6,47,6.)
		draw_texture_rect(atlas.props[play_item],art_rect,false,Color(1.,1.,1.,.75))

func dock_rect() -> Rect2:
	# The toolbar stays put when the timer appears or finishes.
	var h:=136 if d.focus_owned and d.phase!="idle" else 104
	return Rect2(dock_edge-99,top+188-h,92,h)

func avatar_rect() -> Rect2:
	return Rect2(dock_rect().position+Vector2(14,15),Vector2(64,64))

func _dock_avatar():
	var face:=avatar_rect()
	var p:=face.get_center()
	var hot:=hover=="nursery"
	var drop_preview:bool=hot and stage._dragging and stage._held!=null
	var progress:=clampf(d.progress/model.duration(),0.,1.)
	surface(face,LCD if hot else Color("f9efdc"),Finish.BED,32)
	draw_arc(p,27.,0.,TAU,96,Color("778161") if hot else Color("d0c4a3"),4.5,true)
	if progress>0.:
		var end:float=TAU*progress-PI*.5
		var tint:=SUN if hot or not d.auto_print else GREEN
		draw_arc(p,27.,-PI*.5,end,96,tint,4.5,true)
		for angle in [-PI*.5,end]:
			draw_circle(p+Vector2.from_angle(angle)*27.,2.25,tint,true,-1.,true)
	if hot and not drop_preview:
		display("%d%%"%floori(progress*100.),Rect2(p.x-19,p.y-16,38,16),14,SUN)
		display(fmt(model.copy_seconds_left()),Rect2(p.x-20,p.y,40,16),14)
	else:
		var id:int=stage._held.id if drop_preview else model.preview()
		if id<0 or d.counts[id]<=0:
			_unknown_pet(p.x,p.y-3,26)
		else:
			shadow(p.x,p.y+18,21.,4.)
			art(atlas.pets[id],Rect2(p-Vector2(18.5,19.5),Vector2(37,37)))
		if not d.auto_print and not drop_preview:
			draw_circle(p+Vector2(19,19),8.,LCD,true,-1.,true)
			ico("pause",p.x+19,p.y+19,11,SUN)
	hits["nursery"]=face

func _dock():
	var shell:=dock_rect()
	var x:=shell.position.x
	var y:=shell.position.y
	surface(shell,PAPER,Finish.SHELL,26)
	if cfg.space!=3:hits["drag"]=Rect2(x+5,y,82,15)
	for i in 4:
		var dot:=Vector2(x+37+i*6,y+10)
		draw_circle(dot+Vector2.DOWN,1.65,WHITE,true,-1.,true)
		draw_circle(dot,1.65,GREEN if hover=="drag" else Color("b7a37e"),true,-1.,true)
	_dock_avatar()
	if d.focus_owned and d.phase!="idle":
		var row:=Rect2(x+6,y+81,80,28)
		surface(row,LCD.lightened(.11) if hover=="watch" else LCD,Finish.GLASS,10)
		if hover=="watch_toggle":draw_circle(Vector2(x+20,y+95),12,LCD.lightened(.25),true,-1.,true)
		art(atlas.tomato_paused if d.paused else atlas.tomato,Rect2(x+9,y+84,22,22))
		display(watch(),Rect2(x+32,y+81,51,28),17,SUN if d.paused else GLOW)
		hits["watch_toggle"]=Rect2(row.position,Vector2(26,28))
		hits["watch"]=Rect2(x+32,y+81,54,28)
	var yy:=shell.end.y-14.
	for i in 3:
		if i==1 and not d.album_owned: continue
		var id:String=["toggle","shot","hide"][i]
		var cx:=x+46+(i-1)*(24 if d.album_owned else 14)
		var r:=Rect2(cx-12,yy-11,24,22)
		if hover==id: keycap(r,SUN,false,7)
		ico(["menu","camera","hide"][i],cx,yy,15,INK)
		hits[id]=r

func _frame():
	surface(Rect2(10,8,844,488),Color("f4e7cd"),Finish.SHELL,29)
	for i in 2:
		draw_line(Vector2(182+i,34),Vector2(182+i,471),Color(.41,.30,.15,.23) if i==0 else Color(1,.99,.90,.93),1.)
	art(atlas.icon,Rect2(29,31,42,42))
	draw_string(brand,Vector2(73,51),"Milkyfrog",HORIZONTAL_ALIGNMENT_LEFT,102,19,INK)
	label(tx("请勿复印奶蛙","COPY DEPT."),74,65,11,SOFT,99)
	var y:=92
	for i in PAGES:
		if not page_available(i): continue
		var id:="pg%d"%i
		var r:=Rect2(28,y,137,42)
		if page==i: keycap(r,SUN,hover==id,13)
		elif hover==id: keycap(r,WHITE,true,12)
		if page==i:
			draw_circle(Vector2(45,y+21),3.7,Color("895516"))
		label(local(PAGES[i]),61,y+21,16,INK if page==i else SOFT,102,false,page==i or hover==id)
		action(id,r)
		y+=54
	rule(34,430,121)
	label(tx("图鉴 %d/%d","Pets %d/%d")%[discovered().size(),model.ACTIVE.size()],33,459,13,SOFT,84,false,true)
	btn("lang",Rect2(119,445,38,27),tx("EN","中"),WHITE,SOFT,"",13)
	label(local(PAGES[page]),207,46,23,INK,193,false,true)
	action("title",Rect2(23,16,549,60))
	_coin(600,45,11)
	label(str(d.coins),619,45,17,INK,64,false,true)
	btn("sound",Rect2(693,29,39,32),"",PAPER,INK,"silent" if cfg.mute else "sound")
	btn("collapse",Rect2(745,29,84,32),tx("收起","Fold"),PAPER,INK)

func _copy_preview(id:int, center:float,limit:=112.):
	if id<0 or d.counts[id]<=0:
		_unknown_pet(center,156,58)
		return
	var height:float = {0:120.,1:83.,6:51.,16:34.}.get(id,116.)
	var ratio:float=float(atlas.pets[id].get_width())/atlas.pets[id].get_height()
	var w:=minf(height*ratio,limit)
	height=w/ratio
	shadow(center,213,minf(w*.85,limit*.75))
	art(atlas.pets[id],Rect2(center-w*.5,214-height,w,height))

func _parent(slot:int,center:int):
	var id:int=d.source if slot==0 else d.partner
	var key:="parent%d"%slot
	var hit:=Rect2(center-54,86,108,156)
	if hover==key:well(hit,Color("f3e6c9"),15)
	_copy_preview(id,center,88.)
	for i in 2:
		var k:="turn%d%d"%[slot,i]
		var x:=center+(-55 if i==0 else 55)
		keycap(Rect2(x-11,146,22,25),WHITE,hover==k,11)
		ico("left" if i==0 else "right",x,158,12)
		action(k,Rect2(x-14,141,28,35))
	var prefix:=("A  " if slot==0 else "B  ") if d.mode==1 else ""
	label(prefix+model.name_of(id),center-62,232,14,INK,124,true,true)
	action(key,hit)

func _copier():
	if selecting>=0:
		_select_parent()
		return
	if recipe_page>=0:
		_recipes()
		return
	var target:int=model.preview()
	var known:bool=target>=0 and d.counts[target]>0
	var pair:bool=d.mode==1
	if model.debug_enabled:
		label(tx("调试加速  %d×","Debug speed  %d×")%model.debug_rate,345,46,15,RED,210,false,true)
	elif not pair:
		label(tx("点头像换原稿","Click a portrait to change the original"),318,46,13,SOFT,249,true)
	else:
		label(tx("点头像换亲本，同一种可以选两次","Pick a parent twice to pair identical pets"),318,46,13,SOFT,249,true)
	well(Rect2(205,78,625,174),Color("e8d9bc"),18)
	_parent(0,280 if pair else 309)
	if pair:
		label("+",344,157,21,SOFT,32,true,true)
		_parent(1,440)
	var machine:=591 if pair else 514
	shadow(machine,213,84,10.)
	art(atlas.printer,Rect2(machine-59,99,118,116))
	label(tx("繁育","Pairing") if pair else tx("原样复印","Copy"),machine-54,232,13,SOFT,108,true,true)
	var dest:=740 if pair else 720
	_copy_preview(target,dest)
	var predicted:=model.name_of(target) if known else (tx("随亲本","Either parent") if target<0 else tx("新成员","New species"))
	label(predicted,dest-75,232,14,GREEN if not known else INK,150,true,true)
	if target>=0:action("offspring",Rect2(dest-60,90,120,151))
	surface(Rect2(205,264,552,52),LCD,Finish.GLASS,15)
	lamp(229,290,d.auto_print,4.4)
	label((tx("繁育中","Pairing") if pair else tx("复印中","Printing")) if d.auto_print else tx("已暂停","Paused"),244,290,15,GLOW,80,false,true)
	box(Rect2(326,286,307,10),Color("758061"),5)
	box(Rect2(326,285,307,10),Color("2a2e1d"),5)
	var progress:float=clampf(d.progress/model.duration(),0,1)
	if progress>0.0: box(Rect2(327,286,maxf(6,305*progress),8),SUN,4)
	display(fmt(model.copy_seconds_left()),Rect2(638,265,114,50),25)
	var r:=Rect2(773,264,52,50)
	keycap(r,SUN,hover=="run",25)
	ico("pause" if d.auto_print else "play",799,289,23,Color("6d3b0a"))
	action("run",r)
	label(model.pair_caption(d.source,d.partner),212,340,15,INK,611,true)
	btn("md1",Rect2(206,364,132,39),tx("双亲繁育","Pair"),SUN if pair else WHITE)
	btn("md0",Rect2(348,364,132,39),tx("原样复印","Clone"),WHITE if pair else SUN)
	btn("new_pair",Rect2(500,364,141,39),tx("试个新组合","Try a new pair"),MINT)
	btn("book",Rect2(651,364,177,39),tx("配方簿   %d / %d","Recipes   %d / %d")%[d.tried.size(),model.PAIRS.size()])
	rule(207,423,619)
	label(tx("累计 %d 份","%d copies")%d.total,211,451,15,GREEN,133,false,true)
	var quick:bool=model.duration()<model.REGULAR_SECONDS
	if d.banked_seconds>0.:
		label(tx("待抵扣  %s","Time saved  %s")%fmt(d.banked_seconds),347,451,13,SOFT,289,true)
	elif quick:
		label(tx("新成员快速繁育","Quick discovery"),347,451,14,GREEN,289,true,true)
	var price:int=model.rush_price()
	var finish:bool=model.duration()-d.progress<=model.RUSH_SECONDS
	var caption:=tx("立即完成","Finish now") if finish else tx("加急 15 分钟","Rush 15 min")
	btn("rush",Rect2(648,433,179,36),caption+"   "+str(price),SUN if d.coins>=price else PAPER,INK,"coin",14)

func _select_parent():
	var slot:="A" if selecting==0 else "B"
	var cloning:bool=d.mode==0
	label(tx("选择原稿","Pick original") if cloning else tx("选择亲本 ","Pick parent ")+slot,354,46,16,GREEN,185,true,true)
	well(Rect2(205,78,625,314),Color("ebdcc2"),15)
	var pool:Array=model.ACTIVE if cloning and d.counts[model.REWARD]>0 else model.BREEDABLE
	var columns:=8 if pool.size()>14 else 7
	var stride:=76 if columns==8 else 87
	for slot_index in pool.size():
		var i:int=pool[slot_index]
		var x:int=215+(slot_index%columns)*stride
		var y:int=85+(slot_index/columns)*152
		var rect:=Rect2(x,y,stride-4,146)
		var unlocked:bool=d.counts[i]>0
		var key:="choose%d"%i
		var chosen:bool=(d.source if selecting==0 else d.partner)==i
		if chosen or key==hover:keycap(rect,SUN if chosen else WHITE,false,12)
		if unlocked:
			var h:float={1:73.,6:54.,16:39.}.get(i,96.)
			h=minf(h,(stride-14.)*atlas.pets[i].get_height()/atlas.pets[i].get_width())
			shadow(rect.get_center().x,y+108,31,5.)
			art(atlas.pets[i],Rect2(x+5,y+109-h,stride-14,h))
			label(model.name_of(i),x+2,y+126,14,INK,stride-8,true,chosen)
		else:
			_unknown_pet(rect.get_center().x,y+65,44)
		action(key,rect)
	if not cloning:label(tx("亲本会留在图鉴里。点问号可查看配方。","Parents stay in your family. Tap ? for a clue."),210,436,15,SOFT,442)
	btn("back",Rect2(687,415,139,42),tx("返回","Back"))

func _recipes():
	var routes:Array=[]
	for priority in 3:
		for p in model.PAIRS:
			var done:bool=d.tried.has(model.pair_key(p[0],p[1]))
			var ready:bool=model.can_pair(p[0],p[1])
			if priority==(2 if done else (0 if ready else 1)):routes.append(p)
	var pages:=ceili(routes.size()/8.)
	recipe_page=posmod(recipe_page,pages)
	label(tx("配方簿   %d / %d","Recipes   %d / %d")%[d.tried.size(),routes.size()],343,46,16,GREEN,210,true,true)
	label(tx("优先显示可以尝试的新组合。点配方放入双槽。","Try an available recipe first. Click to load both slots."),210,89,14,SOFT,612)
	for i in 8:
		var k:=recipe_page*8+i
		if k>=routes.size():break
		var p:Array=routes[k]
		var a:int=p[0]
		var b:int=p[1]
		var x:=207+(i%2)*316
		var y:=115+int(i/2)*74
		var r:=Rect2(x,y,305,63)
		var id:="route%d"%model.PAIRS.find(p)
		var done:bool=d.tried.has(model.pair_key(a,b))
		var ready:bool=model.can_pair(a,b)
		if ready:keycap(r,MINT if done else WHITE,hover==id,12)
		else:well(r,MILK,11)
		for j in 2:
			var parent:int=a if j==0 else b
			if d.counts[parent]>0:
				art(atlas.pets[parent],Rect2(x+10+60*j,y+9,42,44))
			else:
				_unknown_pet(x+31+60*j,y+28,26)
		label("+",x+50,y+31,16,SOFT,19,true,true)
		label("%s × %s"%[model.name_of(a),model.name_of(b)],x+125,y+20,14,INK,166,false,true)
		var result:String=model.name_of(p[2]) if d.counts[p[2]]>0 else "?"
		var state:String=tx("已配出","Done") if done else tx("可尝试","Ready") if ready else tx("缺亲本","Locked")
		label(state+"   ·   "+result,x+125,y+43,13,GREEN if ready else SOFT,169)
		action(id,r)
	btn("book_prev",Rect2(211,428,49,36),"",WHITE,INK,"left")
	label("%d / %d"%[recipe_page+1,pages],267,446,15,INK,75,true,true)
	btn("book_next",Rect2(349,428,49,36),"",WHITE,INK,"right")
	btn("back",Rect2(687,426,139,39),tx("返回","Back"))

func _focus():
	var idle:bool = d.phase=="idle"
	shadow(265,197,58,14)
	var tomato:=Rect2(205,91,117,117)
	art(atlas.tomato_paused if d.paused and not idle else atlas.tomato,tomato)
	if not idle:action("focus_tomato",tomato)
	surface(Rect2(338,79,280,136),LCD,Finish.GLASS,22)
	label(phase_label(),350,104,15,GLOW,256,true,true)
	display(watch(),Rect2(344,110,268,69),60)
	var duration:float=60.0*float(d.short_min if d.phase=="short" else d.long_min if d.phase=="long" else d.focus_min)
	var ratio:=0. if idle else (1. if d.phase=="extra" else clampf(1.-float(d.remaining)/duration,0.,1.))
	box(Rect2(372,188,212,9),Color("798464"),4)
	box(Rect2(372,187,212,9),Color("2a2e1d"),4)
	if ratio>0.: box(Rect2(373,188,maxf(6,210*ratio),7),SUN,4)
	if idle:
		btn("start",Rect2(646,91,183,48),tx("开始专注","Start focus"),SUN,INK,"",17)
		btn("break",Rect2(646,154,183,46),tx("开始休息","Take a break"))
	else:
		btn("pause",Rect2(646,91,183,48),tx("继续","Resume") if d.paused else tx("暂停","Pause"),SUN,INK,"",17)
		btn("skip",Rect2(646,154,87,46),tx("休息","Break") if d.phase=="extra" else tx("跳过","Skip"))
		btn("stop",Rect2(742,154,87,46),tx("结束","End"),WHITE,RED)
	rule(207,233,619)
	for i in 3:
		var x := 205+211*i
		var field:String=["focus_min","short_min","long_min"][i]
		label(local([["专注","Focus"],["短休息","Short break"],["长休息 · 每 4 轮","Long break · every 4"]][i]),x,258,14,SOFT,203,true)
		btn(field+"-",Rect2(x+10,275,36,32),"",PAPER,INK,"minus")
		label(tx("%d 分钟","%d min")%d[field],x+48,291,17,INK,107,true,true)
		btn(field+"+",Rect2(x+157,275,36,32),"",PAPER,INK,"plus")
	tickbox("auto_next",205,342,d.auto_next,tx("自动开始下一轮","Auto-start next session"),243)
	tickbox("overtime",457,342,d.overtime,tx("到点转正计时","Count up after focus"),233)
	label(tx("时长下轮生效","Times apply next round"),680,342,13,SOFT,149,true)
	well(Rect2(205,372,624,104),MILK,14)
	label(tx("今日专注","Today"),225,393,14,SOFT,111)
	label(tx("%d 分钟","%d min")%week[6],224,423,23,GREEN,130,false,true)
	label(tx("累计完成 %d 轮","%d sessions finished")%d.rounds,225,454,13,SOFT,137)
	var until_reward:=fmt(model.FOCUS_INTERVAL-d.focus_credit)
	label(tx("下次奖励  %s","Next reward  %s")%until_reward,303,46,13,SOFT,274,true)
	for i in 7:
		var x := 395+i*62
		var high:=maxf(3.0,41.0*week[i]/maxf(1,week.max()))
		box(Rect2(x-14,444-high,28,high),GREEN if i==6 else Color("94a072"),4)
		var date := Time.get_date_dict_from_unix_time(int(Time.get_unix_time_from_system())+Time.get_time_zone_from_system().bias*60-86400*(6-i))
		label("%d/%d"%[date.month,date.day],x-26,458,12,SOFT,52,true)
		label(str(week[i]),x-24,433-high,12,INK,48,true,true)

func active_cast()->Array:
	return cfg.cast.slice(0,cfg.limit)

func _reward_card(active:Array):
	var id:int=model.REWARD
	var known:bool=d.counts[id]>0
	var key:="pet%d"%id
	var r:=Rect2(735,85,87,255)
	var tint:=Color("ffcf75") if family_pick==id else WHITE
	if selected==id or hover==key:
		keycap(r,tint,hover==key,13)
	else:
		well(r,Color("f6dc9e") if known else Color("e3d2b2"),13)
	ico("star",779,130,20,Color("a96818") if known else SOFT)
	label(tx("全收集","Collection"),737,154,13,INK,83,true,true)
	if known:
		shadow(779,240,34,5.)
		art(atlas.pets[id],Rect2(740,174,77,64))
		label(model.name_of(id),737,257,14,INK,83,true,true)
	else:
		_unknown_pet(779,209,42)
	if not known:
		label("%d / %d"%[discovered(true).size(),model.BREEDABLE.size()],737,293,13,SOFT,83,true,true)
	elif id in active:
		box(Rect2(764,283,29,17),LCD,7)
		label("×%d"%active.count(id),764,291,11,GLOW,29,true,true)
	action(key,r)

func _family():
	var active:=active_cast()
	label(tx("桌上 %d/%d","Desk %d/%d")%[active.size(),cfg.limit],313,46,14,SOFT,89,true,true)
	label(tx("点选查看 · 再点添加 · 右键收回","Select · Click again +1 · Right −1"),396,46,13,SOFT,184,true)
	well(Rect2(205,78,625,274),Color("ebdcc2"),15)
	for slot_index in model.BREEDABLE.size():
		var i:int=model.BREEDABLE[slot_index]
		var x:int=212+(slot_index%7)*74
		var y:int=84+(slot_index/7)*132
		var rect:=Rect2(x,y,70,125)
		var key:="pet%d"%i
		var known:bool=d.counts[i]>0
		var chosen:bool=selected==i
		var n:int=active.count(i)
		if chosen or hover==key:
			var tint:=Color("ffcf75") if family_pick==i else Color("f8e8c6")
			keycap(rect,tint if chosen else WHITE,false,12)
		if known:
			var h:float = {1:58.,6:41.,16:29.}.get(i,75.)
			h=minf(h,62.*atlas.pets[i].get_height()/atlas.pets[i].get_width())
			shadow(x+35,y+94,26,4.5)
			art(atlas.pets[i],Rect2(x+4,y+95-h,62,h))
			label(model.name_of(i),x+1,y+109,13,INK,68,true,chosen)
		else:
			_unknown_pet(x+35,y+57,42)
		if n>0:
			box(Rect2(x+37,y+4,29,17),LCD,7)
			label("×%d"%n,x+37,y+12,11,GLOW,29,true,true)
		if i in model.HIDDEN: ico("star",x+13,y+15,13,Color("aa7023"))
		action(key,rect)
	_reward_card(active)
	var got:bool=d.counts[selected]>0
	var reward:bool=selected==model.REWARD
	var mystery := tx("隐藏成员","Secret") if selected in model.HIDDEN else tx("尚未发现","Undiscovered")
	if reward:mystery=model.hint(selected)
	var show_traits:bool=got and (model.has_trait(selected,1) or model.has_trait(selected,2) or model.has_trait(selected,3))
	label("No.%02d   "%model.ACTIVE.find(selected)+(model.name_of(selected) if got else mystery),210,381,18,INK,127 if show_traits else 188,false,true)
	if got:
		btn("family_traits",Rect2(584,367,55,28),tx("选性格","Traits"),MINT,INK,"",13)
		if show_traits:
			var x:=584
			for t in [3,2,1,0]:
				if not model.has_trait(selected,t):continue
				x-=61
				var n:=_variant_count(t)
				btn("variant%d"%t,Rect2(x,367,56,28),"%s %d"%[model.trait_name(t),n],WHITE if n else PAPER,INK if n else SOFT,"",12)
		label(model.bio(selected),210,407,14,INK,425)
		var count:int=active.count(selected)
		label(tx("初见 %s    ·    互动 %d 次","Met %s    ·    Taps %d")%[d.seen[selected],d.touches[selected]],210,432,13,SOFT,427)
		var origin:String=model.hint(selected) if reward else tx("繁育配方   ","Parents   ")+model.hint(selected)
		label(origin,210,456,13,GREEN,409)
		if cfg.limit==1 and count==0:
			btn("pin",Rect2(656,373,171,38),tx("替换出场","Swap pet"),SUN)
		else:
			var capacity:int=d.counts[selected]-count
			var full:bool=active.size()>=cfg.limit
			btn("cast_remove",Rect2(656,373,38,36),"",PAPER,INK if count>0 else SOFT,"minus")
			var caption:=tx("出场","On desk")
			var amount:="%d/%d"%[count,d.counts[selected]]
			var status:=caption+" "+amount
			if bold.get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=87.:
				label(status,698,391,14,INK,87,true,true)
			else:
				label(caption,698,383,12,INK,87,true,true)
				label(amount,698,399,13,INK,87,true,true)
			btn("cast_add",Rect2(789,373,38,36),"",PAPER if full or capacity<=0 else SUN,SOFT if full or capacity<=0 else INK,"plus")
		if reward:
			btn("clone_reward",Rect2(656,425,171,38),tx("原样复印","Clone"),SUN)
		else:
			btn("use",Rect2(656,425,80,38),tx("亲本 A","Slot A"))
			btn("use_b",Rect2(746,425,81,38),tx("亲本 B","Slot B"))
	elif reward:
		label(tx("集齐 %d 种奶家人后自动加入。","Joins automatically once you collect all %d species.")%model.BREEDABLE.size(),210,423,16,GREEN,580)
	else:
		label(tx("繁育线索","Parents"),210,412,15,SOFT,245)
		label(model.hint(selected),210,444,17,GREEN,425,false,true)
		var pair:Array=model.route_for(selected)
		if not pair.is_empty() and model.can_pair(pair[0],pair[1]):
			btn("try_clue",Rect2(656,407,171,40),tx("试试这对","Load pair"),SUN)
		else:
			label(tx("先找到这两位","Find both parents first"),656,425,14,SOFT,171,true)

func _shop():
	btn("shop_tools",Rect2(280,28,81,34),tx("功能","Tools"),SUN if shop_tab==Shop.TOOLS else WHITE)
	btn("shop_props",Rect2(370,28,118,34),tx("家具  %d/%d","Furniture  %d/%d")%[d.placed.size(),model.MAX_FURNITURE],SUN if shop_tab==Shop.PROPS else WHITE,INK,"",14)
	btn("shop_traits",Rect2(497,28,76,34),tx("性格","Traits"),SUN if shop_tab==Shop.TRAITS else WHITE)
	match shop_tab:
		Shop.TOOLS:_tools()
		Shop.PROPS:_furniture_shop()
		Shop.TRAITS:_trait_shop()

func legacy_props()->Array:
	var ls:=[]
	for i in model.RETIRED_PROPS:
		if i in d.owned:ls.append(i)
	return ls

func _prop_description(i:int)->Array:
	match i:
		0:return [tx("躺下，懒惰 16 秒","Lazy for 16s"),tx("40% 跟着犯困，懒惰 10 秒","40% · Lazy for 10s")]
		1:return [tx("蹦起来，快乐 14 秒","Happy for 14s"),tx("40% 一起跳，快乐 8 秒","40% · Join in, happy for 8s")]
		2:return [tx("30% 愤怒 8 秒，其余平静","30% · Angry for 8s, else calm"),tx("25% 被脚步声惹怒 6 秒","25% · Angry for 6s")]
		3:return [tx("喝口水，恢复平静","Calms down"),tx("无影响","No effect")]
		4:return [tx("看电视，快乐 14 秒","Happy for 14s"),tx("无影响","No effect")]
		5:return [tx("看看鱼，恢复平静","Calms down"),tx("35% 看鱼发呆，懒惰 8 秒","35% · Lazy for 8s")]
		6:return [tx("钻进箱子，恢复平静","Calms down"),tx("探头时 40% 让同伴快乐 8 秒","40% · Happy for 8s")]
		7:return [tx("用完后随机快乐、愤怒或懒惰","Happy, angry or lazy after use"),tx("跟随使用者的模式","Share the same mood")]
		8:return [tx("看看绿植，恢复平静","Calms down"),tx("35% 安抚愤怒的同伴","35% · Calm angry pets")]
		9:return [tx("灯下小睡，懒惰 12 秒","Lazy for 12s"),tx("30% 跟着入睡，懒惰 12 秒","30% · Lazy for 12s")]
		10:return [tx("听音乐，快乐 14 秒","Happy for 14s"),tx("35% 跟着节拍，快乐 10 秒","35% · Happy for 10s")]
		_:return [tx("提神，快乐 12 秒","Wake up, happy for 12s"),tx("50% 唤醒懒惰的同伴","50% · Wake lazy pets")]

func _furniture_shop():
	var legacy:=legacy_props()
	var items:Array=legacy if show_legacy else model.SHOP_PROPS
	well(Rect2(205,78,371,352),Color("eadbc1"),16)
	for slot in items.size():
		var i:int=items[slot]
		var id:="prop_view%d"%i
		var x:=211+(slot%3)*120
		var y:=84+(slot/3)*114
		var r:=Rect2(x,y,116,110)
		if prop_selected==i or hover==id:
			var tint:=Color("ffd17d") if prop_pick==i else Color("f8e8c6")
			keycap(r,tint if prop_selected==i else WHITE,false,13)
		shadow(x+58,y+65,35.,4.)
		art(atlas.props[i],Rect2(x+14,y+5,88,61))
		label(model.prop_name(i),x+3,y+78,14,INK,110,true,true)
		var n:int=d.placed.count(i)
		var status:=tx("已摆放 ×%d","On desk ×%d")%n if n>0 else tx("已收起","Stored")
		if i in d.owned:
			label(status,x+3,y+96,12,GREEN if i in d.placed else SOFT,110,true)
		else:
			_coin(x+44,y+96,6.5)
			label(str(model.price(i)),x+55,y+96,12,SOFT,40,false,true)
		action(id,r)
	var item:=prop_selected
	var placed:int=d.placed.count(item)
	var owned:bool=item in d.owned
	var lines:=_prop_description(item)
	well(Rect2(590,78,240,352),WHITE,16)
	shadow(710,194,72.,7.)
	art(atlas.props[item],Rect2(623,91,174,108))
	label(model.prop_name(item),602,222,19,INK,216,true,true)
	rule(611,243,198)
	label(tx("使用者","On use"),610,263,13,GREEN,199,false,true)
	label(lines[0],610,285,14,INK,202)
	label(tx("附近同伴","Nearby pets"),610,317,13,GREEN,199,false,true)
	label(lines[1],610,339,14,INK,202)
	if owned:
		if placed>0: btn("store_prop%d"%item,Rect2(611,369,41,41),"",PAPER,INK,"minus")
		label(tx("已摆放 %d","On desk %d")%placed,654,389,14,INK,112,true,true)
		btn("furn%d"%item,Rect2(768,369,41,41),"",SUN,INK,"plus")
	else:
		btn("furn%d"%item,Rect2(611,369,198,41),tx("购买并摆放   %d","Buy & place   %d")%model.price(item),SUN,INK,"coin")
	if not legacy.is_empty():
		btn("legacy_props",Rect2(702,442,127,31),tx("返回商店","Back to shop") if show_legacy else tx("旧家具  %d","Retired  %d")%legacy.size(),PAPER,INK,"",14)

func _variant_count(t:int)->int:
	var count:=0
	for index in mini(cfg.cast.size(),cfg.limit):
		if cfg.cast[index]==selected and cfg.cast_traits[index]==t:count+=1
	return count

func _trait_sources(id:int,target:int)->Array[int]:
	var choices:Array[int]=[]
	for slot in mini(cfg.cast.size(),cfg.limit):
		if cfg.cast[slot]!=id:continue
		var t:int=cfg.cast_traits[slot]
		if t!=target and t not in choices:choices.append(t)
	choices.sort()
	return choices

func _trait_dialog():
	box(Rect2(10,8,844,488),Color(.19,.14,.06,.44),29)
	surface(Rect2(183,158,498,194),PAPER,Finish.SHELL,22)
	label(tx("把哪种性格换成「%s」？","Which trait should become %s?")%model.trait_name(trait_target),200,196,19,INK,464,true,true)
	var choices:=_trait_sources(selected,trait_target)
	var x:=432-68*choices.size()
	for t in choices:
		btn("swap_from%d"%t,Rect2(x+5,227,126,40),"%s  ×%d"%[model.trait_name(t),_variant_count(t)],SUN)
		x+=136
	btn("swap_cancel",Rect2(381,291,102,33),tx("取消","Cancel"),WHITE)

func _trait_shop():
	var active:=active_cast()
	var total:=active.count(selected)
	var can_add:bool=active.size()<cfg.limit and total<d.counts[selected]
	var single:bool=cfg.limit==1 and total==0
	well(Rect2(205,78,625,88),Color("eadbc1"),16)
	btn("species_prev",Rect2(219,104,35,36),"",WHITE,INK,"left")
	shadow(307,153,32.,3.5)
	art(atlas.pets[selected],Rect2(268,85,78,69))
	label(model.name_of(selected),355,122,19,INK,176,false,true)
	label(tx("出场 %d/%d","On desk %d/%d")%[total,d.counts[selected]],533,122,15,INK,119,true,true)
	label(tx("桌上 %d/%d","Desk %d/%d")%[active.size(),cfg.limit],655,122,14,SOFT,101,true)
	btn("species_next",Rect2(780,104,35,36),"",WHITE,INK,"right")
	var effects:=["",
		tx("更易进入快乐模式","Gets happy more easily"),
		tx("更易进入愤怒模式","Gets angry more easily"),
		tx("更易进入懒惰模式","Gets lazy more easily")]
	for t in 4:
		var y:=207+t*76
		if t>0:rule(213,y-38,608)
		label(model.trait_name(t),221,y,18,INK,88,false,true)
		label(effects[t],318,y,15,SOFT,228)
		if not model.has_trait(selected,t):
			btn("unlock_trait%d"%t,Rect2(676,y-19,134,38),tx("解锁  %d","Unlock  %d")%model.TRAIT_COST,SUN,INK,"coin")
			continue
		var n:=_variant_count(t)
		if single:
			btn("variant%d"%t,Rect2(676,y-19,134,38),tx("替换出场","Swap pet"),SUN)
			continue
		if total>n:
			btn("trade%d"%t,Rect2(557,y-17,82,34),tx("换入","Swap in"),MINT,INK,"",14)
		var can_remove:bool=n>0 and cfg.cast.size()>1
		btn("recall%d"%t,Rect2(676,y-18,36,36),"",WHITE if can_remove else PAPER,INK if can_remove else SOFT,"minus")
		label(str(n),715,y,17,INK if n else SOFT,56,true,true)
		btn("variant%d"%t,Rect2(774,y-18,36,36),"",SUN if can_add else PAPER,INK if can_add else SOFT,"plus")
		if not can_remove:hits.erase("recall%d"%t)
		if not can_add:hits.erase("variant%d"%t)

func _tools():
	var tools:=[
		["focus",model.FOCUS_COST,tx("番茄钟","Focus timer"),
			tx("自定义专注和休息时长，查看近七天记录。","Set work and break times. See your week."),
			tx("专注 5 分钟，得 2 奶币，繁育快 1 分钟。","Every 5 min earns 2 coins and 1 min off breeding.")],
		["album",model.ALBUM_COST,tx("纪念册","Photo album"),
			tx("自动抓拍新互动和小剧场首演，保留最近 60 张。","Capture new encounters and skit premieres."),
			tx("点「重演」，让原班演员在照片里再演一次。","Replay the original cast in your last 60 photos.")],
		["playground",model.PLAYGROUND_COST,tx("游乐场","Playground"),
			tx("全屏和奶家人玩，随便点都不会碰到桌面。","Play full screen without clicking the desktop."),
			tx("移到屏幕顶端或按 B 布置家具，Esc 返回。","Top edge or B for furniture. Esc to return.")]
	]
	for i in tools.size():
		var row:Array=tools[i]
		var id:String=row[0]
		var y:=79+i*117
		var owned:bool=d[id+"_owned"]
		var cost:int=row[1]
		well(Rect2(205,y,625,106),Color("eadbc1"),16)
		if i==0:
			shadow(260,y+89,36.,4.)
			art(atlas.tomato,Rect2(223,y+15,75,73))
		elif i==1:
			draw_set_transform(Vector2(panel_x+260,panel_y+y+52),-.11)
			keycap(Rect2(-32,-36,64,72),WHITE,false,6)
			well(Rect2(-27,-31,54,53),MINT,4)
			art(atlas.pets[0],Rect2(-22,-30,44,51))
			draw_set_transform(Vector2(panel_x,panel_y))
		else:
			shadow(245,y+88,23.,3.)
			shadow(280,y+88,17.,3.)
			art(atlas.pets[0],Rect2(219,y+10,48,78))
			art(atlas.pets[9],Rect2(260,y+22,43,55))
		label(row[2],318,y+24,19,INK,324,false,true)
		label(row[3],318,y+54,14,SOFT,350)
		label(row[4],318,y+77,14,SOFT,350)
		var text:=tx("解锁  %d","Unlock  %d")%cost
		if owned:text=tx("进入","Play") if i==2 else tx("打开","Open")
		btn("tool_"+id,Rect2(680,y+23,129,39),text,MINT if owned else SUN,INK,"" if owned else "coin")
		var hint:=tx("已解锁","Owned") if owned else tx("永久使用","One-time purchase")
		if not owned and d.coins<cost:hint=tx("还差 %d 枚","Need %d more")%(cost-d.coins)
		label(hint,674,y+81,13,GREEN if owned else SOFT,142,true)
	rule(209,435,619)
	_coin(230,457,10.)
	label(tx("挂机每分钟得 1 枚奶币。发现新成员得 %d 枚，重复成员得 %d 枚。","Earn 1 coin per minute, %d per discovery and %d per repeat.")%[model.FRESH_COINS,model.REPEAT_COINS],253,457,14,SOFT,565)

func _album_story()->int:
	if album_index<0 or album_index>=cfg.album.size():return -1
	var item:Dictionary=cfg.album[album_index]
	if item.has("encounter") or not item.get("actors") is Array or item.actors.is_empty():return -1
	var id=item.get("story",-1)
	if (id is int or id is float) and int(id)==id and id>=0 and id<stage.ACTS.size():return int(id)
	# An intact, localized title can identify a skit even without its number.
	for i in stage.ACTS.size():
		if item.get("title","") in [stage.ACTS[i][0],stage.ACTS[i][1]]:return i
	return -1

func _can_replay_encounter()->bool:
	if album_index<0 or album_index>=cfg.album.size():return false
	var item:Dictionary=cfg.album[album_index]
	return item.get("actors") is Array and ReplaySetup.supported(str(item.get("encounter","")),item.actors)

func _album():
	btn("shoot",Rect2(416,27,144,35),tx("桌面快照","Snapshot"),SUN,INK,"camera")
	well(Rect2(205,78,625,231),Color("ebdcc2"),14)
	var n:int = cfg.album.size()
	var story_id:=_album_story()
	if n:
		if album_replay==null:art(album_texture,ALBUM_FRAME)
		var e:Dictionary = cfg.album[album_index]
		var t:String=e.title
		var kind:String=e.get("encounter","")
		if kind in ENCOUNTER_TITLES:t=local(ENCOUNTER_TITLES[kind])
		elif story_id>=0:t=local(stage.ACTS[story_id])
		if kind=="fetch":
			match e.get("ending",""):
				"reverse":t+=tx(" · 被捡的竟是我"," · Who fetched whom?")
				"crash":t+=tx(" · 一起摔了"," · Crash landing")
		label(t,219,264,16,INK,596,true,true)
		label(e.date,219,287,13,SOFT,596,true)
	else:
		art(atlas.pets[0],Rect2(421,98,196,121))
		label(tx("等一场特别的相遇","Waiting for a special encounter"),211,249,18,INK,614,true,true)
		label(tx("遇见新互动时，会自动拍下第一张照片。","New encounters are photographed automatically."),211,277,14,SOFT,614,true)
	btn("prev",Rect2(205,324,48,37),"",WHITE,INK,"left")
	label("%d / %d"%[album_index+1 if n else 0,n],257,342,15,INK,90,true,true)
	btn("next",Rect2(350,324,48,37),"",WHITE,INK,"right")
	var can_replay:=story_id>=0 or _can_replay_encounter()
	var extra:=0 if can_replay else 65
	btn("copy",Rect2(413,324,150+extra,37),tx("复制图片","Copy PNG"),MINT,INK,"copy")
	btn("folder",Rect2(576+extra,324,127+extra,37),tx("相册目录","Folder"),WHITE,INK,"folder")
	if can_replay:
		if album_replay:btn("replay",Rect2(713,324,121,37),tx("停止","Stop"),SUN,INK,"pause")
		else:btn("replay",Rect2(713,324,121,37),tx("重演","Replay"),WHITE,INK,"refresh")
	rule(207,381,619)
	var encountered:=false
	for key in d.encounters:
		if key in ENCOUNTER_TITLES:
			encountered=true
			break
	if not encountered:
		label(tx("把一个角色拖到另一个角色身上再松手，试试哪对搭档能触发特殊互动。","Drag one pet onto another and let go to try a special encounter."),205,422,14,GREEN,625,true)
	else:
		label(tx("自动留存首次互动和小剧场首演，保留最近 60 张。","Keep 60 photos, including first encounters and premieres."),205,422,14,SOFT,625,true)

func _prepare_release_notes():
	release_page=0
	release_lines.clear()
	release_info=updater.offer.duplicate()
	var notes:String=release_info.get("notes","")
	if notes.is_empty():
		notes=tx("这个版本还没有更新公告。","No release notes were provided for this version.")
	var paragraph:=TextParagraph.new()
	paragraph.width=574.
	paragraph.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	paragraph.add_string(notes,ui_font,16)
	for i in paragraph.get_line_count():
		var bounds:=paragraph.get_line_range(i)
		release_lines.append(notes.substr(bounds.x,bounds.y-bounds.x).strip_edges())

func _release_pages()->int:
	return maxi(1,ceili(float(release_lines.size())/RELEASE_ROWS))

func _release_dialog():
	var offer:=release_info
	var tag:String=offer.get("tag","")
	var version:="v"+str(ProjectSettings.get_setting("application/config/version"))
	var busy:=not updater._state.is_empty()
	box(Rect2(10,8,844,488),Color(.19,.14,.06,.48),29)
	surface(Rect2(102,31,660,442),PAPER,Finish.SHELL,26)
	art(atlas.icon,Rect2(133,57,49,49))
	label(tx("发现新版本  ","Update available  ")+"v"+tag.trim_prefix("v"),196,69,23,INK,495,false,true)
	var amount:="%.1f MB"%(int(offer.get("bytes",0))/1048576.)
	label(tx("当前版本  ","Installed  ")+version+"    ·    "+amount,197,97,14,SOFT,490)
	well(Rect2(131,122,602,220),WHITE,15)
	var start:=release_page*RELEASE_ROWS
	for i in mini(RELEASE_ROWS,release_lines.size()-start):
		label(release_lines[start+i],146,144+i*25,16,INK,574)
	var pages:=_release_pages()
	if pages>1:
		if release_page>0:btn("release_prev",Rect2(577,351,39,28),"",WHITE,INK,"left")
		label("%d / %d"%[release_page+1,pages],617,365,14,SOFT,76,true,true)
		if release_page+1<pages:btn("release_next",Rect2(694,351,39,28),"",WHITE,INK,"right")
	label(tx("更新时会自动保存进度并重启游戏。","Your game will save and restart after downloading."),135,365,14,GREEN,435)
	btn("release_later",Rect2(348,396,172,45),tx("后台更新","Run in background") if busy else tx("稍后再说","Later"),WHITE)
	if busy:
		well(Rect2(535,396,197,45),MINT)
		label(updater.label_text(d.lang=="en"),535,418,16,INK,197,true,true)
	else:
		btn("release_install",Rect2(535,396,197,45),tx("立即更新","Update now"),SUN,INK,"",16)

func _update_hint()->String:
	match update_status:
		"available":return tx("有新版本","Update available")
		"latest":return tx("已是最新版本","Up to date")
		"updated":return tx("更新成功","Update installed")
		"network":return tx("更新失败 · 连接中断","Connection failed")
		"slow":return tx("更新失败 · 下载过慢","Download too slow")
		"disk":return tx("更新失败 · 检查空间和权限","Check space and access")
		"invalid":return tx("更新包校验失败","Verification failed")
		"save":return tx("存档失败，更新已取消","Could not save")
		"unsupported":return tx("需 Windows 正式版","Windows release only")
		"restored":return tx("更新失败 · 已恢复旧版","Previous build restored")
		"":return tx("更新后重启","Restarts game")
		_:return tx("更新失败，请重试","Update failed")

func _update_failed()->bool:
	return update_status not in ["","latest","updated","available"]

func _options():
	var layouts:=[1,0,3]
	var names:=[["桌角模式","Corner"],["横向散步","Horizontal walk"],["全桌面放养","Full desktop roam"]]
	for i in 3:
		btn("space%d"%layouts[i],Rect2(205+213*i,87,203,40),local(names[i]),SUN if cfg.space==layouts[i] else WHITE)
	var cap:=local([["桌角人数","Corner limit"],["散步人数","Walk limit"],["放养人数","Roam limit"]][layouts.find(cfg.space)])
	for i in 3:
		var x:=205+213*i
		var key:String=["scale","limit","screen"][i]
		var title:String=[tx("缩放","Zoom"),cap,tx("显示器","Monitor")][i]
		var txt:String=[str(cfg.scale)+"%",str(cfg.limit),str(int(cfg.screen)+1)+" / "+str(DisplayServer.get_screen_count())][i]
		well(Rect2(x,140,203,78),MILK,12)
		label(title,x+2,158,14,SOFT,199,true,true)
		label(txt,x+42,191,16,INK,119,true,true)
		btn(key+"-",Rect2(x+11,174,34,34),"",WHITE,SOFT if key=="limit" and cfg.limit<=1 else INK,"minus")
		btn(key+"+",Rect2(x+158,174,34,34),"",WHITE,SOFT if key=="limit" and cfg.limit>=model.cast_limit_for(cfg.space) else INK,"plus")
	tickbox("hide_ui",206,244,cfg.hide_ui,tx("隐藏 UI（右键角色展开菜单）","Hide UI (right-click a pet for menu)"),286)
	tickbox("behind",508,244,cfg.behind,tx("置于桌面底层","Behind apps"),316)
	tickbox("mute",206,278,cfg.mute,tx("静音","Mute"),286)
	tickbox("fullscreen",508,278,cfg.fullscreen,tx("全屏时自动隐藏","Hide during fullscreen apps"),316)
	tickbox("newpet",206,312,cfg.newpet,tx("新成员自动出场","Auto-place new pets"),286)
	if d.focus_owned:tickbox("quiet",206,346,cfg.quiet,tx("专注时安静陪伴","Quiet while focusing"),286)
	if startup_state==Startup.MOVED:
		tickbox("startup",508,312,true,tx("开机自启动 · 旧位置","Start at login · Old path"),209)
		btn("startup_update",Rect2(720,298,110,26),tx("更新路径","Update path"),PAPER,INK,"",13)
	else:
		var title:=tx("开机自启动","Start at login")
		if startup_state in [Startup.FAILED,Startup.CONFLICT]:
			title+=tx(" · 点击重试"," · Retry")
		tickbox("startup",508,312,startup_state==Startup.ON,title,316)
	well(Rect2(205,375,629,46),MINT if model.debug_enabled else MILK,11)
	tickbox("debug",211,398,model.debug_enabled,tx("调试加速  ·  F6","Debug speed  ·  F6"),174)
	if model.debug_enabled:
		label(tx("F7  齐跳","F7  Jump"),385,398,13,SOFT,78,true)
		btn("debug_reset",Rect2(709,383,116,30),tx("调试重置","Reset save"),Color("ffdbb0"),RED,"",14)
	for i in model.DEBUG_RATES.size():
		var rate: int = model.DEBUG_RATES[i]
		var r:=Rect2(475+75*i,383,69,30)
		btn("boost%d"%i,r,"%d×"%rate,SUN if model.debug_enabled and model.debug_rate==rate else WHITE)
	var retry:=_update_failed() and update_status!="unsupported"
	var caption:=tx("重试更新","Retry update") if retry else updater.label_text(d.lang=="en")
	if update_status=="available":caption=tx("查看更新","View update")
	btn("update",Rect2(205,437,138,42),caption,MINT,INK,"",15)
	var version:="v"+str(ProjectSettings.get_setting("application/config/version"))
	if update_status.is_empty():
		label(version+"  ·  "+_update_hint(),349,458,13,SOFT,158,true)
	else:
		label(version,349,448,12,SOFT,158,true)
		label(_update_hint(),349,467,13,RED if _update_failed() else GREEN,158,true,true)
	btn("hidetray",Rect2(515,437,152,42),tx("藏入托盘","Hide in tray"),WHITE,INK,"hide")
	btn("exit",Rect2(680,437,154,42),tx("保存并退出","Save & quit"),Color("ffdbb0"),RED,"exit")

func _reset_dialog():
	box(Rect2(10,8,844,488),Color(.19,.14,.06,.48),29)
	surface(Rect2(138,93,588,317),PAPER,Finish.SHELL,25)
	label(tx("清空当前存档？","Reset this save?"),172,137,23,INK,520,true,true)
	label(tx("此操作无法撤销。重置后将从奶蛙和奶鸡重新开始。","This cannot be undone. Start over with Milkyfrog and Milky Rooster."),166,174,15,RED,532,true,true)
	rule(175,198,514)
	label(tx("将清空全部进度，包括图鉴、配方、奶币、家具、已购功能、","All progress will be erased, including pets, recipes, coins, furniture,"),165,224,15,INK,534,true)
	label(tx("番茄钟记录、互动和剧场记录、纪念册里的照片文件。","tools, focus history, encounters, skits and album photos."),165,249,15,INK,534,true)
	label(tx("保留偏好和调试倍率，繁育将暂停。","Preferences and debug speed stay. Breeding will pause."),165,290,14,GREEN,534,true)
	btn("reset_cancel",Rect2(231,331,189,45),tx("取消","Cancel"),WHITE)
	btn("reset_confirm",Rect2(444,331,189,45),tx("确认清空","Erase all progress"),Color("ffb28c"),RED)
