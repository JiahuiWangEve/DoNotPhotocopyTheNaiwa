extends SceneTree
# Headless navigation, bilingual typesetting and hit target checks. No save file.
const Guide=preload("res://scripts/handbook.gd")
const PanelHost=preload("res://scripts/panel.gd")
var checks:=0
var failures:=0

# Use the actual panel's layout, fonts, localisation and button registration.
# Omit only the GPU draw operations so this also runs in headless builds.
class Host extends PanelHost:
	var words:=[]
	var images:=0
	func label(s:String,x:float,y:float,size:=16,c:=INK,span:=200.,centered:=false,heavy:=false):
		words.append([s,x,y,size,span])
	func surface(_r:Rect2,_color:Color,_finish:int,_radius:float):pass
	func box(_r:Rect2,_fill:Color,_radius:=10,_edge:=Color.TRANSPARENT,_border:=0,_drop:=0):pass
	func ico(_key:String,_x:float,_y:float,_s:=20,_c:=INK):pass
	func display(_s:String,_area:Rect2,_size:int,_fg:=GLOW):
		if _s=="?":images+=1
	func art(_texture:Texture2D,_area:Rect2,_mod:=Color.WHITE):images+=1
	func clear():
		hits.clear()
		words.clear()
		images=0

func _check(ok:bool,desc:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("Handbook failed: ",desc)

func _draw(h,guide):
	h.clear()
	guide.draw(h)
	var area:=Rect2(h.canvas_origin,Vector2(864,506)*h.canvas_zoom)
	for key in h.hits:
		var r:Rect2=h.hits[key]
		_check(key.begins_with("guide_") and r.has_area() and area.encloses(r),key)
		for other in h.hits:
			if key<other:_check(not r.intersects(h.hits[other]),key+" overlaps "+other)

func _init():
	var h:=Host.new()
	h.setup_fonts()
	h.d=h.model.data
	h.atlas.pets.resize(19)
	h.atlas.props.resize(9)
	var guide:=Guide.new()
	_check(Guide.TOPICS.size()==16,"index size")
	_check(Guide.TOPICS.size()==Guide.LESSONS.size() and Guide.LESSONS.has_all(Guide.TOPICS.keys()),"lesson keys")
	guide.handle("guide_next")
	_check(not guide.is_open(),"closed guard")
	guide.open("missing")
	_check(guide.topic=="index","unknown chapter fallback")
	for lang in ["zh","en"]:
		h.d.lang=lang
		h.canvas_origin=Vector2(43,85)
		h.canvas_zoom=.83 if lang=="zh" else 1.7
		for key in Guide.TOPICS:
			guide.open("index")
			_draw(h,guide)
			var id:String="guide_"+key
			_check(h.hits.size()==17 and h.hits.has(id) and h.hits.has("guide_close"),"directory "+key)
			guide.handle(id)
			guide.handle("guide_prev")
			var lessons:Array=Guide.LESSONS[key]
			for i in lessons.size():
				_check(guide.topic==key and guide.page==i,"page "+key+str(i))
				_draw(h,guide)
				var entry:Array=lessons[i]
				var content:=""
				var title:=false
				for line in h.words:
					if line[0]==h.tx(entry[1],entry[2]):title=true
					if line[1]==387 and line[3]==16:
						_check(line[2]<347 and h.ui_font.get_string_size(line[0],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=355,"overflow "+line[0])
						content+=line[0]
				_check(title and content.replace(" ","")==h.tx(entry[5],entry[6]).replace(" ",""),"copy "+key+str(i))
				var body:String=h.tx(entry[5],entry[6])
				if key=="family" and i==1:
					_check(h.tx("商店 → 场景","Shop → Scenes") in body,"family directs to scene limits")
				if key=="settings" and i==0:
					var caption:String=h.tx(entry[3],entry[4])
					_check(h.tx("角色缩放","Pet size") in caption and h.tx("显示器","Monitor") in caption,"settings controls")
					_check(h.tx("更多设置","More settings") not in body,"monitor on main settings page")
				if key=="desk" and i==0:
					_check(h.tx("人数上限","pet limit") in body and h.tx("无需先切换","without switching") in body,"independent scene limits")
				_check(h.images>0,"artwork "+key)
				_check(h.hits.has("guide_index") and h.hits.has("guide_close"),"exit "+key)
				_check(h.hits.has("guide_prev")==bool(i),"back "+key)
				_check(h.hits.has("guide_next" if i+1<lessons.size() else "guide_done"),"forward "+key)
				guide.handle("guide_next")
			_check(guide.page==lessons.size()-1,"last page clamp")
			guide.handle("guide_prev")
			_check(guide.page==maxi(0,lessons.size()-2),"previous")
			guide.handle("guide_index")
			_check(guide.topic=="index" and guide.page==0,"back to index")
			guide.handle("guide_done")
			_draw(h,guide)
			_check(not guide.is_open() and h.hits.is_empty(),"closed "+key)
	guide.open("family")
	guide.handle("guide_close")
	_check(not guide.is_open(),"close")
	h.free()
	print("Handbook: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
