extends SceneTree

# Test the same geometry used by _layout without spawning any game or tray window.
const Game = preload("res://scripts/main.gd")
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
		for mode in [0,1,Game.ROAM]:
			for zoom in [70,100,150,160,175,200,250,300,350,400]:
				_case(area,mode,zoom)
	var full := Game._layout_metrics(Vector2i(3840,2080),400,1,false)
	check(full.pixels==Vector2i(3456,800) and full.factor==4.0,"4K full-size folded corner")
	var wide := Game._layout_metrics(Vector2i(3840,2080),400,0,false)
	check(wide.pixels==Vector2i(3840,800) and wide.desk==960,"4K full-size roaming")
	var desktop := Game._layout_metrics(Vector2i(2560,1392),400,Game.ROAM,false)
	check(desktop.pixels==Vector2i(2560,1392) and desktop.logical.y==710,"2K desktop uses available height")
	var laptop := Game._layout_metrics(Vector2i(1366,728),400,Game.ROAM,false)
	check(laptop.pixels==Vector2i(1366,728) and is_equal_approx(laptop.factor,728./710.),"laptop desktop keeps room for panel")
	for i in Game.ZOOM_STEPS.size():
		var current:int=Game.ZOOM_STEPS[i]
		check(Game._zoom_step(current,-1)==Game.ZOOM_STEPS[maxi(0,i-1)],"step down %s"%current)
		check(Game._zoom_step(current,1)==Game.ZOOM_STEPS[mini(i+1,Game.ZOOM_STEPS.size()-1)],"step up %s"%current)
	check(Game._zoom_step(173,-1)==160 and Game._zoom_step(173,1)==175,"legacy saved custom zoom")
	print("Milkyfrog zoom checks: %d, failures: %d"%[checks,failures])
	quit(1 if failures else 0)

func _case(area:Rect2i, mode:int, zoom:int) -> void:
	var tag:="%s mode %d zoom %d"%[area.size,mode,zoom]
	var opened:=Game._layout_metrics(area.size,zoom,mode,true)
	var folded:=Game._layout_metrics(area.size,zoom,mode,false)
	check(opened.folded==folded.factor and folded.factor>=opened.factor,tag+" scale preview")
	check(is_equal_approx(opened.factor,minf(zoom*0.01,minf(area.size.x/864.0,area.size.y/710.0))),tag+" panel fit")
	if mode==Game.ROAM:
		check(opened==folded,tag+" desktop unaffected by opening menu")
		check(opened.pixels==area.size and opened.desk==opened.logical.x,tag+" full usable desktop")
		check(opened.logical==Vector2i((Vector2(area.size)/opened.factor).round()),tag+" desktop canvas follows zoom")
		check(opened.logical.x>=864 and opened.logical.y>=710,tag+" full panel and dock fit")
	else:
		for anchor in [Vector2.ZERO,Vector2(0.08,0.14),Vector2(0.48,0.49),Vector2(0.51,0.5),Vector2(0.65,0.81),Vector2.ONE]:
			_menu_case(area,opened,folded,anchor,tag)
		check(opened.logical.x>=864 and opened.logical.y==710,tag+" fixed panel canvas")
		check(folded.logical.y==200 and folded.logical.x==folded.desk,tag+" folded canvas")
		if zoom==400 and area.size.x>area.size.y:
			check(folded.factor>opened.factor,tag+" independent folded scale")
		check(is_equal_approx(folded.factor,minf(zoom*0.01,minf(area.size.x/864.0,area.size.y/200.0))),tag+" folded fit")
	for layout in [opened,folded]:
		var logical:Vector2i=layout.logical
		var pixels:Vector2i=layout.pixels
		check(layout.desk>=864 and layout.desk<=logical.x,tag+" usable stage")
		check(layout.factor<=zoom*0.01 and layout.factor>=0.7-0.00001,tag+" zoom bounds")
		if mode==0: check(pixels.x==area.size.x,tag+" roaming width")
		for anchor in [Vector2.ZERO,Vector2.ONE,Vector2(0.35,0.83),Vector2(-1,2)]:
			var pos:=Game._anchored_position(area,pixels,anchor)
			var bounds:=Rect2i(pos,pixels)
			check(area.encloses(bounds),tag+" visible on monitor")
			if anchor==Vector2.ONE: check(bounds.end==area.end,tag+" flush with taskbar")
			if anchor==Vector2.ZERO: check(pos==area.position,tag+" upper left")
		# The top-right panel button and bottom-right dock must invert through
		# the physical-pixel mapping used by main.gd's hit testing.
		var targets:=[Vector2(logical.x-69,logical.y-75)]
		if layout==opened: targets.append(Vector2(logical.x-75,logical.y-710+44))
		for p in targets:
			var pixel:Vector2=(p*Vector2(pixels)/Vector2(logical)).round()
			var mapped:=pixel*Vector2(logical)/Vector2(pixels)
			check(mapped.distance_to(p)<1.02,tag+" mapped hit point")

