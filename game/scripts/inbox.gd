extends RefCounted
## Saved events contain facts, not translated strings or callbacks. The simulation
## can record events before the canvas is ready (including on an offline return).
const PINNED := ["fresh", "gift", "away", "focus", "break"]
const HISTORY := 60
const ROWS := 5
const MERGE_SECONDS := 5.
const TOOLS := ["focus", "album", "playground"]
var page := 0
var _model

func bind(model) -> void:
	_model=model
	page=0

static func post(d:Dictionary, kind:String, id:=-1, key:="", amount:=0, when:=0., count:=1) -> void:
	if when<=0.:when=Time.get_unix_time_from_system()
	var rows:Array=d.inbox
	var uid:=1
	var old:Dictionary={}
	for item in rows:
		uid=maxi(uid,item.uid+1)
		if item.kind!=kind or not old.is_empty():continue
		# A burst of prints becomes one receipt. Two unrelated species never
		# share a name or an award. Timers and absences coalesce until dismissed.
		if kind=="repeat" and item.id==id and absf(when-item.stamp)<=MERGE_SECONDS:
			old=item
		elif kind in ["away","focus","break"] and item.pin:
			old=item
	if not old.is_empty():
		count+=old.count
		amount+=old.amount
		rows.erase(old)
	rows.push_front({"uid":uid,"kind":kind,"id":id,"key":key,"count":count,
		"stamp":when,"amount":amount,"pin":kind in PINNED})
	_trim(rows)

static func _trim(rows:Array) -> void:
	# Never evict a first meeting to make room for brief receipts.
	if rows.size()<=HISTORY:return
	for i in range(rows.size()-1,-1,-1):
		if not rows[i].pin:
			rows.remove_at(i)
			if rows.size()<=HISTORY:return

