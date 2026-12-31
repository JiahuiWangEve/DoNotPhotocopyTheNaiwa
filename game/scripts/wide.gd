extends RefCounted

## Only reflow the two content panes. All controls use the same game actions
## and model selection as their compact counterparts.
static func family(h,area:Rect2) -> void:
	var active:Array=h.active_cast()
	var details:=clampf(area.size.x*.412,338.,480.)
	var left:=Rect2(area.position,Vector2(area.size.x-details-16,area.size.y))
	h.well(left,Color("ebdcc2"),15)
	var cell:Vector2=(left.size-Vector2(14,14))/Vector2(4,4)
	for slot in h.model.ACTIVE.size():
		var offset:=Vector2(slot%4,floori(slot/4.))*cell
		var tile:=Rect2(left.position+Vector2(10,10)+offset,cell-Vector2(6,6))
		_portrait(h,tile,h.model.ACTIVE[slot],active)
	var right:=Rect2(left.end.x+16,area.position.y,details,area.size.y)
	h.well(right,Color("efe1c4"),15)
	var id:int=h.selected
	var x:=right.position.x+18
	var w:=details-36
	var y:=right.position.y
	var height:=right.size.y
	var owned:int=h.d.counts[id]
	var reward:bool=id not in h.model.BREEDABLE
	var title:String=h.tx("隐藏成员","Secret") if id in h.model.HIDDEN else h.tx("尚未发现","Undiscovered")
	if reward:title=h.model.hint(id)
	if owned:title=h.model.name_of(id)
	h.label("No.%02d   "%h.model.ACTIVE.find(id)+title,x,y+28,18,h.INK,w-100,false,true)
	h.label(h.tx("桌上 %d/%d","Desk %d/%d")%[active.size(),h.cfg.limit],x+w-96,y+28,14,h.SOFT,96,true,true)
	h.rule(x,y+49,w)
	if not owned:
		_clue(h,id,Rect2(x,y+56,w,height-72))
		return
	var portrait:=minf(height*.25,w*.33)
	var mid:=y+height*.293
	var detail:Texture2D=h.atlas.pets[id]
	h.shadow(x+portrait*.5,mid+portrait*.48*minf(1.,float(detail.get_height())/detail.get_width()),portrait*.38,5.)
	h.art(h.atlas.pets[id],Rect2(x,mid-portrait*.5,portrait,portrait))
	var name_x:=x+portrait+12
	var span:=w-portrait-12
	_bio(h,h.model.bio(id),name_x,mid-32,span)
	var met:String=h.d.seen[id]
	h.label(h.tx("初见  %s","Met  %s")%("—" if met.is_empty() else met),name_x,mid+5,14,h.SOFT,span)
	h.label(h.tx("互动  %d 次","Taps  %d")%h.d.touches[id],name_x,mid+26,14,h.SOFT,span)
	var elapsed:=floori(h.d.companions.get(str(id),0.))
	var duration:String=h.tx("%d 小时 %02d 分","%dh %02dm")%[elapsed/3600,elapsed/60%60] if elapsed>=3600 else h.tx("%d 分 %02d 秒","%dm %02ds")%[elapsed/60,elapsed%60]
	h.label(h.tx("陪伴  ","Together  ")+duration,name_x,mid+47,14,h.SOFT,span)
	var clue:String=h.model.hint(id)
	if not reward and id not in h.model.STARTERS:clue=h.tx("繁育配方   ","Parents   ")+clue
	h.label(clue,x,y+height*.49,15,h.GREEN,w,true,true)
	var rows:=y+height*.56
	var kinds:=[]
	for t in 4:
		if h.model.has_trait(id,t):kinds.append(t)
	h.btn("family_traits",Rect2(x,rows,84 if kinds.size()>1 else w,34),h.tx("选性格","Traits"),h.MINT,h.INK,"",14)
	if kinds.size()>1:
		var spacing:=(w-84)/kinds.size()
		for i in kinds.size():
			var kind:int=kinds[i]
			var n:int=h._variant_count(kind)
			var text:="%s %d"%[h.model.trait_name(kind),n]
			h.btn("variant%d"%kind,Rect2(x+90+i*spacing,rows,spacing-6,34),text,h.WHITE if n else h.PAPER,h.INK if n else h.SOFT,"",13)
	h.rule(x,y+height*.695,w)
	var count:=active.count(id)
	var add_y:=y+height*.732
	if h.cfg.limit==1 and count==0:
		h.btn("pin",Rect2(x,add_y,w,37),h.tx("替换出场","Swap pet"),h.SUN)
	else:
		var available:bool=active.size()<h.cfg.limit and count<owned
		h.btn("cast_remove",Rect2(x,add_y,48,37),"",h.WHITE,h.INK if count>0 else h.SOFT,"minus")
		h.label(h.tx("出场 %d / %d","On desk %d / %d")%[count,owned],x+55,add_y+18,16,h.INK,w-110,true,true)
		h.btn("cast_add",Rect2(x+w-48,add_y,48,37),"",h.SUN if available else h.PAPER,h.INK if available else h.SOFT,"plus")
	var foot:=right.end.y-55
	if reward:h.btn("clone_reward",Rect2(x,foot,w,38),h.tx("原样复印","Clone"),h.SUN)
	else:
		h.btn("use",Rect2(x,foot,w*.5-6,38),h.tx("亲本 A","Slot A"))
		h.btn("use_b",Rect2(x+w*.5+6,foot,w*.5-6,38),h.tx("亲本 B","Slot B"))