func _menu_case(area:Rect2i,opened:Dictionary,folded:Dictionary,anchor:Vector2,tag:String) -> void:
	var px:Vector2i=opened.pixels
	var logical:Vector2i=opened.logical
	var desk:int=opened.desk
	var open:=Game._placement(area,px,logical,desk,anchor)
	var closed:=Game._placement(area,folded.pixels,folded.logical,folded.desk,anchor)
	var strip:Vector2i=open.strip
	var origin:Vector2i=open.window
	var below:=anchor.y<0.5
	var ratio:=Vector2(px)/Vector2(logical)
	var desk_screen:=origin+Vector2i((Vector2(strip)*ratio).round())
	var expected:=Game._anchored_position(area,Game._strip_size(px,logical,desk),anchor)
	check(area.encloses(Rect2i(origin,px)),tag+" on-screen open")
	check(closed.strip==Vector2i.ZERO and closed.window==Game._anchored_position(area,folded.pixels,anchor),tag+" folded anchor")
	check(open.panel_y==(200 if below else 0) and strip.y==(0 if below else 510),tag+" side selection")
	var panel:=Rect2i(logical.x-864,open.panel_y,864,510)
	var pets:=Rect2i(strip,Vector2i(desk,200))
	check(not panel.intersects(pets) and Rect2i(Vector2i.ZERO,logical).encloses(pets),tag+" independent menu and stage")
	check(absi(desk_screen.x-expected.x)<=ceili(ratio.x*0.5),tag+" stage follows horizontal anchor")
	var limit_y:=area.end.y-px.y if below else area.position.y+roundi(510*ratio.y)
	check(desk_screen.y==(mini(limit_y,expected.y) if below else maxi(limit_y,expected.y)),tag+" minimum vertical displacement")
	if is_equal_approx(opened.factor,folded.factor):
		var fits:bool=expected.y<=limit_y if below else expected.y>=limit_y
		if fits: check(absi(desk_screen.y-closed.window.y)<=1,tag+" no vertical jump")
	var moved:=origin.clamp(area.position,area.end-px)
	moved.x=area.end.x-px.x if anchor.x<0.5 else area.position.x
	var drag:=Game._drag_anchor(area,px,logical,desk,Vector2(strip),origin,moved,anchor)
	check(drag.y==anchor.y,tag+" horizontal drag retains vertical preference")
	moved=origin
	moved.y=area.position.y if anchor.y>0.5 else area.end.y-px.y
	drag=Game._drag_anchor(area,px,logical,desk,Vector2(strip),origin,moved,anchor)
	check(drag.x==anchor.x,tag+" vertical drag retains horizontal preference")
	var restored:=Game._placement(area,folded.pixels,folded.logical,folded.desk,drag)
	if moved.y!=origin.y and is_equal_approx(opened.factor,folded.factor):
		check(absi(restored.window.y-moved.y-roundi(ratio.y*strip.y))<=1,tag+" drag then fold")
	for local in [Vector2(panel.end.x-75,panel.position.y+44),Vector2(pets.end.x-64,pets.position.y+136)]:
		var pixel:Vector2=(local*ratio).round()+Vector2(origin)
		var mapped:Vector2=(pixel-Vector2(origin))/ratio
		check(mapped.distance_to(local)<1.02,tag+" mapped hit both directions")
