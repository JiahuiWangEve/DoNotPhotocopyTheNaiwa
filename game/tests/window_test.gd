extends "res://tests/menu_test.gd"

func _capture(title:String,r:Rect2):
	var path:=OS.get_environment("MILKYFROG_VERIFY")
	if path.is_empty():return
	game.note_time=0.
	game.hover=""
	game.queue_redraw()
	await _settle()
	var image:=root.get_texture().get_image().get_region(Rect2i(r))
	if image.get_width()>1360:image.resize(1360,roundi(1360.*image.get_height()/image.get_width()),Image.INTERPOLATE_LANCZOS)
	_check(image.save_png(path.path_join("Milkyfrog-"+title+".png"))==OK,"capture "+title)

func _snap(title:String):
	await _capture(title,game.windows.panel)

func _check_grips():
	# Compare the pixels before and after hover. An ornament floating in
	# the transparent margin must fail even if its click area is correct.
	game.set_process(false)
	game.stage.hide()
	game.hover=""
	game.queue_redraw()
	await _settle()
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	var base:=root.get_texture().get_image()
	for large in [true,false]:
		var r:Rect2=game.windows.panel if large else game.dock_rect()
		var z:float=game.panel_zoom if large else game.windows.dock_zoom
		for i in 4:
			var corner:Vector2=game.windows.CORNERS[i]
			var p:=r.position+corner*r.size
			var dir:=Vector2.ONE-2.*corner
			var at:=p+dir*(Vector2(28,24) if large else Vector2(8,18))*z
			game.hover=game._hit(at)
			_check(game.hover==("gripp" if large else "gripd")+str(i),"visible grip "+str(i))
			game.queue_redraw()
			await _settle()
			var frame:=root.get_texture().get_image()
			var rect:=Rect2i(p,dir*(40. if large else 26.)*z).abs()
			var ink:=0
			var gaps:=0
			for x in range(rect.position.x,rect.end.x):
				for y in range(rect.position.y,rect.end.y):
					var before:=base.get_pixel(x,y)
					if absf(before.r-frame.get_pixel(x,y).r)>.12:
						ink+=1
						if before.a<.85:gaps+=1
			_check(ink>4 and gaps==0,"resize marks stay on painted corners "+game.hover)
			if not folder.is_empty() and i==(0 if large else 2):
				var name:="Panel" if large else "Widget"
				var crop:=Rect2i(r).grow(5).intersection(Rect2i(Vector2i.ZERO,frame.get_size()))
				frame.get_region(crop).save_png(folder.path_join("Milkyfrog-Grip-"+name+".png"))
	game.hover=""
	game.stage.show()
	game.set_process(true)
	game.queue_redraw()
	await _settle()

func _drag(a:Vector2,b:Vector2):
	_press(a,true)
	_check(game.drag_window,"began drag at "+str(a))
	var e:=InputEventMouseMotion.new()
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.position=b
	root.push_input(e,true)
	_press(b,false)
	await _settle()
	_check(not game.drag_window,"drag ended")

func _esc():
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=KEY_ESCAPE
	root.push_input(e,true)
	await _settle()