static func _bio(h,text:String,x:float,cy:float,w:float) -> void:
	# Avoid a dangling last word on short Chinese descriptions. At the
	# smallest wide size longer English descriptions can take three lines.
	if h.ui_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<=w:
		h.label(text,x,cy,15,h.INK,w)
		return
	var paragraph:=TextParagraph.new()
	paragraph.width=minf(w,ceilf(text.length()*.5)*15+5) if h.d.lang=="zh" else w
	paragraph.break_flags=TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	var size:=15
	paragraph.add_string(text,h.ui_font,size)
	while paragraph.get_line_count()>3 and size>11:
		size-=1
		paragraph.clear()
		paragraph.add_string(text,h.ui_font,size)
	var y:=cy-10*(paragraph.get_line_count()-1)
	for i in paragraph.get_line_count():
		var span:=paragraph.get_line_range(i)
		h.label(text.substr(span.x,span.y-span.x).strip_edges(),x,y,size,h.INK,w)
		y+=20

static func _portrait(h,r:Rect2,id:int,active:Array) -> void:
	var key:="pet%d"%id
	var reward:bool=id not in h.model.BREEDABLE
	var chosen:bool=id==h.selected
	var known:bool=h.d.counts[id]>0
	if chosen or h.hover==key:
		var tint:=Color("ffcf75") if h.family_pick==id else Color("f8e8c6")
		h.keycap(r,tint if chosen else h.WHITE,false,12)
	var mid:=r.get_center()
	if known:
		var texture:Texture2D=h.atlas.pets[id]
		var size:float={1:.77,6:.55,16:.4}.get(id,1.)
		var tall:=minf((r.size.y-40)*size,(r.size.x-10)*texture.get_height()/texture.get_width())
		h.shadow(mid.x,r.end.y-29,r.size.x*.31,4.)
		h.art(texture,Rect2(r.position.x+5,r.end.y-29-tall,r.size.x-10,tall))
		h.label(h.model.name_of(id),r.position.x+2,r.end.y-14,14,h.INK,r.size.x-4,true,chosen)
	else:
		h._unknown_pet(mid.x,mid.y-6,45)
		if id==h.model.SNAIL:
			h.label("%d / %d"%[h.d.patient_jobs,h.model.PATIENCE],r.position.x,r.end.y-14,13,h.SOFT,r.size.x,true,true)
		elif reward:
			h.label("%d / %d"%[h.discovered(true).size(),h.model.BREEDABLE.size()],r.position.x,r.end.y-14,13,h.SOFT,r.size.x,true,true)
	if reward:h.ico("star",r.position.x+13,r.position.y+14,14,Color("aa7023"))
	var n:=active.count(id)
	if n>0:
		h.box(Rect2(r.end.x-35,r.position.y+4,31,18),h.LCD,7)
		h.label("×%d"%n,r.end.x-35,r.position.y+13,12,h.GLOW,31,true,true)
	h.action(key,r)

