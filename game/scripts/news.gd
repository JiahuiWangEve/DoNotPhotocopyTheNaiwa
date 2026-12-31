extends RefCounted

const ITEMS=preload("res://scripts/news_data.gd").ITEMS
const ROWS:=7
const LINES:=11
var opened:=false
var index:=0
var page:=0
var sheets:Array[PackedStringArray]=[]

func pages()->int:
	return sheets.size()

func select_version(h,i:int):
	index=clampi(i,0,ITEMS.size()-1)
	page=0
	sheets.clear()
	var lines:=PackedStringArray()
	for block in ITEMS[index].body.split("\n",false):
		var wrapped:PackedStringArray=h.handbook._wrap(block,h.ui_font,486)
		if not lines.is_empty() and lines.size()+wrapped.size()>LINES:
			sheets.append(lines)
			lines=PackedStringArray()
		for row in wrapped:
			if lines.size()==LINES:
				sheets.append(lines)
				lines=PackedStringArray()
			lines.append(row)
	sheets.append(lines)

func handle(h,id:String):
	match id:
		"news_open":
			opened=true
			select_version(h,0)
		"news_close":opened=false
		"news_older":select_version(h,(floori(float(index)/ROWS)+1)*ROWS)
		"news_newer":select_version(h,(floori(float(index)/ROWS)-1)*ROWS)
		"news_prev":
			if page>0:page-=1
			elif index>0:
				select_version(h,index-1)
				page=pages()-1
		"news_next":
			if page+1<pages():page+=1
			elif index+1<ITEMS.size():select_version(h,index+1)
		_:
			if id.begins_with("news_item"):select_version(h,id.trim_prefix("news_item").to_int())

func draw(h):
	var item:Dictionary=ITEMS[index]
	var first:=floori(float(index)/ROWS)*ROWS
	h.surface(Rect2(59,26,746,454),h.PAPER,h.Finish.SHELL,23)
	h.label(h.tx("历史公告","What's new"),89,66,21,h.INK,160,false,true)
	h.btn("news_close",Rect2(746,47,33,32),"×",h.WHITE,h.SOFT,"",21)
	h.well(Rect2(84,93,142,302),h.MILK,14)
	for i in range(first,mini(first+ROWS,ITEMS.size())):
		var r:=Rect2(92,101+(i-first)*41,126,36)
		var key:="news_item"+str(i)
		if index==i or h.hover==key:
			h.btn(key,r,"v"+ITEMS[i].version,h.SUN if index==i else h.WHITE)
		else:
			h.action(key,r)
			h.label("v"+ITEMS[i].version,r.position.x,r.get_center().y,15,h.SOFT,r.size.x,true,true)
	if first>0:h.btn("news_newer",Rect2(86,413,35,34),"‹",h.WHITE,h.INK,"",22)
	if first+ROWS<ITEMS.size():h.btn("news_older",Rect2(189,413,35,34),"›",h.WHITE,h.INK,"",22)
	h.label("%d / %d"%[1+floori(float(index)/ROWS),ceili(float(ITEMS.size())/ROWS)],122,430,14,h.SOFT,66,true)
	h.label("v"+item.version+"    "+item.title,252,67,19,h.GREEN,475,false,true)
	h.well(Rect2(248,93,532,302),h.MILK,14)
	for i in sheets[page].size():
		h.label(sheets[page][i],269,119+i*25,16,h.INK,490)
	if item.summary:h.label(h.tx("版本摘要","Summary"),254,430,14,h.SOFT,120)
	if pages()>1:h.label("%d / %d"%[page+1,pages()],478,430,14,h.SOFT,80,true)
	if index>0 or page>0:h.btn("news_prev",Rect2(568,412,96,35),h.tx("上一页","Previous"))
	if index+1<ITEMS.size() or page+1<pages():h.btn("news_next",Rect2(678,412,96,35),h.tx("下一页","Next"),h.MINT)
