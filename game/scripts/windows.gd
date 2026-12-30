extends RefCounted

# Rectangles are in work-area pixels. Positions in saves are fractions of the
# travel left on the current monitor. A smaller monitor never overwrites sizes.
const PANEL := Vector2(864,506)
const MIN_PANEL := Vector2(688,408)
const CORNERS := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
var area := Vector2.ZERO
var panel := Rect2()
var dock := Rect2()
var dock_zoom := 1.
var maximized := false
var action := ""
var start := Rect2()
var anchor := Vector2.ZERO
var strip := Rect2()
var timer := false
var prefs:Dictionary
var _default_panel := Rect2()
var _default_dock := Vector2.ZERO

static func _pair(values:Variant,fallback:Vector2)->Vector2:
	if values is Array and values.size()==2 and (values[0] is float or values[0] is int) and (values[1] is float or values[1] is int):
		var result:=Vector2(values[0],values[1])
		if result.is_finite():return result
	return fallback

func _fit(dim:Vector2,pos:Vector2)->Rect2:
	return Rect2(pos.clamp(Vector2.ZERO,area-dim).round(),dim)

func arrange(cfg:Dictionary,screen:Vector2,band:Rect2,active_timer:bool):
	area=screen
	strip=band
	timer=active_timer
	if not cfg.get("windows") is Dictionary:cfg.windows={}
	prefs=cfg.windows
	maximized=prefs.get("maximized",false)==true
	var initial:=clampf(minf(screen.x/1500.,screen.y/935.),1.,2.)
	var zoom:=minf(initial,minf(area.x/PANEL.x,area.y/PANEL.y))
	var above:=band.get_center().y>=area.y*.5
	_default_dock=band.end-Vector2(7,12)*initial
	if not above:_default_dock.y=maxf(_default_dock.y,band.position.y+146.*initial)
	_restore_dock(initial)
	var pos:=Vector2(band.end.x-PANEL.x*zoom,band.position.y-PANEL.y*zoom if above else band.end.y)
	if int(cfg.space)==3:pos.y=area.y-200.*initial-zoom*PANEL.y
	# Keep the toolbar reachable when it expands from the ring to a timer.
	var size:=(PANEL*zoom).floor()
	var gap:=minf(136.*dock_zoom+10.,area.y)
	var panel_above:=above or int(cfg.space)==3
	if panel_above:pos.y=minf(pos.y,maxf(0.,dock.end.y-gap-size.y))
	else:pos.y=maxf(pos.y,minf(area.y-size.y,dock.position.y+gap))
	_default_panel=_fit(size,pos)
	_restore_panel()

func _restore_panel():
	if maximized:
		panel=Rect2(Vector2.ZERO,area)
		return
	var dim:=_pair(prefs.get("size"),_default_panel.size).clamp(MIN_PANEL.min(area),area).round()
	var at:=_default_panel.position
	if prefs.has("panel"):
		at=(area-dim)*_pair(prefs.panel,Vector2.ONE)
	panel=_fit(dim,at)

func _restore_dock(initial:float):
	var z:Variant=prefs.get("zoom",initial)
	dock_zoom=clampf(z if z is float or z is int else initial,.76,minf(4.,minf(area.x/92.,area.y/136.)))
	var dim:=Vector2(92,136 if timer else 104)*dock_zoom
	var at:=_default_dock-dim
	if prefs.has("dock"):
		# Grow above the bottom edge, unless the dock sits at the top.
		var idle:=Vector2(92,104)*dock_zoom
		at=(area-idle)*_pair(prefs.dock,Vector2.ONE)-(dim-idle)
	dock=_fit(dim,at)

func set_timer(active:bool):
	if timer==active or action.begins_with("dock"):return
	timer=active
	_restore_dock(dock_zoom)

func maximize():
	maximized=not maximized
	prefs.maximized=maximized
	_restore_panel()

func corner(pos:Vector2,large:bool)->int:
	if large and maximized:return -1
	var box:=panel if large else dock
	var pad:=18. if large else clampf(10.*dock_zoom,9.,16.)
	for i in CORNERS.size():
		var c:Vector2=box.position+box.size*CORNERS[i]
		var diff:Vector2=(c-pos).abs()
		if diff.x<=pad and diff.y<=pad:return i
	return -1

func begin(id:String,mouse:Vector2):
	action=id
	anchor=mouse
	start=dock if id.begins_with("dock") else panel
	if id=="band":start=strip

func move(mouse:Vector2):
	if action.is_empty():return
	var delta:=mouse-anchor
	if action=="panel" and maximized:
		if delta.length()<4.:return
		var x:=anchor.x/area.x
		maximize()
		start=Rect2(anchor-Vector2(x*panel.size.x,anchor.y),panel.size)
	var large:=action.begins_with("panel")
	var r:=_fit(start.size,start.position+delta)
	if action=="band":
		strip=r
		return
	if action not in ["panel","dock"]:
		var c:Vector2=CORNERS[int(action.right(1))]
		var opposite:=Vector2.ONE-c
		var fixed:=start.position+start.size*opposite
		var sign_xy:=c*2.-Vector2.ONE
		var room:=((area*c-fixed)*sign_xy).abs()
		var requested:=start.size+delta*sign_xy
		var dim:=requested.round().clamp(MIN_PANEL.min(room),room)
		if not large:
			var base:=Vector2(92,136 if timer else 104)
			var max_zoom:=minf(4.,minf(room.x/base.x,room.y/base.y))
			dock_zoom=clampf(requested.dot(base)/base.length_squared(),minf(.76,max_zoom),max_zoom)
			dim=base*dock_zoom
		r=Rect2(fixed-dim*opposite,dim)
	if large:panel=r
	else:dock=r

func finish(cfg:Dictionary):
	if action.is_empty():return
	if (action=="panel" and panel==start) or (action=="dock" and dock==start):
		action=""
		return
	if action=="band":
		var a:=strip.position/(area-strip.size).max(Vector2.ONE)
		if strip.size.x<area.x:cfg.x=a.x
		if strip.size.y<area.y:cfg.y=a.y
	elif action.begins_with("dock"):
		var dim:=Vector2(92,104)*dock_zoom
		var a:=(dock.end-dim)/(area-dim).max(Vector2.ONE)
		prefs.dock=[a.x,a.y]
		prefs.zoom=dock_zoom
		if not prefs.has("panel") and not maximized:
			var p:=panel.position/(area-panel.size).max(Vector2.ONE)
			prefs.panel=[p.x,p.y]
			prefs.size=[panel.size.x,panel.size.y]
	elif not maximized:
		var a:=panel.position/(area-panel.size).max(Vector2.ONE)
		prefs.panel=[a.x,a.y]
		prefs.size=[panel.size.x,panel.size.y]
	action=""