static func restore(d:Dictionary, species:Array, spaces:Array) -> void:
	var clean:=[]
	var seen:={}
	for raw in d.inbox:
		if not raw is Dictionary:continue
		var kind:Variant=raw.get("kind")
		if kind not in PINNED and kind not in ["encounter","repeat","space","tool"]:continue
		if not raw.get("key") is String or raw.key.length()>48:continue
		if kind=="tool" and raw.key not in TOOLS:continue
		var valid:=true
		for field in ["uid","id","count","amount","stamp"]:
			if typeof(raw.get(field)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(raw[field]):
				valid=false
				break
		if not valid or raw.stamp<0. or raw.stamp>253402214399.:continue
		var uid:=int(raw.uid)
		if uid<1 or uid>9007199254740991 or seen.has(uid):continue
		var id:=int(raw.id)
		if kind in ["fresh","gift","repeat","away"]:
			if id not in species or d.counts[id]<=0:continue
		elif kind=="space":
			if id not in spaces:continue
		else:id=-1
		seen[uid]=true
		clean.append({"uid":uid,"kind":kind,"id":id,"key":raw.key,
			"count":maxi(1,int(raw.count)),"amount":maxi(0,int(raw.amount)),
			"stamp":float(raw.stamp),"pin":kind in PINNED and raw.get("pin")==true})
		if clean.size()>=HISTORY:break
	d.inbox=clean

func pending() -> int:
	if _model==null:return 0
	var total:=0
	for item in _model.data.inbox:
		if item.pin:total+=1
	return total

func repeat_count(id:int) -> int:
	for item in _model.data.inbox:
		if item.kind=="repeat" and item.id==id:return item.count
	return 0

func _current() -> Dictionary:
	if _model==null:return {}
	var d:Dictionary=_model.data
	var quiet:bool=d.phase in ["focus","extra"]
	var first:Dictionary={}
	for item in d.inbox:
		if not item.pin:continue
		if item.kind in ["focus","break"]:return item
		if not quiet and (first.is_empty() or item.kind=="gift"):first=item
	return first

func visible() -> bool:
	return not _current().is_empty()

func _pages() -> int:
	return maxi(1,ceili(float(_model.data.inbox.size())/ROWS))

func _target(item:Dictionary) -> Dictionary:
	match item.kind:
		"focus","break":return {"page":1,"id":-1}
		"fresh","repeat","gift","away":return {"page":2,"id":item.id}
		"encounter":return {"page":4 if _model.data.album_owned else 3,"id":-1}
		"tool":
			if item.key=="focus":return {"page":1,"id":-1}
			if item.key=="album":return {"page":4,"id":-1}
	return {}

func activate(id:String) -> Dictionary:
	var rows:Array=_model.data.inbox
	match id:
		"mail_close":return {"close":true}
		"mail_prev":page=maxi(0,page-1)
		"mail_next":page=mini(_pages()-1,page+1)
		"mail_all":
			for item in rows:item.pin=false
		_:
			for item in rows:
				if id=="mail_dismiss_"+str(item.uid):
					item.pin=false
					break
				if id=="mail_visit_"+str(item.uid):return _target(item)
	return {}

func _text(h, item:Dictionary) -> Array:
	var coins:String=h.tx("+%d 奶币","+%d coins")%item.amount
	var copies:="" if item.count==1 else "  ×%d"%item.count
	match item.kind:
		"fresh":
			return [h.tx("新成员 · ","Welcome, ")+_model.name_of(item.id),
				h.tx("已加入图鉴","Added to Family")+"   "+coins,h.tx("看图鉴","Family")]
		"gift":
			if item.id==_model.SNAIL:return [h.tx("时间奖励","Time reward"),h.tx("奶蜗终于爬到了！","Milky Snail finally arrived!"),h.tx("看图鉴","Family")]
			return [h.tx("全收集奖励","Family complete"),h.tx("deepmilk 加入了奶家！","deepmilk joined the family!"),h.tx("看图鉴","Family")]
		"repeat":
			return [h.tx("复印完成 · ","Copied · ")+_model.name_of(item.id)+copies,coins,h.tx("看图鉴","Family")]
		"away":
			return [h.tx("离线收获","While away"),h.tx("复印 %d 份","Copies ×%d")%item.count+"   ·   "+coins,h.tx("看图鉴","Family")]
		"focus":
			return [h.tx("专注完成","Focus complete")+copies,h.tx("辛苦了，放松一下吧。","Good work. Take a breather."),h.tx("番茄钟","Timer")]
		"break":
			return [h.tx("休息结束","Break over")+copies,h.tx("奶蛙已经回到工位。","Milkyfrog is back at work."),h.tx("番茄钟","Timer")]
		"encounter":
			var title:String=h.local(h.ENCOUNTER_TITLES.get(item.key,["特殊互动","Encounter"]))
			var action:String=h.tx("纪念册","Album") if _model.data.album_owned else h.tx("去商店","Shop")
			return [title,h.tx("首次互动","First encounter")+"   "+coins,action]
		"tool":
			if item.key=="focus":return [h.tx("解锁番茄钟","Timer unlocked"),h.tx("可以开始专注了","Ready to focus"),h.tx("番茄钟","Timer")]
			if item.key=="album":return [h.tx("解锁纪念册","Album unlocked"),h.tx("自动记录特殊互动","Auto-captures encounters"),h.tx("纪念册","Album")]
			return [h.tx("解锁游乐场","Playground unlocked"),h.tx("在场景中进入","Open from Scenes"),""]
	var name:String=h.tx("横向散步","Horizontal walk") if item.id==0 else h.tx("全桌面放养","Full desktop roam")
	return [name,h.tx("场景已解锁","Scene unlocked"),""]

func _art(h, item:Dictionary, r:Rect2) -> void:
	match item.kind:
		"fresh","gift","repeat":h.art(h.atlas.pets[item.id],r)
		"focus","break":h.art(h.atlas.tomato,r)
		"away":h.art(h.atlas.printer,r)
		_:
			var icon:="camera" if item.kind=="encounter" else "check"
			h.ico(icon,r.get_center().x,r.get_center().y,26,h.GREEN)

func draw_card(h, rect:Rect2) -> void:
	var item:=_current()
	if item.is_empty():return
	var words:=_text(h,item)
	var suffix:=str(item.uid)
	var x:=rect.position.x
	var y:=rect.position.y
	h.surface(rect.grow_individual(-3,-2,-3,-7),h.PAPER,h.Finish.SHELL,18)
	_art(h,item,Rect2(x+16,y+17,51,61))
	h.label(words[0],x+79,y+23,17,h.INK,185,false,true)
	h.label(words[1],x+79,y+46,14,h.SOFT,224)
	h.btn("mail_dismiss_"+suffix,Rect2(x+275,y+12,29,26),"",h.WHITE,h.INK,"close")
	h.btn("mail_visit_"+suffix,Rect2(x+214,y+60,87,25),words[2],h.MINT,h.INK,"",13)
	h.label(h.tx("消息  %d","Inbox  %d")%pending(),x+79,y+73,13,h.GREEN,118,false,true)
	h.action("mail_card",Rect2(x+74,y+58,123,29))

func draw_mail(h) -> void:
	h.surface(Rect2(97,29,670,445),h.PAPER,h.Finish.SHELL,26)
	h.label(h.tx("消息","Inbox"),132,68,23,h.INK,128,false,true)
	var n:=pending()
	if n>0:
		h.label(h.tx("%d 条待确认","%d pinned")%n,275,69,14,h.GREEN,410,false,true)
		h.btn("mail_all",Rect2(129,412,135,34),h.tx("全部收起","Dismiss all"),h.MINT)
	h.btn("mail_close",Rect2(697,51,37,32),"",h.WHITE,h.INK,"close")
	h.well(Rect2(126,99,612,301),h.WHITE,15)
	var rows:Array=_model.data.inbox
	if rows.is_empty():
		h.art(h.atlas.printer,Rect2(390,159,84,81))
		h.label(h.tx("还没有消息","No messages yet"),151,276,18,h.INK,562,true,true)
		h.label(h.tx("复印完成和新发现会记在这里。","Copies and discoveries will appear here."),151,305,14,h.SOFT,562,true)
		return
	var pages:=_pages()
	page=clampi(page,0,pages-1)
	var bias:int=Time.get_time_zone_from_system().bias*60
	for i in mini(ROWS,rows.size()-page*ROWS):
		var item:Dictionary=rows[page*ROWS+i]
		var y:=134+i*58
		if i>0:h.rule(147,y-29,568)
		if item.pin:h.lamp(146,y,true,5.)
		_art(h,item,Rect2(158,y-21,42,42))
		var words:=_text(h,item)
		h.label(words[0],218,y-10,16,h.INK,266,false,true)
		h.label(words[1],218,y+11,13,h.SOFT,266)
		var stamp:=Time.get_datetime_string_from_unix_time(int(item.stamp)+bias,true)
		h.label(stamp.substr(5,11),488,y,13,h.SOFT,89,true)
		var suffix:=str(item.uid)
		if not words[2].is_empty():
			h.btn("mail_visit_"+suffix,Rect2(592,y-15,81,29),words[2],h.WHITE,h.INK,"",14)
		if item.pin:h.btn("mail_dismiss_"+suffix,Rect2(685,y-15,31,29),"",h.WHITE,h.INK,"close")
	if pages>1:
		if page>0:h.btn("mail_prev",Rect2(571,413,39,32),"",h.WHITE,h.INK,"left")
		h.label("%d / %d"%[page+1,pages],612,429,14,h.SOFT,78,true,true)
		if page+1<pages:h.btn("mail_next",Rect2(692,413,39,32),"",h.WHITE,h.INK,"right")
