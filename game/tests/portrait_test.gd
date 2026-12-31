extends "res://tests/menu_test.gd"

func _run():
	root.always_on_top=false
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.set_process(false)
	game.stage.hide()
	game.cfg.mute=true
	game.note_time=0.
	game.cfg.windows={"size":[1210,709],"panel":[.5,.5],"1":{"zoom":4.}}
	game.cfg.space=1
	for id in game.model.ACTIVE:game.d.counts[id]=1
	game.model.set_job(2,9,0)
	game.d.auto_print=true
	game._goto(0)
	await _settle()
	var folder:=OS.get_environment("MILKYFROG_VERIFY")
	var panel:Rect2=game.windows.panel
	for id in game.model.ACTIVE:
		game.model.set_job(id,9,0)
		var size:Vector2=game._preview_size(id)
		_check(size.is_equal_approx(game._preview_size(game.model.preview())) and size.x<112.01 and size.y<120.01,"clone bounds "+str(id))
		_check(size.x*game.panel_zoom*.5+game.hits.parent0.get_center().x<game.hits.turn01.position.x,"right arrow clearance "+str(id))
	game.model.set_job(2,9,0)
	game.queue_redraw()
	await _settle()
	var im:=root.get_texture().get_image()
	var z:float=game.panel_zoom
	var samples:=[]
	for x in [309,720]:
		var rect:=Rect2(panel.position+Vector2(x-58,92)*z,Vector2(116,124)*z)
		var bottom:=-1
		var top:=10000
		for y in range(ceili(rect.position.y),floori(rect.end.y)):
			var col:=im.get_pixel(roundi(rect.get_center().x),y)
			if col.r-col.b>.25:
				bottom=y
				top=mini(top,y)
		samples.append(Vector2(top,bottom))
	_check(samples[0].distance_to(samples[1])<=1.5 and samples[0].y-samples[0].x>100*z,"matching rendered egg heights and baselines")
	if not folder.is_empty():
		im.get_region(Rect2i(panel.position+Vector2(196,70)*z,Vector2(644,192)*z)).save_png(folder.path_join("Milkyfrog-Copy.png"))
	game._fold()
	game.hover=""
	for zoom in [2.25,4.]:
		game.cfg.windows["1"].zoom=zoom
		game._layout()
		var widget:Rect2=game.dock_rect()
		var r:Rect2=game.avatar_rect()
		var center:=r.get_center()
		for progress in [0.,.001,.87,1.]:
			game.d.progress=progress*game.model.duration()
			game.queue_redraw()
			await _settle()
			im=root.get_texture().get_image()
			var bad:=0
			var largest:=0
			var smallest:=999
			for i in 72:
				var dir:=Vector2.from_angle(TAU*i/72.)
				var width:=0
				for j in range(roundi(22.*zoom),roundi(32.*zoom)):
					var pt:=Vector2i(center+dir*j)
					var color:=im.get_pixelv(pt)
					if progress==1. and color.r<.56:width+=1
					if j==roundi(27.*zoom):
						var expected:Color=game.GREEN if progress==1. else Color("d0c4a3")
						if progress in [0.,1.] and absf(color.r-expected.r)>.06:bad+=1
				largest=maxi(width,largest)
				smallest=mini(width,smallest)
			_check(bad==0,"continuous track or fill at "+str([progress,zoom,bad]))
			if progress==1.:
				_check(absf(largest-zoom*4.5)<=1.5 and largest-smallest<=2,"uniform thickness "+str([smallest,largest,zoom]))
			if not folder.is_empty() and zoom==4. and progress in [.001,.87]:
				var title:="Start" if progress<.5 else "Progress"
				im.get_region(Rect2i(widget)).save_png(folder.path_join("Milkyfrog-"+title+".png"))
	print("Portrait checks ",checks," failures ",errors)
	quit(errors)