static func _clue(h,id:int,r:Rect2) -> void:
	var x:=r.position.x
	var w:=r.size.x
	var cy:=r.get_center().y
	h._unknown_pet(r.get_center().x,cy-91,68)
	if id==h.model.SNAIL:
		h.label(h.tx("原速完成 20 次一小时复印","Finish 20 one-hour jobs at normal speed"),x,cy+8,16,h.GREEN,w,true,true)
		h.label(h.tx("离线和专注算数，加急不算","Offline and focus count. No boosts."),x,cy+37,13,h.SOFT,w,true)
		h.label("%d / %d"%[h.d.patient_jobs,h.model.PATIENCE],x,cy+81,20,h.INK,w,true,true)
		return
	if id==h.model.REWARD:
		h.label(h.tx("集齐 %d 种奶家人后自动加入。","Collect all %d species to unlock.")%h.model.BREEDABLE.size(),x,cy+12,16,h.GREEN,w,true,true)
		h.label("%d / %d"%[h.discovered(true).size(),h.model.BREEDABLE.size()],x,cy+67,19,h.INK,w,true,true)
		return
	h.label(h.tx("繁育线索","Parents"),x,cy-14,15,h.SOFT,w,true)
	h.label(h.model.hint(id),x,cy+23,18,h.GREEN,w,true,true)
	var pair:Array=h.model.route_for(id)
	if not pair.is_empty() and h.model.can_pair(pair[0],pair[1]):
		h.btn("try_clue",Rect2(x,cy+78,w,40),h.tx("试试这对","Load pair"),h.SUN)
	else:
		h.label(h.tx("先找到这两位","Find both parents first"),x,cy+95,14,h.SOFT,w,true)

static func replay_frame(area:Rect2)->Rect2:
	return Rect2(area.position+Vector2(12,12),Vector2(_viewer_width(area)-24,area.size.y-133))

static func _viewer_width(area:Rect2)->float:
	return area.size.x-clampf(area.size.x*.295,236.,345.)-16.

static func _story(h,e:Dictionary,index:int) -> int:
	if index==h.album_index:return h._album_story()
	if e.has("encounter") or not e.get("actors") is Array or e.actors.is_empty():return -1
	var id=e.get("story",-1)
	if (id is int or id is float) and id==int(id) and id>=0 and id<h.stage.ACTS.size():return int(id)
	for i in h.stage.ACTS.size():
		if e.get("title","") in [h.stage.ACTS[i][0],h.stage.ACTS[i][1]]:return i
	return -1

static func _photo_title(h,e:Dictionary,story:int) -> String:
	var kind:String=e.get("encounter","")
	var t:String=e.title
	if kind in h.ENCOUNTER_TITLES:t=h.local(h.ENCOUNTER_TITLES[kind])
	elif story>=0:t=h.local(h.stage.ACTS[story])
	if kind=="fetch":
		match e.get("ending",""):
			"reverse":t+=h.tx(" · 被捡的竟是我"," · Who fetched whom?")
			"crash":t+=h.tx(" · 一起摔了"," · Crash landing")
	return t

static func _album_top(h)->int:
	if h.cfg.album.is_empty():return 57
	for key in h.d.encounters:
		if key in h.ENCOUNTER_TITLES:return 57
	return 82

# Use the same geometry for navigation and drawing, including the first-photo hint.
static func album_rows(h)->int:
	return maxi(1,floori((h.body_area.size.y-_album_top(h)-55)/56.))