func _run():
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.cfg.mute=true
	game.note_time=0.
	game.cfg.windows={"size":[864,506],"panel":[.5,.5],"dock":[.99,.97],"zoom":1.3}
	game._layout()
	await _settle()
	_check(game.hits.has_all(["help","guide_index","mail_open","scenes","maximize","money"]),"new controls")
	var strip:Vector2=game.stage.position
	var original:Rect2=game.windows.panel
	var dock:Rect2=game.dock_rect()
	# Synthetic absolute pointer events use the same hit path as Windows input.
	for i in 4:
		var c:Vector2=game.windows.CORNERS[i]
		var a:Vector2=game.windows.panel.position+game.windows.panel.size*c+(Vector2.ONE-2.*c)*Vector2(30,24)*game.panel_zoom
		var opposite:Vector2=game.windows.panel.end-game.windows.panel.size*c
		var delta:Vector2=(2.*c-Vector2.ONE)*Vector2(15,8)
		await _drag(a,a+delta)
		_check(is_equal_approx(game.windows.panel.size.aspect(),original.size.aspect()),"corner keeps panel aspect")
		_check((game.windows.panel.end-game.windows.panel.size*c).distance_to(opposite)<1.1,"panel fixed corner")
		_check(game.dock_rect()==dock and game.stage.position==strip,"independent window")
		var at:Vector2=game.dock_rect().position+game.dock_rect().size*c+(Vector2.ONE-2.*c)*Vector2(9,18)*game.windows.dock_zoom
		var panel:Rect2=game.windows.panel
		await _drag(at,at+(2.*c-Vector2.ONE)*5.)
		_check(game.windows.panel==panel and game.stage.position==strip,"independent widget")
		_check(is_equal_approx(game.dock_rect().size.aspect(),92./104.),"proportional widget")
		dock=game.dock_rect()
	var previous:Rect2=game.windows.panel
	await _drag(previous.position+Vector2(60,36),previous.position+Vector2(30,20))
	_check(game.windows.panel.position!=previous.position,"title move")
	var moved:Rect2=game.windows.panel
	await _click("maximize")
	_check(game.windows.maximized and game.windows.panel.get_center().is_equal_approx(game.windows.area*.5) and is_equal_approx(game.windows.panel.size.aspect(),original.size.aspect()),"maximized without stretching")
	await _esc()
	_check(game.windows.panel==moved and game.show_panel,"restore on Escape")
	var dbl:=InputEventMouseButton.new()
	dbl.position=moved.position+Vector2(52,35)
	dbl.button_index=MOUSE_BUTTON_LEFT
	dbl.double_click=true
	dbl.pressed=true
	root.push_input(dbl,true)
	await _settle()
	_check(game.windows.maximized,"title double click")
	await _click("maximize")
	game.cfg.windows={"size":[864,506],"panel":[.5,.5],"dock":[.995,.97],"zoom":1.25}
	game._layout()
	await _settle()
	await _snap("Nursery-110")
	await _click("scenes")
	_check(game.hits.has("tool_playground"),"playground in Scenes")
	await _snap("Scenes-110")
	await _click("shop_tools")
	_check(not game.hits.has("tool_playground") and game.hits.has_all(["tool_focus","tool_album"]),"just two tools")
	await _snap("Tools-110")
	await _check_grips()
	game.d.coins=200
	await _click("shop_scenes")
	await _click("space3")
	game.model.unlock_space(0)
	game.model.unlock("playground")
	game.cfg.play_limit=10
	game.queue_redraw()
	await _settle()
	await _click("cap_play+")
	_check(game.cfg.play_limit==11 and game.cfg.limit==10 and not game.playground,"playground capacity independent")
	await _snap("Limits-110")
	await _click("pg6")
	await _snap("Settings-110")
	await _click("settings_more")
	await _snap("Advanced-110")
	await _click("pg3")
	await _click("shop_props")
	await _snap("Furniture-110")
	await _click("help")
	_check(game.handbook.topic=="furn" and game.hits.has("guide_index") and not game.hits.has("pg0"),"modal context help")
	await _snap("Help-110")
	await _click("guide_index")
	await _snap("Handbook-110")
	await _click("guide_play")
	_check(game.handbook.topic=="play","playground tutorial")
	await _esc()
	await _click("money")
	_check(game.handbook.topic=="money","balance opens guide")
	await _click("guide_close")
	await _click("shop_traits")
	await _snap("Traits-110")
	await _click("shop_tools")
	await _click("tool_album")
	await _click("pg3")
	await _click("shop_tools")
	await _click("tool_focus")
	game.model.set_pair(9,9)
	game.model._copy(false,Time.get_unix_time_from_system())
	await _settle()
	var pending:int=game.inbox.pending()
	_check(pending==1,"first arrival pinned")
	await _check_grips()
	await _click("collapse")
	_check(game.hits.has("mail_card") and game._wants_pointer(game._card_rect().get_center()),"pinned while folded")
	await _capture("Arrival-110",game._card_rect().merge(game.dock_rect()).grow(6))
	await _click("dock_mail")
	_check(game.mail_open and game.hits.has("mail_close"),"widget opens inbox")
	await _snap("Inbox-110")
	var suffix:=str(game.inbox._current().uid)
	await _click("mail_visit_"+suffix)
	_check(not game.mail_open and game.page==2 and game.selected==2 and game.inbox.pending()==pending,"jump to new species without dismissing")
	await _click("mail_open")
	await _click("mail_dismiss_"+suffix)
	_check(game.inbox.pending()==0,"manual dismissal")
	await _click("mail_close")
	_check(game.stage.is_processing_input(),"reader releases input")
	for id in [0,1,2,3,6,7,9,11,16]:
		game.d.counts[id]=3
		game.d.seen[id]=Time.get_date_string_from_system()
	game.cfg.windows={"size":[1170,666],"panel":[.5,.5],"dock":[.995,.97],"zoom":1.25}
	game._layout()
	await _settle()
	await _click("pet11")
	var nav:Rect2=game.hits.pg3
	await _snap("Gallery-110")
	_check(game.wide_page and game.hits.has_all(["use","use_b","cast_add","family_traits"]),"wide gallery controls")
	await _click("family_traits")
	_check(game.hits.pg3==nav,"navigation stays anchored while switching pages")
	_check(game.shop_tab==game.Shop.TRAITS and game.selected==11,"preserve selection")
	game.cfg.album=[{"title":"集体起跳","story":0,"actors":[0,9],"file":"1.png","date":"2026-12-30 15:26:00"},{"title":"桌角快照","file":"2.png","date":"2026-12-30 15:22:00"}]
	await _click("pg4")
	_check(game.wide_page and game.hits.has_all(["photo_1","replay"]),"wide photo list")
	await _click("replay")
	await create_timer(.6).timeout
	_check(game.album_replay!=null,"wide replay")
	await _snap("Album-110")
	await _click("photo_1")
	_check(game.album_index==1 and game.album_replay==null,"select another photo")
	await _click("pg6")
	await _click("maximize")
	await _snap("Maximized-110")
	await _click("help")
	await _snap("MaxHelp-110")
	await _esc()
	await _esc()
	_check(game.cfg.scale==100 and is_equal_approx(game.windows.panel.size.aspect(),original.size.aspect()) and is_equal_approx(game.windows.panel.size.y,666.),"old dimensions constrained after help and restore")
	print("Window checks ",checks," failures ",errors)
	quit(errors)
