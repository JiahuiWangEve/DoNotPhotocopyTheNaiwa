extends RefCounted
## Draw scene cards using the panel theme. Actions are handled by the owner.
static func _scene_preview(h,x:int,y:int,kind:int):
	# Use panel-local coordinates so the thumbnails scale with the shop.
	h.well(Rect2(x,y,122,105),h.MINT if kind!=3 else h.WHITE,14)
	if kind!=3:
		h.box(Rect2(x+9,y+11,104,76),Color("eef0db"),6)
		h.box(Rect2(x+9,y+11,104,12),Color("b7bf9a"),5)
		for i in 3:h.draw_circle(Vector2(x+16+i*6,y+17),1.6,h.WHITE)
		h.box(Rect2(x+17,y+29,57,4),Color("cfd4b6"),2)
		h.box(Rect2(x+17,y+37,36,3),Color("dbe1c9"),2)
	else:
		h.art(h.atlas.props[1],Rect2(x+57,y+53,61,49))
		h.art(h.atlas.props[8],Rect2(x+4,y+5,34,39))
	var spots:Array=[
		[[0,76,92,39],[9,98,92,29]],
		[[0,21,92,38],[1,47,92,25],[9,74,92,33],[6,101,92,19]],
		[[0,27,90,41],[6,89,47,21],[9,78,92,33],[1,53,53,23]],
		[[0,30,92,47],[9,84,49,33]]
	][kind]
	for p in spots:
		var pet:int=p[0] if h.d.counts[p[0]]>0 else (9 if p[0]==1 else 0)
		h.shadow(x+p[1],y+p[2],p[3]*.37,2.)
		h.art(h.atlas.pets[pet],Rect2(x+p[1]-p[3]*.5,y+p[2]-p[3],p[3],p[3]))

static func draw(h):
	var cards:=[
		[1,h.tx("桌角模式","Corner"),h.tx("只占桌面一角","In one corner")],
		[0,h.tx("横向散步","Horizontal walk"),h.tx("沿屏幕横向走动","Walk across a row")],
		[3,h.tx("全桌面放养","Full desktop roam"),h.tx("在整个桌面自由跑","Roam the desktop")],
		[-1,h.tx("游乐场","Playground"),h.tx("全屏玩，防误点","Full screen, safe clicks")]
	]
	for i in cards.size():
		var x:=205+(i%2)*318
		var y:=134+floori(i/2.)*158
		h.well(Rect2(x,y,307,146),Color("e8dbbf"),16)
		_scene_preview(h,x+13,y+20,i)
		var space:int=cards[i][0]
		var play:=space==-1
		var owned:bool=h.d.playground_owned if play else h.model.has_space(space)
		var id:="tool_playground" if play else "space%d"%space
		var cost:int=h.model.PLAYGROUND_COST if play else h.model.space_price(space)
		var bx:=x+147
		h.label(cards[i][1],bx,y+(21 if owned else 35),17,h.INK,152,false,true)
		h.label(cards[i][2],bx,y+(43 if owned else 65),13,h.SOFT,153)
		if owned:
			var limit:int=h.scene_limit(space)
			var maximum:int=h.model.cast_limit_for(space)
			var key:="cap_play" if play else "cap%d"%space
			h.label(h.tx("人数上限","Pet limit"),bx,y+74,13,h.SOFT,55)
			h.btn(key+"-",Rect2(bx+56,y+60,28,26),"",h.WHITE,h.SOFT if limit<=1 else h.INK,"minus")
			h.label(str(limit),bx+85,y+73,16,h.INK,33,true,true)
			h.btn(key+"+",Rect2(bx+119,y+60,28,26),"",h.WHITE,h.SOFT if limit>=maximum else h.INK,"plus")
		if space==h.cfg.space:
			h.ico("check",bx+21,y+116,17,h.GREEN)
			h.label(h.tx("正在使用","In use"),bx+40,y+116,14,h.GREEN,104,false,true)
		elif owned:
			h.btn(id,Rect2(bx,y+99,147,32),h.tx("进入","Play") if play else h.tx("切换","Switch"),h.MINT)
		else:
			h.btn(id,Rect2(bx,y+89,147,37),h.tx("解锁   %d","Unlock   %d")%cost,h.SUN,h.INK,"coin")
	h.label(h.tx("各场景共用已购家具，摆放位置单独保存。","All scenes share your furniture. Each saves its own layout."),206,462,14,h.SOFT,620)