static func album(h,area:Rect2) -> void:
	var n:int=h.cfg.album.size()
	var frame:=replay_frame(area)
	var w:=_viewer_width(area)
	var x:=area.position.x
	var foot:=area.end.y-43
	var selected:int=h.album_index
	h.well(Rect2(area.position,Vector2(w,area.size.y-59)),Color("ebdcc2"),15)
	if n:
		if h.album_replay==null:h.art(h.album_texture,frame)
		var e:Dictionary=h.cfg.album[selected]
		h.label(_photo_title(h,e,h._album_story()),x+14,foot-66,17,h.INK,w-28,true,true)
		h.label(e.date,x+12,foot-39,13,h.SOFT,w-24,true)
	else:
		h.art(h.atlas.pets[0],frame.grow(-33))
		h.label(h.tx("等一场特别的相遇","Waiting for a special encounter"),x+10,foot-66,17,h.INK,w-20,true,true)
		h.label(h.tx("把一只拖到另一只身上松手，试试哪对搭档会触发互动。","Drag one pet onto another and let go to try a special encounter."),x+10,foot-39,14,h.GREEN,w-20,true)
	var replayable:bool=h._album_story()>=0 or h._can_replay_encounter()
	var step:=(w+12)/(4. if replayable else 3.)
	h.btn("shoot",Rect2(x,foot,step-12,40),h.tx("桌面快照","Snapshot"),h.SUN)
	h.btn("copy",Rect2(x+step,foot,step-12,40),h.tx("复制图片","Copy PNG"),h.MINT)
	h.btn("folder",Rect2(x+step*2,foot,step-12,40),h.tx("相册目录","Folder"))
	if replayable:
		var txt:String=h.tx("停止","Stop") if h.album_replay else h.tx("重演","Replay")
		h.btn("replay",Rect2(x+step*3,foot,step-12,40),txt,h.SUN if h.album_replay else h.MINT)
	var list_x:=x+w+16
	var span:=area.end.x-list_x
	var y:=area.position.y
	h.well(Rect2(list_x,y,span,area.size.y),Color("efe1c4"),15)
	h.label(h.tx("最近照片","Recent photos"),list_x+17,y+27,16,h.INK,span-84,false,true)
	if n:h.label(str(n),area.end.x-61,y+27,14,h.SOFT,46,true,true)
	var top:=_album_top(h)
	if top==82:h.label(h.tx("试试把一只拖到另一只身上","Try dragging one pet onto another"),list_x+17,y+52,13,h.GREEN,span-34)
	h.rule(list_x+14,y+top-8,span-28)
	var rows:=album_rows(h)
	var pages:=ceili(float(n)/rows)
	var first:=floori(float(selected)/rows)*rows
	var stride:=(area.size.y-top-55)/rows
	for i in range(first,mini(n,first+rows)):
		var id:="photo_%d"%i
		var row:=Rect2(list_x+10,y+top+(i-first)*stride,span-20,stride-6)
		var item:Dictionary=h.cfg.album[i]
		var cy:=row.get_center().y
		if selected==i or h.hover==id:h.keycap(row,h.MINT if selected==i else h.WHITE,false,10)
		var story:=_story(h,item,i)
		var replay_ok:bool=story>=0 or (item.get("actors") is Array and h.ReplaySetup.supported(str(item.get("encounter","")),item.actors))
		h.ico("play" if replay_ok else "camera",list_x+29,cy,16,h.GREEN)
		h.label(_photo_title(h,item,story),list_x+46,cy-10,14,h.INK,span-65,false,selected==i)
		h.label(item.date,list_x+46,cy+11,12,h.SOFT,span-65)
		h.action(id,row)
	if not n:h.label(h.tx("首次互动会自动留影","First encounters save here"),list_x+10,y+97,14,h.SOFT,span-20,true)
	if pages>1:
		h.btn("prev",Rect2(list_x+14,foot-4,39,34),"",h.WHITE,h.INK,"left")
		h.btn("next",Rect2(area.end.x-53,foot-4,39,34),"",h.WHITE,h.INK,"right")
	if n:h.label(h.tx("%d / %d 页","%d / %d")%[floori(float(first)/rows)+1,pages],list_x+54,foot+13,15,h.INK,span-108,true,true)
