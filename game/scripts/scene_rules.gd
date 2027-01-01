extends RefCounted
## Stable persisted desktop IDs. PLAY is a temporary view over the same roster.
const WALK:=0
const CORNER:=1
const ROAM:=3
const PLAY:=-1
const MAX_CAST := 10
const MAX_WALK_CAST := 20
const MAX_ROAM_CAST := 100
const MAX_PLAY_CAST := MAX_ROAM_CAST
const DEFAULT_ROAM_LIMIT := 10
const DEFAULT_LIMIT := 5
const MAX_FURNITURE := 8
const SPACES := [WALK,CORNER,ROAM]

static func ids(values: Array, allowed: Array, limit: int, allow_duplicates := false) -> Array:
	var result := []
	for item in values:
		if typeof(item) not in [TYPE_INT, TYPE_FLOAT] or item != int(item):
			continue
		var id := int(item)
		if id in allowed and (allow_duplicates or id not in result):
			result.append(id)
		if result.size() >= limit:
			break
	return result

static func cast_limit_for(space:int) -> int:
	match space:
		WALK:return MAX_WALK_CAST
		ROAM:return MAX_ROAM_CAST
		PLAY:return MAX_PLAY_CAST
	return MAX_CAST

static func limit(ui:Dictionary,space:int)->int:
	if space==PLAY:return clampi(int(ui.get("play_limit",ui.limit)),1,MAX_PLAY_CAST)
	return ui.limit if space==ui.space else int(ui.limits[str(space)])

static func ensure_play_limit(ui:Dictionary):
	if not ui.has("play_limit"):ui.play_limit=limit(ui,PLAY)

static func visible(ui:Dictionary,playground:=false)->Array:
	return ui.cast.slice(0,limit(ui,PLAY if playground else ui.space))

# Return true only if the current desktop needs to be resynchronised.
static func adjust(ui:Dictionary,space:int,delta:int,shift:bool)->bool:
	if space!=PLAY and space not in SPACES:return false
	var old:=limit(ui,space)
	if shift and space!=CORNER:delta*=5
	var value:=clampi(old+delta,1,cast_limit_for(space))
	if space==PLAY:
		ui.play_limit=value
		return false
	ui.limits[str(space)]=value
	if space!=ui.space:return false
	ui.limit=value
	return old!=value

static func _cast_limit(value: Variant, fallback: int, space:=1) -> int:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or value != int(value): return clampi(fallback,1,cast_limit_for(space))
	return clampi(int(value), 1, cast_limit_for(space))

static func restore_space(ui: Dictionary) -> void:
	# The former compact space (2) now opens in the desk corner (1).
	var space: Variant = ui.get("space", 1)
	ui.space = 1
	if typeof(space) in [TYPE_INT, TYPE_FLOAT] and space == int(space) and int(space) in SPACES:
		ui.space = int(space)
	var previous := _cast_limit(ui.get("limit"), DEFAULT_LIMIT)
	var limits: Dictionary = ui.limits if ui.get("limits") is Dictionary else {}
	ui.limits = {
		"0": _cast_limit(limits.get("0"), previous, 0),
		"1": _cast_limit(limits.get("1"), previous),
		"3": _cast_limit(limits.get("3"), DEFAULT_ROAM_LIMIT, 3)
	}
	ui.limit = ui.limits[str(ui.space)]
	if ui.has("play_limit"):ui.play_limit=_cast_limit(ui.play_limit,ui.limit,-1)
	if not ui.get("hide_ui") is bool: ui.hide_ui = false
	ui.erase("icon_bounce")

static func _furniture_positions(raw:Variant, owned:Array, space:int) -> Dictionary:
	# A scalar is the old fraction of horizontal travel, even in roaming.
	# A roaming pair instead represents the center on both canvas axes.
	var result:={}
	if not raw is Dictionary:return result
	for id in owned:
		for index in MAX_FURNITURE:
			var key:=str(id) if index==0 else "%d:%d"%[id,index]
			var value:Variant=raw.get(key)
			if typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)):
				result[key]=clampf(value,0.,1.)
			elif space==3 and value is Array and value.size()==2:
				if typeof(value[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(value[1]) not in [TYPE_INT,TYPE_FLOAT]:continue
				if is_finite(float(value[0])) and is_finite(float(value[1])):
					result[key]=[clampf(value[0],0.,1.),clampf(value[1],0.,1.)]
	return result

static func restore_furniture(d:Dictionary, version:int) -> void:
	# Only inactive layouts live in this map. The current layout stays in
	# placed and furniture_positions so a direct replacement also persists.
	var ui:Dictionary=d.ui
	var saved:Dictionary=ui.furniture_layouts if version>=6 and ui.get("furniture_layouts") is Dictionary else {}
	var positions:Variant=ui.get("furniture_positions")
	d.placed=ids(d.placed,d.owned,MAX_FURNITURE,true)
	ui.furniture_positions=_furniture_positions(positions,d.owned,ui.space)
	# The full-screen playground borrows the inventory, never a desktop layout.
	var play:Dictionary=ui.playground_layout if ui.get("playground_layout") is Dictionary else {}
	ui.playground_layout={
		"placed":ids(play.placed if play.get("placed") is Array else [],d.owned,MAX_FURNITURE,true),
		"positions":_furniture_positions(play.get("positions"),d.owned,3)
	}
	ui.furniture_layouts={}
	for space in SPACES:
		if space==ui.space:continue
		var key:=str(space)
		var entry:Dictionary=saved[key] if saved.get(key) is Dictionary else {}
		var placed:Array=entry.placed if entry.get("placed") is Array else d.placed
		ui.furniture_layouts[key]={
			"placed":ids(placed,d.owned,MAX_FURNITURE,true),
			"positions":_furniture_positions(entry.get("positions",positions),d.owned,space)
		}

static func switch_space(data:Dictionary,space:int) -> bool:
	var ui:Dictionary=data.ui
	if space not in SPACES or space==ui.space:return false
	var key:=str(space)
	var previous:=str(ui.space)
	ui.limits[previous]=ui.limit
	ui.furniture_layouts[previous]={
		"placed":data.placed.duplicate(),
		"positions":ui.furniture_positions.duplicate(true)
	}
	var layout:Dictionary=ui.furniture_layouts.get(key,{"placed":[8],"positions":{}})
	ui.furniture_layouts.erase(key)
	ui.space=space
	ui.limit=ui.limits[key]
	data.placed=layout.placed
	ui.furniture_positions=layout.positions
	return true
