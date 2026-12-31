extends SceneTree

# Test the same geometry used by _layout without spawning any game or tray window.
const Game = preload("res://scripts/main.gd")
const Windows = preload("res://scripts/windows.gd")
var checks := 0
var failures := 0

func check(ok:bool, message:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("Zoom failed: ",message)

func _init() -> void:
	for area in [
		Rect2i(0,0,1366,728),        # laptop, bottom taskbar
		Rect2i(0,40,1920,1040),      # top taskbar
		Rect2i(-2560,-128,2560,1392),# 2K monitor left of primary
		Rect2i(1920,0,3840,2080),    # 4K monitor right of primary
		Rect2i(-1400,0,1400,2500),   # portrait
	]:
		_window_controls(area)
		for mode in [0,1,Game.ROAM]:
			for zoom in [70,100,150,160,175,200,250,300,350,400]:
				_case(area,mode,zoom)
	_monitor_change()
	var full := Game._layout_metrics(Vector2i(3840,2080),400,1,false)
	check(full.pixels==Vector2i(3456,800) and full.factor==4.0,"4K full-size folded corner")
	var wide := Game._layout_metrics(Vector2i(3840,2080),400,0,false)
	check(wide.pixels==Vector2i(3840,800) and wide.desk==960,"4K horizontal strip")
	var desktop := Game._layout_metrics(Vector2i(2560,1392),400,Game.ROAM,false)
	check(desktop.pixels==Vector2i(2560,1392) and desktop.logical.y==710,"2K desktop uses available height")
	var laptop := Game._layout_metrics(Vector2i(1366,728),400,Game.ROAM,false)
	check(laptop.pixels==Vector2i(1366,728) and is_equal_approx(laptop.factor,728./710.),"laptop desktop keeps vertical roaming room")
	for i in Game.ZOOM_STEPS.size():
		var current:int=Game.ZOOM_STEPS[i]
		check(Game._zoom_step(current,-1)==Game.ZOOM_STEPS[maxi(0,i-1)],"step down %s"%current)
		check(Game._zoom_step(current,1)==Game.ZOOM_STEPS[mini(i+1,Game.ZOOM_STEPS.size()-1)],"step up %s"%current)
	check(Game._zoom_step(173,-1)==160 and Game._zoom_step(173,1)==175,"legacy saved custom zoom")
	print("Milkyfrog zoom checks: %d, failures: %d"%[checks,failures])
	quit(1 if failures else 0)

func _case(area:Rect2i, mode:int, zoom:int) -> void:
	var tag:="%s mode %d zoom %d"%[area,mode,zoom]
	var fit:=Game._layout_metrics(area.size,zoom,mode,false)
	check(fit==Game._layout_metrics(area.size,zoom,mode,true),tag+" opening a panel never changes the stage")
	var logical:Vector2i=fit.logical
	var pixels:Vector2i=fit.pixels
	check(fit.desk==logical.x and fit.desk>=864,tag+" usable stage")
	check(fit.factor<=zoom*.01 and fit.factor>=.7-.00001,tag+" zoom bounds")
	if mode==Game.ROAM:
		check(pixels==area.size,tag+" full usable desktop")
		check(logical==Vector2i((Vector2(area.size)/fit.factor).round()),tag+" desktop canvas follows zoom")
		check(logical.y>=710,tag+" vertical roaming room")
	else:
		check(logical.y==200 and pixels.y==roundi(200.*fit.factor),tag+" independent pet strip")
		check(is_equal_approx(fit.factor,minf(zoom*.01,minf(area.size.x/864.,area.size.y/200.))),tag+" strip fits")
		if mode==0:check(pixels.x==area.size.x,tag+" full horizontal width")
		else:check(logical.x==864 and pixels.x==roundi(864.*fit.factor),tag+" corner width")
	for anchor in [Vector2.ZERO,Vector2(.08,.14),Vector2(.48,.49),Vector2(.51,.5),Vector2(.65,.81),Vector2.ONE,Vector2(-1,2)]:
		var pos:=Game._anchored_position(area,pixels,anchor)
		check(area.encloses(Rect2i(pos,pixels)),tag+" visible on monitor")
		if anchor==Vector2.ONE:check(pos+pixels==area.end,tag+" flush with taskbar")
		if anchor==Vector2.ZERO:check(pos==area.position,tag+" upper left")
		var band:=Rect2(Vector2(pos-area.position),Vector2(pixels))
		var cfg:={"space":mode,"scale":zoom,"x":anchor.x,"y":anchor.y}
		var w:=Windows.new()
		w.arrange(cfg,Vector2(area.size),band,false)
		var screen:=Rect2(Vector2.ZERO,w.area)
		check(screen.grow(.01).encloses(w.panel) and screen.grow(.51).encloses(w.dock),tag+" controls stay on this monitor")
		check(is_equal_approx(w.panel.size.aspect(),Windows.PANEL.aspect()),tag+" proportional on creation")
		if mode!=Game.ROAM and band.end.y+w.panel.size.y<=w.area.y and band.get_center().y<w.area.y*.5:
			check(w.panel.position.y>=band.end.y-.5,tag+" default panel opens below high pets")
		if mode!=Game.ROAM and band.position.y>=w.panel.size.y and band.get_center().y>=w.area.y*.5:
			check(w.panel.end.y<=band.position.y+.5,tag+" default panel opens above low pets")
		var original:=w.panel
		var idle:=w.dock
		w.maximize()
		check(w.panel.get_center().is_equal_approx(screen.get_center()) and screen.grow(.01).encloses(w.panel) and w.corner(w.panel.position,true)==-1,tag+" maximized and centered")
		check(is_equal_approx(w.panel.size.aspect(),Windows.PANEL.aspect()) and (is_equal_approx(w.panel.size.x,w.area.x) or is_equal_approx(w.panel.size.y,w.area.y)),tag+" maximize fills one axis")
		w.set_timer(true)
		check(w.dock.size.is_equal_approx(Vector2(92,136)*w.dock_zoom) and screen.grow(.51).encloses(w.dock),tag+" timer fits")
		w.set_timer(false)
		w.maximize()
		check(w.panel==original and w.dock==idle,tag+" restore panel and widget")
		check(w.strip==band and cfg.scale==zoom,tag+" widget and panel leave pets unchanged")
		var point:=Vector2(logical)-Vector2(69,75)
		var scale:=Vector2(pixels)/Vector2(logical)
		var physical:=(point*scale).round()+Vector2(pos)
		check(((physical-Vector2(pos))/scale).distance_to(point)<1.02,tag+" pet hit test round trip")

func _window_controls(area:Rect2i):
	var size:=Vector2(area.size)
	var band:=Rect2(size-Vector2(864,200),Vector2(864,200))
	for large in [true,false]:
		for i in Windows.CORNERS.size():
			var tag:="%s %s corner %d"%[area,"panel" if large else "dock",i]
			var cfg:={"space":3,"scale":100,"windows":{"panel":[.5,.5],"size":[864,506],"dock":[.5,.5],"zoom":1.}}
			var w:=Windows.new()
			w.arrange(cfg,size,band,false)
			var before:=w.panel if large else w.dock
			var other:=w.dock if large else w.panel
			var c:Vector2=Windows.CORNERS[i]
			var at:=before.position+before.size*c
			var fixed:=before.end-before.size*c
			check(w.corner(at,large)==i,tag+" recognized")
			var dir:=Vector2.ONE-2.*c
			check(w.corner(at+dir*(Vector2(31,24) if large else Vector2(9,17)),large)==i,tag+" grip on visible surface")
			check(w.corner(at+dir*(Vector2(49,24) if large else Vector2(10,23)),large)==i,tag+" extended hit area")
			check(w.corner(at+dir*(Vector2(33,33) if large else Vector2(19,17)),large)==-1,tag+" nearby buttons available")
			w.begin(("panel" if large else "dock")+str(i),at)
			var delta:=Vector2(53,27) if large else Vector2(23,26)
			w.move(at+delta*(2.*c-Vector2.ONE))
			w.finish(cfg)
			var after:=w.panel if large else w.dock
			check((after.end-after.size*c).is_equal_approx(fixed),tag+" opposite corner fixed")
			check(after.size.x>before.size.x and after.size.y>before.size.y and is_equal_approx(after.size.aspect(),before.size.aspect()),tag+" proportional growth")
			check((w.dock if large else w.panel)==other and w.strip==band and cfg.scale==100,tag+" other objects unchanged")
			w.arrange(cfg,size,band,false)
			check((w.panel if large else w.dock).is_equal_approx(after),tag+" saved size and position")
			w.begin(("panel" if large else "dock")+str(i),after.position+after.size*c)
			for direction in [1.,-1.]:
				w.move(after.position+after.size*c+(2.*c-Vector2.ONE)*size*direction)
				var bounded:=w.panel if large else w.dock
				check((bounded.end-bounded.size*c).distance_to(fixed)<.01 and Rect2(Vector2.ZERO,size).grow(.01).encloses(bounded),tag+" bounds keep opposite point")
				check(is_equal_approx(bounded.size.aspect(),before.size.aspect()),tag+" ratio at both limits")
			w.finish(cfg)
	var cfg:={"space":1,"x":1.,"y":1.,"scale":100,"windows":{"dock":[.4,.4],"zoom":1.}}
	var w:=Windows.new()
	w.arrange(cfg,size,band,false)
	var dock:=w.dock
	var panel:=w.panel
	check(not w.dock_left and dock.end.x==band.end.x-7.,"old floating position ignored in strips")
	w.begin("dock",dock.get_center())
	w.move(dock.get_center()-Vector2(80,61))
	w.finish(cfg)
	check(w.panel==panel and w.strip.position==band.position-Vector2(80,61) and w.dock.position==dock.position-Vector2(80,61),"drag complete corner")
	dock=w.dock
	w.begin("panel",panel.position)
	w.move(panel.position-Vector2(60,0))
	w.finish(cfg)
	check(w.dock==dock and w.strip.position==band.position-Vector2(80,61) and w.panel.position.x==panel.position.x-60,"drag panel alone")
	panel=w.panel
	w.maximize()
	w.maximize()
	check(w.panel==panel and w.dock==dock,"restore a moved panel")
	w.begin("dock",dock.get_center())
	var edge:=dock.get_center()-Vector2(w.strip.position.x,50)
	w.move(edge)
	check(not w.dock_left and w.strip.position.x==0.,"touching boundary alone does not flip")
	w.move(edge-Vector2(35,0))
	w.move(edge-Vector2(36,0))
	w.finish(cfg)
	var pos:=Game._anchored_position(area,Vector2i(band.size),w.strip_anchor(cfg))
	check(w.dock_left and w.dock.position.x==7. and w.cast_origin().x>w.dock.end.x and Vector2(pos-area.position)==w.strip.position,"corner persists left with space for widget")
	check(w.panel==panel and cfg.scale==100,"strip keeps independent controls")
	var corner:=w.strip
	cfg.space=0
	var walk:=Rect2(0,size.y-200,size.x,200)
	w.arrange(cfg,size,walk,false)
	check(not w.dock_left and w.strip_anchor(cfg)==Vector2.ONE,"independent walk starts right")
	w.begin("dock",w.dock.get_center())
	w.move(w.anchor-Vector2(9,90))
	check(not w.dock_left and w.strip.position.y==walk.position.y-90,"vertical drag tolerates horizontal drift")
	w.move(w.anchor-Vector2(150,90))
	w.finish(cfg)
	check(w.dock_left and w.strip.position.x==0. and w.strip.size.x==size.x,"horizontal switch")
	var walking:=w.strip
	w.set_timer(true)
	check(w.dock_left and w.strip==walking and w.dock.end.x<w.cast_origin().x,"timer stays attached")
	cfg.space=3
	w.arrange(cfg,size,Rect2(Vector2.ZERO,size),false)
	check(w.dock.position.is_equal_approx((size-w.dock.size)*.4),"previous free position restored")
	w.begin("dock",w.dock.get_center())
	w.move(w.anchor+Vector2(55,-45))
	w.finish(cfg)
	var free:=w.dock
	check(w.cast_origin()==Vector2.ZERO and w.strip.size==size and w.gutter()==0.,"free move leaves full desktop alone")
	cfg.windows=JSON.parse_string(JSON.stringify(cfg.windows))
	for mode in [0,1]:
		cfg.space=mode
		var saved:=walking if mode==0 else corner
		var origin:=Game._anchored_position(area,Vector2i(saved.size),w.strip_anchor(cfg))
		w.arrange(cfg,size,Rect2(Vector2(origin-area.position),saved.size),false)
		check(w.strip==saved and w.dock_left,"saved side and lane restored "+str(mode))
		for i in 4:
			var c:Vector2=Windows.CORNERS[i]
			var handle:=w.dock.position+w.dock.size*c
			w.begin("dock"+str(i),handle)
			w.move(handle+(2.*c-Vector2.ONE)*10.)
			w.finish(cfg)
			check(w.dock_left and w.strip==saved and w.dock.end.x<w.cast_origin().x,"corner grip stays attached")
		w.begin("dock",w.dock.get_center())
		w.move(w.anchor+Vector2(size.x-saved.size.x+60.,0))
		w.finish(cfg)
		check(not w.dock_left and w.dock.end.x<=size.x and w.cast_origin()==w.strip.position,"switch back to right")
	cfg.space=3
	w.arrange(cfg,size,Rect2(Vector2.ZERO,size),false)
	check(w.dock.is_equal_approx(free),"free position and size survive other scene drags")

func _monitor_change():
	var w:=Windows.new()
	var cfg:={"space":3,"scale":175,"windows":{"panel":[.65,.83],"size":[2020,1150],"dock":[.87,.31],"zoom":2.5}}
	var big:=Vector2(3840,2080)
	var small:=Vector2(1366,728)
	w.arrange(cfg,big,Rect2(Vector2.ZERO,big),true)
	var original:=w.panel
	var widget:=w.dock
	w.arrange(cfg,small,Rect2(Vector2.ZERO,small),true)
	check(Rect2(Vector2.ZERO,small).grow(.01).encloses(w.panel) and is_equal_approx(w.panel.size.aspect(),Windows.PANEL.aspect()),"legacy sizes fitted to a smaller monitor")
	w.arrange(cfg,big,Rect2(Vector2.ZERO,big),true)
	check(w.panel==original and w.dock==widget and cfg.scale==175,"returning to a larger monitor restores preferred geometry")
	w.maximize()
	w.arrange(cfg,small,Rect2(Vector2.ZERO,small),false)
	check(w.maximized and w.panel.get_center().is_equal_approx(small*.5) and is_equal_approx(w.panel.size.y,small.y),"maximize follows the current monitor")
	w.arrange(cfg,big,Rect2(Vector2.ZERO,big),false)
	w.maximize()
	check(w.panel==original,"restore across monitor changes")
