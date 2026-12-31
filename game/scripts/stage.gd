extends Node2D
## Taskbar theatre. All coordinates are local to the transparent desktop strip.
## IDs identify species; two printed pets of the same kind are separate actors.

signal touched(id: int)
signal furniture_moved()
signal choose_source(id: int)
signal story(title: String, cast_ids: Array)
signal encounter(kind: String, cast_ids: Array)

var social := preload("res://scripts/social.gd").new()

const Icons = preload("res://scripts/icons.gd")
const INK := Color("413236")
const PAPER := Color("fffef4")
const MINT := Color("71dbc0")
const MAPLE := Color("ffda9e")
const CORAL := Color("ff8862")
const TURQUOISE := Color("276464")
const SHADOW := Color(0.39, 0.21, 0.13, 0.14)
const HEIGHTS := [112, 76, 81, 93, 104, 87, 46, 75, 85, 94, 103, 78, 105, 105, 110, 97, 30, 79, 72, 72]
const LAUGH_PAGES := [
	preload("res://assets/laugh/laugh0.png"),
	preload("res://assets/laugh/laugh1.png"),
	preload("res://assets/laugh/laugh2.png")]
const LAUGH_AUDIO = preload("res://assets/laugh/laugh.wav")
# Frames 425..431 in the wallpaper are its hard reset to standing.
const LAUGH_TURN := 424
const LAUGH_FPS := 30.0
const LAUGH_DURATION := (2 * LAUGH_TURN + 1) / LAUGH_FPS
const PUP_LAUGH := preload("res://assets/laugh/pup.png")
# The source GIF uses irregular delays. Start times are in centiseconds.
const PUP_TIMES := [0,10,13,22,36,49,57,73,82,93,109,120,133,144,157,168,181,192,205,216,227,242,253,264,277,290,301,312]
const PUP_SETTLE := 0.13
const PUP_RISE := 0.16
const CAT_LAUNCH := 0.22
const CAT_SPIN := 1.35
const CAT_SETTLE := 0.28
const PHONE_RAISE := .21
const PHONE_GLANCE := 1.15
const PHONE_LOWER := .69
const PHONE_FINISH := PHONE_GLANCE + PHONE_LOWER + .28
const PUP_SPEED := 1.75
const PUP_CLIP_CS := 323
# 0..27, then 26..1. Play each endpoint only once, with its own GIF delay.
const PUP_LOOP_CS: int = PUP_CLIP_CS + PUP_TIMES[-1] - PUP_TIMES[1]
const PUP_LOOP := PUP_LOOP_CS / (100. * PUP_SPEED)
const PUP_DURATION := PUP_SETTLE + PUP_LOOP + PUP_RISE
const WAKE_ANGER_CHANCE := .30
const NORMAL_BUMP_CHANCE := .03
const HOTHEAD_BUMP_CHANCE := .10
const HOTHEAD_ANGER_SECONDS := 18.
const TAP_JOY_CHANCE := .20
const CHEERFUL_CATCH_CHANCE := .50
const JOY_RADIUS := 184.
var _voice_owner: Buddy
var silent := false
var _laugh_voice: AudioStreamPlayer
const FACING := [-1, 1, 1, -1, -1, 1, -1, -1, 1, 1, 1, 1, -1, -1, 1, 1, -1, -1, -1, -1]
const BOING := [230, 315, 180, 275, 200, 264, 308, 110, 185, 218, 180, 202, 195, 295, 148, 160, 360, 165, 225, 152]
const HELD_ICONS := ["?", "heart", "!", "coin", "note", "?", "star", "?", "food", "!", "coin", "?", "bubbles", "heart", "star", "star", "!", "coin", "bubbles", "?"]
const FALL_SPEED := [1.0, 0.81, 1.06, 0.92, 0.82, 1.0, 0.85, 1.24, 1.05, 0.90, 1.34, 0.96, 0.59, 0.89, 0.36, 0.40, 0.89, 1.50, 0.66, 1.14]
const VOICES := [
	["哈哈哈", "Ha ha!"], ["芜湖！", "Whee!"], ["别煎我", "Sunny side?"],
	["没偷哦", "Wasn't me"], ["今天粉好", "In the pink"], ["汪！", "Woof!"],
	["豆！", "Bean!"], ["很稳定", "Rock solid"], ["开饭啦", "Lunch!"],
	["天亮了", "Rise!"], ["轻轻松松", "Too easy"], ["呼噜…", "Purr…"],
	["咕噜", "Blub!"], ["听见了", "All ears"], ["准了", "Granted"],
	["起飞", "Take off!"], ["弹射！", "Boing!"], ["值钱了", "Priceless"], ["服务器繁忙", "Server busy"], ["在赶了", "On my way"]
]
const PROP_SAYS := [
	["躺一会儿", "Five more…"], ["再来！", "Again!"], ["有氧摸鱼", "Cardio!"],
	["吨吨吨", "Gulp gulp"], ["下一集", "One more"], ["你也在上班？", "You too?"],
	["查无此蛙", "Out of office"], ["正在输入…", "Typing…"], ["长高点", "Grow!"],
	["打个光", "Spotlight"], ["踩点", "On beat"], ["续命", "Refuel"]
]
# Index is stable in the album. Last two strings are on-stage dialogue.
const ACTS := [
	["全员弹性上班", "Flexible hours", "全体起跳！", "Everybody up!"],
	["滚动式交接", "Rolling handover", "我先滚了", "Gotta roll!"],
	["工间广播体操", "Desk aerobics", "左，右，左", "Left, right!"],
	["年度证件照", "Team portrait", "茄子！", "Cheese!"],
	["集体带薪睡觉", "Paid nap time", "开会中", "In a meeting"],
	["发现年终奖", "Bonus day", "有钱啦！", "Payday!"],
	["无声辩论赛", "Silent debate", "……", "…"],
	["原地发射成功", "Liftoff", "三，二，一！", "3, 2, 1…"],
	["膨胀的自信", "Inflated egos", "看我！", "Look at me!"],
	["复印机有重影", "Double vision", "你是谁？", "Who's that?"],
	["临时调换工位", "Musical desks", "换个位置", "New desk!"],
	["午休排队领饭", "Lunch queue", "加个蛋", "Extra egg!"],
	["稿纸漫天飞", "Paper storm", "我的周报！", "My report!"],
	["摸鱼合唱团", "Office choir", "啦啦啦", "La la la"],
	["误入缩印模式", "Pocket edition", "变小了！", "Tiny!"],
	["办公室失重", "Zero gravity", "有点飘", "Floating…"],
	["反向通勤", "Reverse commute", "下班！", "Clocking out!"],
	["团建尬舞", "Awkward disco", "跟上节奏", "Keep up!"],
	["爱心批发部", "Love in bulk", "收下吧", "For you!"],
	["假装很忙", "Pretend to work", "老板来了", "Boss alert!"]
]

const Temper := preload("res://scripts/temper.gd")
const MAX_CAST := preload("res://scripts/model.gd").MAX_CAST
const MAX_ROAM_CAST := preload("res://scripts/model.gd").MAX_ROAM_CAST
const MAX_FURNITURE := preload("res://scripts/model.gd").MAX_FURNITURE

class Buddy:
	var mood := Temper.new()
	var trait_id:int=Temper.Trait.NORMAL
	var nap_after_crawl:=false
	# The rectangle only culls pairs. Pixel tests use the current drawn frame.
	var collider := Rect2()
	var alpha: BitMap
	var pixel_region := Rect2()
	var to_pixel := Transform2D.IDENTITY
	var frame: Texture2D
	var tint:=Color.WHITE
	var caught_on_phone:=false
	var relay_until:=0.
	var relay_hops:=0
	var previous_x := 0.0
	var inverse_mass := 1.0
	var impact_cooldown := 0.0
	var impact_count := 0
	var retreat:=0.
	var hard_landing := false
	var idle_age:float = -1.0
	var idle_span:float = 0.0
	var next_idle := 0.
	var fallen := 0.
	var topple := false
	var squish := Vector2.ONE
	var squeeze := 0.
	var squeeze_speed := 0.
	var bless_in := 0.
	var trick_origin := 0.0
	var trick_destination := 0.0
	var leap_rates := Vector2.ONE
	var trick_turn := 1
	var laugh_time := -1.0
	var joy_laugh := false
	var laugh_offset := 0.0
	var jump_offset := 0.0
	var id: int
	var x := 0.0
	var home := 0.0
	var y := 0.0 # height above the work surface
	var vx := 0.0
	var vy := 0.0
	var target := 0.0
	# Height above the floor remains independent of movement across the desktop.
	var floor_y := -1.
	var goal_y := -1.
	var pace_y := 0.
	var drift_y := 0.
	var wait := 0.0
	var direction := 1
	var phase := 0.0
	var step := 0.0
	var next_hop := 0.0
	var reaction := 0.0
	var landing := 0.0
	var motion := 0.0
	var spin := 0.0
	var angle := 0.0
	var roll := 0.0
	var prop := -1
	var prop_slot := -1
	var use_time := 0.0
	var activity := 0
	var celebrating := 0.0
	var message := ""
	var message_time := 0.0
	var box := Rect2()
	var size := Vector2.ZERO
	var center := Vector2.ZERO
	var zoom := 1.0
	var lean := 0.0
	var flip := false
	var mirror := false
	var above := 0.0
	var sleep := false
	var focus_age := 0.0
	var focus_weight := 0.0
	var lid := 0.0
	var icon := ""

var last_story := -1
# Species IDs go in the save. The camera needs the actual individuals,
# especially with two encounters involving the same species in one frame.
var _photo_cast:Array=[]
var _portrait:=false
var _tex: Array
var _poses: Dictionary = {}
var _alpha_cache := {}
# Visitors and performers have a null entry. On exit only unfinished crossings
# remain, keyed by individual Buddy so two pets of one species are independent.
var _crossings := {}
# A pair may be solved several times per physics step or stay pressed together.
var _hot_contacts := {}
var _trick_profiles := {}
var _expressive_frames := {}
var expressions: Array = []
var _props: Array
var _font: Font
var _width := 700.0
var _height := 200.0
var _ground := 194.0
var _roam := false
var ui_block:=Rect2()
var notice_block:=Rect2()
var playground:=false
const ROAM_PROP_SIZE:=128.
var dock_block:=Rect2()
var _right := 448.0
var _gutter := 106.0
# Main supplies the live avatar bounds in stage coordinates, including
# the taller timer layout. The panel owns click handling.
var nursery_box := Rect2()
var partner_id := -1
var drop_slot := 0
var _english := false
var _quiet := false
var _ready_for_stage := false
var _buddies: Array[Buddy] = []
var _furniture: Array[int] = []
var _prop_boxes: Array[Rect2] = []
## Keys are ID, ID:1, ID:2, ... . Strips save horizontal travel; desktop
## furniture saves its center as [x / screen width, y / screen height].
var furniture_positions: Dictionary = {}
var drag_prop_index := -1
var drag_prop_active := false
var _prop_press := Vector2.ZERO
var _prop_grab := Vector2.ZERO
var _prop_moved_ms := 0
var _puffs: Array[Dictionary] = []
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _hover: Buddy
var _held: Buddy
var _anchor := Vector2.ZERO
var _offset := Vector2.ZERO
var _thrown := Vector2.ZERO
var _dragging := false
var _last_move_ms := 0
var _pressed_prop := -1
var _prop_time := 0.0
var _scene := -1
var _actors: Array[Buddy] = []
var _marks: Array[float] = []
var _age := 0.0
var _next_story := 46.0
var _captured := false
var _shuffle: Array[int] = []


func setup(pet_textures: Array, prop_textures: Array, _printer_texture: Texture2D, font: Font, masks:Dictionary={}) -> void:
	_laugh_voice = AudioStreamPlayer.new()
	_laugh_voice.stream = LAUGH_AUDIO
	_laugh_voice.volume_db = -13
	add_child(_laugh_voice)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://scripts/mood.gdshader")
	material = skin
	_tex = pet_textures
	_poses = _tex[0].get_meta("extra_poses", {}) if not _tex.is_empty() and _tex[0] else {}
	_alpha_cache=masks.duplicate()
	for frame in _poses.get("cat_turn",[])+_poses.get("snail",[]): _bitmap(frame)
	for image in pet_textures + expressions + LAUGH_PAGES + [PUP_LAUGH] + prop_textures:
		if image: _bitmap(image)
	_props = prop_textures
	_font = font if font != null else ThemeDB.fallback_font
	_rng.randomize()
	_ready_for_stage = true
	_layout()


func _floor_y(b:Buddy)->float:
	return b.floor_y if _roam else _ground

func _top_edge(b:Buddy)->float:
	return minf(_ground, maxf(b.size.y+30., b.size.length()+7.))

func _gap(a:Buddy,b:Buddy)->float:
	return Vector2(a.x-b.x,_floor_y(a)-_floor_y(b)).length()

func configure(w: float, h: float, lang: String, quiet: bool, _reserved: bool, _source_id: int, _progress: float, roam:=false, gutter:=106.) -> void:
	var resize := not is_equal_approx(w, _width) or not is_equal_approx(h, _height) or roam!=_roam or not is_equal_approx(gutter,_gutter)
	_gutter=gutter
	if resize or (quiet and not _quiet): social.cancel_all(self)
	if resize:
		for b in _buddies:
			if not _roam or not roam: b.floor_y=-1.
			else: b.floor_y*=h/_height
			b.drift_y=0.
			b.pace_y=0.
			b.goal_y=b.floor_y
	_roam=roam
	_width = w
	_height = h
	_english = lang.to_lower().begins_with("en")
	if (quiet and not _quiet) or resize:
		_end_scene()
		for b in _buddies:
			_reset_pose(b)
		if quiet:
			_puffs.clear()
			for b in _buddies:
				b.message_time = 0.0
				b.celebrating = 0.0
	_quiet = quiet
	if resize:
		_cancel_prop_drag()
		_layout()
		queue_redraw()


## Drop session state without replacing the stage, its signals or the cached art.
## A matching starter must be a fresh Buddy, not an actor from the old save.
func reset_session() -> void:
	social.reset(self)
	if _laugh_voice != null: _laugh_voice.stop()
	_voice_owner = null
	_end_scene()
	_age = 0.0
	_clock = 0.0
	_captured = false
	_next_story = 46.0
	last_story = -1
	_shuffle.clear()
	_puffs.clear()
	_buddies.clear()
	_crossings.clear()
	_hot_contacts.clear()
	_hover = null
	_held = null
	_dragging = false
	_anchor = Vector2.ZERO
	_offset = Vector2.ZERO
	_thrown = Vector2.ZERO
	_last_move_ms = 0
	_cancel_prop_drag()
	_pressed_prop = -1
	_prop_time = 0.0
	_furniture.clear()
	_prop_boxes.clear()
	furniture_positions = {}
	partner_id = -1
	drop_slot = 0
	_quiet = false
	queue_redraw()


func set_furniture_layout(positions:Dictionary) -> void:
	# Layout changes must not transfer a visitor (or an old rectangle) to a
	# different instance of the same kind, even for two equal placed arrays.
	_cancel_prop_drag()
	_pressed_prop=-1
	_prop_time=0.
	for i in _furniture.size(): _leave_prop(i)
	_prop_boxes.clear()
	_furniture.clear()
	furniture_positions=positions
	queue_redraw()


func sync_cast(ids: Array, placed: Array, traits: Array=[]) -> void:
	var fresh: Array[Buddy] = []
	var old := _buddies.duplicate()
	var capacity:=MAX_ROAM_CAST if _roam else preload("res://scripts/model.gd").MAX_WALK_CAST
	for slot in ids.size():
		if fresh.size() >= capacity:
			break
		var id := int(ids[slot])
		if id < 0 or id >= HEIGHTS.size():
			continue
		var nature:=int(traits[slot]) if slot<traits.size() else Temper.Trait.NORMAL
		if nature<0 or nature>Temper.Trait.SLEEPY: nature=Temper.Trait.NORMAL
		var b: Buddy
		for same in old:
			if same.id==id and same.trait_id==nature:
				b = same
				old.erase(same)
				break
		if b == null:
			b = Buddy.new()
			b.id = id
			b.trait_id=nature
			b.phase = _rng.randf_range(0, TAU)
			b.next_idle = _clock + 5. + 1.5*b.phase
			b.bless_in = 9. + b.phase
			b.direction = 1 if fresh.size() % 2 == 0 else -1
			b.x = _right * (fresh.size() + 0.5) / maxf(ids.size(), 1)
			b.wait = _rng.randf_range(1.0, 3.0)
			if b.id==11:
				b.wait=3.5+b.phase*.5
				b.next_idle=_clock+b.wait
			if b.id in [7,17]: b.wait+=5.5
			b.target = b.x
		fresh.append(b)
	if _held != null and not fresh.has(_held):
		_held = null
		_dragging = false
	if _voice_owner != null and not fresh.has(_voice_owner):
		_laugh_voice.stop()
		_voice_owner = null
	for actor in _actors:
		if not fresh.has(actor):
			_end_scene()
			break
	_buddies = fresh
	if fresh.size()<2:
		_crossings.clear()
		_hot_contacts.clear()
	for removed in old:
		social.cancel(self,removed)
		_crossings.erase(removed)
	var old_props := _furniture.duplicate()
	var old_boxes := _prop_boxes.duplicate()
	_furniture.clear()
	for i in placed:
		if _furniture.size()>=MAX_FURNITURE: break
		if int(i) >= 0 and int(i) < PROP_SAYS.size():
			_furniture.append(int(i))
	var previous_slots: Array[int] = []
	if old_props != _furniture:
		social.cancel_prop(self)
		_cancel_prop_drag()
		_pressed_prop = -1
		_prop_boxes.clear()
		var old_keys := _prop_keys(old_props)
		for key in _prop_keys(_furniture):
			previous_slots.append(old_keys.find(key))
	for b in _buddies:
		if b.prop < 0: continue
		if old_props != _furniture:
			var slot := b.prop_slot
			if slot < 0 or slot >= old_props.size() or old_props[slot] != b.prop:
				slot = old_props.find(b.prop)
			b.prop_slot = previous_slots.find(slot) if slot >= 0 else -1
		if b.prop_slot < 0 and (old_props != _furniture or not _furniture.has(b.prop)):
			b.target = b.x
			b.goal_y = b.floor_y
			b.prop = -1
			b.use_time = 0.0
			b.message_time = 0.0
	_layout()
	if old_props != _furniture:
		for i in _furniture.size():
			var old_index := previous_slots[i]
			if old_index >= 0 and old_index < old_boxes.size():
				_prop_boxes[i].position.x = old_boxes[old_index].get_center().x - _prop_boxes[i].size.x * 0.5
				if _roam: _prop_boxes[i].position.y = old_boxes[old_index].get_center().y - _prop_boxes[i].size.y * 0.5
		_fit_props()
		for b in _buddies:
			if b.prop < 0:
				continue
			var j := _visitor_slot(b)
			if j < 0: continue
			var old_index := previous_slots[j]
			if old_index >= 0 and old_index < old_boxes.size() and _prop_boxes[j].get_center().distance_to(old_boxes[old_index].get_center()) > 3.0:
				_leave_prop(j)
	queue_redraw()


func _layout() -> void:
	var old_right := _right
	var old_boxes := _prop_boxes.duplicate()
	var changed_height:=not is_equal_approx(_height-5.,_ground)
	_ground = _height - 5.0
	# The stage origin already accounts for a dock on the left.
	_right = _width if _roam else _width - _gutter
	_prop_boxes.clear()
	# The initial layout is a seating plan, never a command to return to a seat.
	var known: Array[Buddy] = []
	var arrivals: Array[Buddy] = []
	var growing := {}
	var resized := not is_equal_approx(old_right, _right) or changed_height
	var pcount := _furniture.size()
	var slots := _buddies.size() + pcount
	var natural_width := pcount * 128.0
	for b in _buddies:
		if b.size != Vector2.ZERO:
			known.append(b)
			# Several arrivals can happen before a crowded print has reached
			# full size. Do not inflate it through a neighbour on the next sync.
			var target: Vector2 = b.get_meta("natural_size", b.size)
			if not resized and b.size.x < target.x - 0.001:
				growing[b] = b.size
		else:
			arrivals.append(b)
		_resize_actor(b)
		natural_width += b.size.x
	# Keep the original seating plan up to three items, and on wide screens.
	# On a crowded desk use the existing background layer as its own row so
	# all eight pieces remain legible without shrinking the pets further.
	var separate:=_roam or (pcount>3 and natural_width+7.*slots>_right)
	var desired:=natural_width+7.*slots
	if separate:
		desired-=(pcount-3)*(128.+7.)
		natural_width-=pcount*128.
		slots-=pcount
	var factor := clampf(_right / maxf(desired, 1.0), 0.06, 1.0)
	if _roam:
		factor = 1.0
	var free := _right - natural_width * factor
	var gap := free / maxf(1, slots)
	var x := gap * 0.5
	var actor_idx := 0
	var prop_idx := 0
	var side := ROAM_PROP_SIZE if _roam else minf(128.0 * factor, _right / maxi(pcount, 1) - 3.0)
	if separate:
		for i in pcount:
			var px:=(_width-106. if _roam else _right)*(i+.5)/pcount-side*.5
			_prop_boxes.append(Rect2(px,_ground-side*.955,side,side))
		prop_idx=pcount
	for slot in slots:
		var prop_slot := floori(slots * (prop_idx + (0.19 if pcount == 1 else 0.5)) / maxi(1, pcount))
		if prop_idx < pcount and slot == prop_slot:
			var px := clampf(x, 0.0, _right - side)
			_prop_boxes.append(Rect2(px, _ground - side * 0.955, side, side))
			x += side + gap
			prop_idx += 1
		else:
			var b := _buddies[actor_idx]
			b.size *= factor
			if _roam:
				if b.floor_y<0.:
					b.floor_y=lerpf(_top_edge(b),_ground,.16+.72*fposmod(.19+actor_idx*.618034,1.))
					b.goal_y=b.floor_y
				# The walking margin includes jump clearance. A visitor can
				# stand closer to the top while using an elevated prop.
				if resized or b.prop<0:
					b.floor_y=clampf(b.floor_y,_top_edge(b),_ground)
					b.goal_y=clampf(b.goal_y,_top_edge(b),_ground)
			else:
				b.floor_y=_ground
				b.goal_y=_ground
			b.set_meta("natural_size", b.size)
			b.home = _fit_x(b, x + b.size.x * 0.5)
			if _roam:b.home=_fit_x(b,_right*(actor_idx+.5)/maxi(1,_buddies.size()))
			if b != _held and (b in arrivals or resized):
				b.x = b.home
				b.target = b.x
				if resized:
					b.prop = -1
					b.prop_slot = -1
					b.use_time = 0.0
					b.roll = 0.0
			x += b.size.x + gap
			if growing.has(b) and growing[b].x < b.size.x:
				b.size = growing[b]
			actor_idx += 1
	if not resized and old_boxes.size() == pcount:
		_prop_boxes = old_boxes
	if drag_prop_index < 0:
		_fit_props()
	if _roam and not resized and not known.is_empty():
		for newcomer in arrivals:
			_space_arrival(newcomer,known)
			known.append(newcomer)
	if not known.is_empty() and not resized and not _roam:
		# Touching silhouettes can share transparent corners. Adding a pet
		# must never shrink two actors just because their bounds intersect.
		# Search free intervals, from the output tray outwards. No existing
		# member is displaced, even if a new copy is inserted at index zero.
		for newcomer in arrivals:
			known.sort_custom(func(a: Buddy, b: Buddy) -> bool: return a.x < b.x)
			var left := 1.0
			var best_score := -INF
			var best_x := newcomer.home
			for j in known.size() + 1:
				var right := _right - 1 if j == known.size() else known[j].x - known[j].size.x * 0.5
				var space := right - left
				var half := newcomer.size.x * 0.5
				var choices := [(left + right) * 0.5]
				if space >= 2.0 * half + 12.0:
					choices.append(right - half - 6.0)
					choices.append(left + half + 6.0)
				for pos in choices:
					var candidate: float = pos
					var spare := minf(candidate - left, right - candidate) - half
					var score := 100.0 * minf(spare, 3.0) + candidate / _right
					for prop in _prop_boxes:
						if absf(prop.get_center().x - candidate) < half + prop.size.x * 0.40:
							score -= 5.0
					if score > best_score:
						best_score = score
						best_x = candidate
				if j < known.size():
					left = known[j].x + known[j].size.x * 0.5
			newcomer.x = best_x
			newcomer.target = best_x
			newcomer.home = best_x
			# A crowded print starts small in its gap and grows as it clears.
			var room := minf(best_x, _right - best_x) * 2.0
			for body in known:
				room = minf(room, 2.0 * absf(body.x - best_x) - body.size.x)
			if room < newcomer.size.x + 4.0:
				newcomer.size *= clampf((room - 4.0) / newcomer.size.x, 0.025, 1.0)
			known.append(newcomer)
	for b in _buddies:
		if b.laugh_time < 0:
			_pose(b)


func _space_arrival(b:Buddy,others:Array[Buddy]) -> void:
	# A growing roster keeps its old positions. Try dispersed locations rather
	# than repeatedly spawning in the last slot at the right edge.
	var best:=Vector2(b.x,b.floor_y)
	var score:=-INF
	var left:=_fit_x(b,0.)
	var top:=_top_edge(b)
	for n in 36:
		var u:=fposmod(.5+.754877666*(n+others.size()),1.)
		var v:=fposmod(.5+.569840291*(n+others.size()),1.)
		var spot:=Vector2(lerpf(left,_right-left,u),lerpf(top,_ground,v))
		var center:=spot-Vector2(0.,b.size.y*.5)
		if dock_block.intersects(Rect2(center-b.size*.5,b.size)):continue
		var gap:=INF
		for other in others:
			var delta:=center-Vector2(other.x,other.floor_y-other.size.y*.5)
			gap=minf(gap,delta.length()-(other.size.length()+b.size.length())*.5)
			if gap<=score:break
		if gap>score:
			best=spot
			score=gap
	b.home=best.x
	b.x=best.x
	b.previous_x=b.x
	b.target=b.x
	b.floor_y=best.y
	b.goal_y=b.floor_y


func _resize_actor(b: Buddy) -> void:
	var texture: Texture2D = _tex[b.id] if b.id < _tex.size() else null
	var ratio := 0.84 if not texture else texture.get_width() / float(texture.get_height())
	var tall := float(HEIGHTS[b.id])
	tall = minf(tall, (_right - 6) / maxf(ratio, 0.1))
	b.size = Vector2(tall * ratio, tall)


func _fit_x(b: Buddy, px: float) -> float:
	var margin := minf(_right * 0.5, 2.0 + b.size.x * 0.5)
	return clampf(px, margin, _right - margin)


func hit_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if _held != null or drag_prop_index >= 0:
		result.append(Rect2(0, 0, _width, _height))
		return result
	for r in _prop_boxes:
		result.append(r.grow(-r.size.x * 0.09))
	for b in _buddies:
		if not social.hidden.has(b): result.append(b.box.grow(3))
	return result

func _bitmap(texture:Texture2D) -> BitMap:
	# One native bit per source pixel. Even the 425 animation frames use just
	# three shared masks. Never fetch pixels from the renderer in a pair test.
	if not _alpha_cache.has(texture):
		var image:=texture.get_image()
		if image==null or image.is_empty(): return null
		if image.is_compressed(): image.decompress()
		var mask:=BitMap.new()
		mask.create_from_image_alpha(image,0.42)
		_alpha_cache[texture]=mask
	return _alpha_cache[texture]


func _actor_frame(b:Buddy, moving:bool) -> Texture2D:
	if b.id>=_tex.size(): return null
	if not _poses.is_empty() and not _quiet and _seat_index(b)<0:
		if b.id==1:
			if b.fallen>0.: return _poses.mini_fall
			# Keep the same single-foot pose through the grounded part of each stride.
			var mid_jump:=b.y>.1 or b.vy>0. or b.jump_offset>.1 or (b in _actors and b.above>1.)
			var rolling:=_roam and b.mood.mode=="angry" and b.prop<0 and b.motion<=0. and b!=_held and b not in _actors
			if not rolling and (moving or mid_jump or (b==_held and _dragging) or (b.prop in [1,2] and b.use_time>0.)):
				return _poses.mini_air
		if b.mood.mode=="angry" and b.use_time<=0. and b not in _actors:
			match b.id:
				0: return _poses.frog_fury
				1: return _poses.mini_fury
				6: return _poses.bean_fury
		if b.idle_age>=0.:
			if b.id==11 and _poses.has("cat_turn"):
				var turn:=_cat_view(b.idle_age)
				if turn>=0:
					b.flip=(turn>5)!=(b.direction<0)
					return _poses.cat_turn[mini(turn,10-turn)]
			if b.id==1 and b.idle_age>.16 and b.idle_age<2.45: return _poses.mini_heart
			if b.id==0:
				var glance_age:=_phone_glance_age(b)
				if b.idle_age<PHONE_RAISE: return _poses.lower
				if glance_age<0.: return _poses.screen
				if glance_age<PHONE_GLANCE: return _poses.glance
				if glance_age<PHONE_GLANCE+PHONE_LOWER: return _poses.lower
	if b.id==0 and expressions.size()==3:
		if b.sleep: return expressions[2]
		if b.icon=="ha" or (b.prop==4 and b.use_time>0 and not _quiet):
			var n:=42+int((_clock+b.phase)*30)%74
			if not _expressive_frames.has(n):
				var sample:=AtlasTexture.new()
				sample.atlas=LAUGH_PAGES[0]
				sample.region=Rect2(Vector2((n%12)*164+13,(n/12)*222+19),Vector2(138,190))
				_expressive_frames[n]=sample
			return _expressive_frames[n]
	return _tex[b.id]


func _art_size(b:Buddy) -> Vector2:
	var size:=b.size*b.zoom*b.squish
	if b.frame and b.frame!=_tex[b.id]:
		var ratio:=float(b.frame.get_width())/b.frame.get_height()
		if b.fallen>0.:
			size.x=size.y*1.19
			size.y=size.x/ratio
		else:
			size.x=size.y*ratio
	return size


func _alpha_pose(b:Buddy) -> void:
	if social.hidden.has(b):
		b.alpha=null
		b.collider=Rect2()
		b.box=Rect2()
		return
	var tex:=b.frame
	var angle:=b.lean
	var center:=b.center
	var size:=_art_size(b)
	var uv:=Rect2()
	if b.laugh_time>=0.0 and b.id==5:
		var frame:=_pup_frame(b.laugh_time)
		tex=PUP_LAUGH if frame>=0 else _tex[5]
		uv=_pup_uv(frame) if frame>=0 else Rect2(Vector2.ZERO,tex.get_size())
		size=b.box.size
		center=b.box.get_center()
		angle=0.
	elif b.laugh_time>=0.0:
		var index:=_laugh_frame(b.laugh_time)
		var unit:=_laugh_unit(b,index)
		tex=LAUGH_PAGES[index/144]
		uv=_laugh_uv(index)
		size=uv.size*unit
		center.y-=95.0*unit
		angle=0.0
	elif tex!=null:
		if _seat_index(b)>=0:
			tex=_tex[b.id]
			size=b.box.size
			uv=Rect2(0,0,tex.get_width(),tex.get_width()*size.y/maxf(0.01,size.x))
		elif tex is AtlasTexture:
			uv=tex.region
			tex=tex.atlas
		else:
			uv=Rect2(Vector2.ZERO,tex.get_size())
	if tex==null or not uv.has_area() or size.x<=0 or size.y<=0:
		b.alpha=null
		b.collider=Rect2()
		return
	b.alpha=_bitmap(tex)
	b.pixel_region=uv
	# Invert the CanvasItem draw transform, including the horizontal mirror.
	var ratio:=uv.size/size
	if b.flip: ratio.x=-ratio.x
	var c:=cos(angle)
	var s:=sin(angle)
	b.to_pixel=Transform2D(Vector2(c,-s)*ratio,Vector2(s,c)*ratio,Vector2.ZERO)
	b.to_pixel.origin=uv.get_center()-b.to_pixel.basis_xform(center)
	var extent:=Vector2(absf(c)*size.x+absf(s)*size.y,absf(s)*size.x+absf(c)*size.y)
	b.collider=Rect2(center-extent*0.5,extent)


func _solid(b:Buddy,uv:Vector2) -> bool:
	return b.alpha!=null and b.pixel_region.has_point(uv) and b.alpha.get_bit(floori(uv.x),floori(uv.y))


func _actor_at(pos: Vector2, exclude:Buddy=null) -> Buddy:
	# Match the paint order, even when a passer completely overlaps the cast.
	if _held and _held!=exclude and _held.collider.has_point(pos) and _solid(_held,_held.to_pixel*pos):return _held
	var front:Buddy=null
	for b in social.front:
		if b!=exclude and not social.hidden.has(b) and b.collider.has_point(pos) and _solid(b,b.to_pixel*pos):front=b
	if front:return front
	var walker:Buddy=null
	var visitor:Buddy=null
	for i in range(_buddies.size() - 1, -1, -1):
		var b := _buddies[i]
		if b==exclude or social.hidden.has(b):continue
		if b.collider.has_point(pos) and _solid(b,b.to_pixel*pos):
			if b.use_time<=0.:
				if _in_show(b):return b
				if walker==null:walker=b
			elif visitor==null or (_seat_index(visitor)>=0 and _seat_index(b)<0):visitor=b
	return walker if walker else visitor


func _prop_at(pos: Vector2) -> int:
	for i in _prop_boxes.size():
		if _prop_boxes[i].grow(-_prop_boxes[i].size.x * 0.09).has_point(pos):
			return i
	return _drop_target(pos)


func _drop_target(pos: Vector2) -> int:
	# Only an actual piece of furniture can catch a dropped pet. Leave the
	# larger drag handle available for moving a tall, thin lamp with Shift.
	for i in _prop_boxes.size():
		var rect:=_prop_rect(i)
		if not rect.has_point(pos): continue
		var tex:Texture2D=_props[_furniture[i]]
		var pixel:=Vector2i((pos-rect.position)/rect.size*tex.get_size())
		var mask:=_bitmap(tex)
		if mask!=null and mask.get_bitv(pixel): return i
	return -1


func _visitor_slot(b:Buddy) -> int:
	if b.prop < 0: return -1
	if b.prop_slot >= 0 and b.prop_slot < _furniture.size() and _furniture[b.prop_slot] == b.prop:
		return b.prop_slot
	return _furniture.find(b.prop)


func _prop_keys(props:Array) -> Array[String]:
	var keys:Array[String]=[]
	var counts:={}
	for id in props:
		var n:int=counts.get(id,0)
		keys.append(str(id) if n==0 else "%d:%d"%[id,n])
		counts[id]=n+1
	return keys


func _prop_floor(i:int) -> float:
	if not _roam:return _ground
	var box:=_prop_boxes[i]
	return box.position.y+box.size.y*.955


func _prop_obstacles() -> Array[Rect2]:
	# Keep the corner free even if the player starts a timer after placement.
	var blocked:Array[Rect2]=[]
	if not playground:blocked.append(Rect2(_width-106.,_height-156.,106.,156.))
	return blocked


func placement_box(id:int, center:Vector2) -> Rect2:
	var size:=Vector2.ONE*ROAM_PROP_SIZE
	return Rect2(_fit_position(id,size,center-size*.5,_prop_boxes),size)


func _free_position(i:int, wanted:Vector2, occupied:Array[Rect2]) -> Vector2:
	return _fit_position(_furniture[i],_prop_boxes[i].size,wanted,occupied)


func _fit_position(id:int, size:Vector2, wanted:Vector2, occupied:Array[Rect2]) -> Vector2:
	# The closest free rectangle has either the requested coordinate or an
	# obstacle edge on each axis. At most eight objects can be placed.
	var low:=Vector2(0.,8.)
	# Leave room above raised seats so even the tallest guest can use them.
	if id in [0,1,2]:low.y=40. if id!=1 else 64.
	var high:=Vector2(_width-size.x,_ground-size.y*.955).max(low)
	if id==7:
		# The operator stands to the right of the CRT, past its keyboard.
		high.x=maxf(0.,high.x-52.)
		if not playground:
			occupied=occupied.duplicate()
			occupied[0]=occupied[0].grow_individual(52.,0.,0.,0.)
	var desired:=wanted.clamp(low,high)
	var xs:Array[float]=[desired.x]
	var ys:Array[float]=[desired.y]
	var best:=desired
	var distance:=INF
	for box in occupied:
		xs.append(clampf(box.position.x-size.x-2.,low.x,high.x))
		xs.append(clampf(box.end.x+2.,low.x,high.x))
		ys.append(clampf(box.position.y-size.y-2.,low.y,high.y))
		ys.append(clampf(box.end.y+2.,low.y,high.y))
	for x in xs:
		for y in ys:
			var candidate:=Vector2(x,y)
			var score:=candidate.distance_squared_to(desired)
			if score>=distance:continue
			var free:=true
			var bounds:=Rect2(candidate,size).grow(1.)
			for box in occupied:
				if bounds.intersects(box):
					free=false
					break
			if not free:continue
			if score==0.:return candidate
			distance=score
			best=candidate
	return best


func _fit_desktop_props() -> void:
	var occupied:=_prop_obstacles()
	var keys:=_prop_keys(_furniture)
	# Fit saved copies first. A newly added item cannot evict a placed one.
	for saved in [true,false]:
		for i in _prop_boxes.size():
			var value:Variant=furniture_positions.get(keys[i])
			if (value!=null)!=saved:continue
			var rect:=_prop_boxes[i]
			var wanted:=rect.position
			if value is Array and value.size()==2 and typeof(value[0]) in [TYPE_FLOAT,TYPE_INT] and typeof(value[1]) in [TYPE_FLOAT,TYPE_INT]:
				var relative:=Vector2(value[0],value[1])
				if relative.is_finite():
					wanted=relative*Vector2(_width,_height)-rect.size*.5
			elif typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(float(value)):
				# 1.8.0 used a single horizontal fraction and reserved a right strip.
				wanted.x=clampf(float(value),0.,1.)*maxf(0.,_width-106.-rect.size.x)
				wanted.y=_ground-rect.size.y*.955
			_prop_boxes[i].position=_free_position(i,wanted,occupied)
			occupied.append(_prop_boxes[i])


func _fit_props() -> void:
	if _roam:
		_fit_desktop_props()
		return
	# Refit a saved arrangement to the current monitor without overwriting the
	# preferred fractions. Returning to a wider desktop restores the old spacing.
	var order: Array[int] = []
	var keys:=_prop_keys(_furniture)
	for i in _prop_boxes.size():
		var key := keys[i]
		var span := maxf(0.0, _right - _prop_boxes[i].size.x)
		var fraction: Variant = furniture_positions.get(key)
		if typeof(fraction) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(fraction)):
			_prop_boxes[i].position.x = clampf(float(fraction), 0.0, 1.0) * span
		else:
			_prop_boxes[i].position.x = clampf(_prop_boxes[i].position.x, 0.0, span)
		order.append(i)
	order.sort_custom(func(i: int, j: int) -> bool: return _prop_boxes[i].position.x < _prop_boxes[j].position.x)
	var left := 0.0
	for i in order:
		_prop_boxes[i].position.x = maxf(left, _prop_boxes[i].position.x)
		left = _prop_boxes[i].end.x + 2.0
	var right := _right
	order.reverse()
	for i in order:
		_prop_boxes[i].position.x = minf(_prop_boxes[i].position.x, right - _prop_boxes[i].size.x)
		right = _prop_boxes[i].position.x - 2.0


func _leave_prop(i: int) -> void:
	social.cancel_prop(self,i)
	for b in _buddies:
		if _visitor_slot(b) == i:
			b.prop = -1
			b.prop_slot = -1
			b.use_time = 0.0
			b.message_time = 0.0
			b.target = b.x
			b.goal_y = b.floor_y
			b.vx = 0.0
			b.wait = 1.2


func _cancel_prop_drag() -> void:
	drag_prop_index = -1
	drag_prop_active = false
	_prop_press=Vector2.ZERO
	_prop_grab=Vector2.ZERO
	_prop_moved_ms=0


func _move_prop(mouse:Vector2) -> void:
	var i := drag_prop_index
	if i < 0 or i >= _prop_boxes.size():
		_cancel_prop_drag()
		return
	if not drag_prop_active:
		var distance:=mouse.distance_to(_prop_press) if _roam else absf(mouse.x-_prop_press.x)
		if distance < 5.0:
			return
		drag_prop_active = true
		_prop_time = 0.0
		_leave_prop(i)
	_prop_moved_ms = Time.get_ticks_msec()
	var keys:=_prop_keys(_furniture)
	if _roam:
		var blocked:=_prop_obstacles()
		for j in _prop_boxes.size():
			if j!=i:blocked.append(_prop_boxes[j])
		_prop_boxes[i].position=_free_position(i,mouse-_prop_grab,blocked)
		var center:=_prop_boxes[i].get_center()/Vector2(_width,_height)
		furniture_positions[keys[i]]=[center.x,center.y]
		queue_redraw()
		return
	var size := _prop_boxes[i].size.x
	var span := maxf(0.0, _right - size)
	var wanted := clampf(mouse.x - _prop_grab.x, 0.0, span)
	# Project onto the nearest free interval, preserving the grabbed point.
	var occupied: Array[Rect2] = []
	for j in _prop_boxes.size():
		if j != i:
			occupied.append(_prop_boxes[j])
	occupied.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
	var best := _prop_boxes[i].position.x
	var low := 0.0
	for j in occupied.size() + 1:
		var high := span if j == occupied.size() else occupied[j].position.x - size - 2.0
		if high >= low - 0.001:
			var candidate := clampf(wanted, low, maxf(low, high))
			if absf(candidate - wanted) < absf(best - wanted):
				best = candidate
		if j < occupied.size():
			low = occupied[j].end.x + 2.0
	# A full row may have no second free interval. Drag across the centre
	# of another item to exchange their slots, including both saved positions.
	if _prop_boxes.size()>3 and absf(best-wanted)>size*.55:
		for j in _prop_boxes.size():
			if j==i or absf(_prop_boxes[j].position.x-wanted)>size*.4: continue
			_leave_prop(j)
			best=_prop_boxes[j].position.x
			_prop_boxes[j].position.x=_prop_boxes[i].position.x
			furniture_positions[keys[j]]=clampf(_prop_boxes[j].position.x/maxf(span,1.),0.,1.)
			break
	_prop_boxes[i].position.x = best
	furniture_positions[keys[i]] = clampf(best / maxf(span, 1.0), 0.0, 1.0)
	queue_redraw()


func _finish_prop_drag(pos: Vector2) -> void:
	var i := drag_prop_index
	_move_prop(pos)
	var click := not drag_prop_active and _prop_at(pos) == i
	var moved := drag_prop_active
	_cancel_prop_drag()
	if moved: furniture_moved.emit()
	if click:
		_visit_prop(i)
	queue_redraw()


func _poll_prop_drag(mouse: Vector2) -> void:
	if drag_prop_index >= 0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Time.get_ticks_msec() - _prop_moved_ms > 160:
		if drag_prop_active:
			_finish_prop_drag(mouse)
		else:
			_cancel_prop_drag()


func _input(event: InputEvent) -> void:
	if not _ready_for_stage or not is_visible_in_tree() or not (event is InputEventMouse):
		return
	var pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventMouseMotion and drag_prop_index >= 0:
		_move_prop(pos)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _held != null:
		if _dragging or pos.distance_to(_anchor) >= 5.0:
			_dragging = true
			_drag_to(pos)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if ui_block.has_point(pos) or dock_block.has_point(pos) or notice_block.has_point(pos):return
			if pos.x < 0 or pos.x >= _right or pos.y < 0 or pos.y >= _height:
				return
			var b := _actor_at(pos)
			if event.shift_pressed and _prop_at(pos) >= 0:
				b = null
			if b != null:
				if _actors.has(b):
					_end_scene()
				b.caught_on_phone=b.id==0 and (b.frame==_poses.get("screen") or b.frame==_poses.get("glance")) and b.frame!=null
				social.hand.remember(self,b)
				social.cancel(self,b)
				_wake(b)
				_reset_pose(b)
				if b.id in [7,17] and not _quiet: b.squeeze_speed=1.45
				_anchor = pos
				_held = b
				b.hard_landing=false
				_offset = Vector2(b.x, _floor_y(b) - b.y) - _anchor
				b.goal_y=b.floor_y
				b.pace_y=0.
				b.drift_y=0.
				_last_move_ms = Time.get_ticks_msec()
				_dragging = false
				_thrown = Vector2.ZERO
				if not b.joy_laugh:
					b.use_time = 0.0
					b.prop = -1
					b.activity = 0
					b.motion = 0
			else:
				var k := _prop_at(pos)
				if k < 0:
					return
				drag_prop_index = k
				drag_prop_active = false
				_prop_press = pos
				_prop_grab = pos - _prop_boxes[k].position
				_prop_moved_ms = Time.get_ticks_msec()
		elif drag_prop_index >= 0:
			_finish_prop_drag(pos)
		elif _held != null:
			_release(pos)
		else:
			return
		get_viewport().set_input_as_handled()


func _drag_to(pos: Vector2) -> void:
	var b := _held
	b.use_time=0.
	b.prop=-1
	if b.laugh_time >= 0:
		_end_laugh(b)
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _last_move_ms) * 0.001, 0.009, 0.08)
	_last_move_ms = now
	var p := pos + _offset
	var nx := clampf(p.x, b.size.x * 0.5, _right - b.size.x * 0.5)
	var ny := clampf(_ground - p.y, 0, _ground - b.size.y - 2)
	var dy:=ny-b.y
	if _roam:
		var foot:=clampf(p.y,_top_edge(b),_ground)
		dy=b.floor_y-foot
		b.floor_y=foot
		b.goal_y=foot
		ny=0.
	_thrown = _thrown.lerp(Vector2(nx - b.x, dy) / dt, 0.42).limit_length(770)
	b.x = nx
	b.y = ny
	b.angle = lerpf(b.angle, -_thrown.x * 0.0007, 0.28)
	b.spin = 0.0
	b.vx = 0.0
	b.vy = 0.0
	_pose(b)
	social.hand.drag(self,b,pos)


func _release(pos: Vector2) -> void:
	var b := _held
	_wake(b)
	_held = null
	var toss := _dragging
	_dragging = false
	if Time.get_ticks_msec() - _last_move_ms > 125:
		_thrown = Vector2.ZERO
	b.vx = 0.0
	b.target = _fit_x(b, b.x)
	var cheerful:=b.trait_id==Temper.Trait.CHEERFUL
	var already_happy:=b.mood.mode=="happy"
	if not toss and social.hand.clicked(self,b):
		touched.emit(b.id)
		return
	if toss:
		social.hand.press={}
		for ev in social.events.duplicate():
			if ev.kind=="pluck" and ev.get("hen")==b and not ev.has("pop"):
				social.Gestures.pop(self,ev)
			elif ev.kind=="flop" and ev.get("driver")==b and (ev.cast[0].box.has_point(pos) or _thrown.length()>=220.):
				social.cancel(self,ev.cast[0])
	var caught:=b.caught_on_phone and not toss and not _quiet and social.begin(self,"caught",[b],true)
	b.caught_on_phone=false
	if not toss and not caught and not _quiet and b.mood.mode!="happy" and _rng.randf()<(.60 if cheerful else TAP_JOY_CHANCE):
		var seconds:=42.5 if cheerful else LAUGH_DURATION
		if b.id!=0: seconds=27. if cheerful else float(Temper.DURATION.happy)
		b.mood.set_mode("happy",seconds)
	b.wait = _rng.randf_range(2.0, 4.0)
	if caught:
		b.vy=125.
	elif toss and nursery_box.has_point(pos):
		b.x = _fit_x(b, b.x)
		b.target = b.x
		b.vy = 145.0
		_burst(nursery_box.get_center(), MINT, 9)
		choose_source.emit(b.id)
	elif toss and _drop_target(pos) >= 0:
		_visit_prop(_drop_target(pos), b)
	elif toss and _thrown.length()<220. and social.drop(self,b,pos):
		_thrown=Vector2.ZERO
	elif toss:
		if not _quiet and _thrown.length() >= 220.:
			if b.mood.toss_window > 0.:
				b.mood.set_mode("angry")
				b.wait=.25
			b.mood.toss_window=5.
		b.vx = _thrown.x * (0.85 if b.id in [2, 6, 16] else 0.57)
		b.vy = _thrown.y * 0.55
		if _roam:
			b.drift_y=-_thrown.y*.76
			b.vy=minf(154.,_thrown.length()*.26)
		b.topple = b.id==1 and not _quiet and _thrown.length()>235.
		if b.topple and b.y<=.1 and b.vy==0.: b.vy=55.
		b.spin = b.vx * (0.017 if b.id in [2, 6, 16] else 0.005)
		b.motion = 0.95
		b.reaction = 0.6
		_burst(b.center, MAPLE, 4)
		if _thrown.length()>=220.:social.hand.fetch(self,b)
	elif _quiet:
		b.vy=60.*sqrt(float(FALL_SPEED[b.id]))
		b.landing=.85
	else:
		_tap_jump(b)
		if b.id==18 and already_happy:
			_say(b,"我会稳稳地接住你~","I'll catch you, I promise~",2.)
	if b.laugh_time >= 0: _laugh_pose(b)
	else: _pose(b)
	touched.emit(b.id)


func _tap_jump(b:Buddy) -> void:
	# The click itself is enough for a full reaction. Happiness can keep
	# the laugh going, but a failed mood roll still plays the original clip.
	if b.id in [0,5]:
		b.prop=-1
		b.use_time=0.
		if b.laugh_time<0.: _begin_laugh(b,true)
		_sync_joy_laugh(b)
	# Even the heavy, soft species should clear the floor perceptibly.
	b.vy=maxf(BOING[b.id],190.*sqrt(float(FALL_SPEED[b.id])))
	_burst(b.box.get_center(),CORAL if b.id in [4,11] else MAPLE,8)
	if b.id!=0:
		b.message=_say_line(VOICES[b.id])
		b.message_time=1.45
	if b.laugh_time>=0.: return
	b.reaction=1.65
	if b.id in [2,6,16]:
		b.vx=(1 if b.x<_right*.5 else -1)*228.
		b.spin=b.vx*.029
		b.motion=1.05
	elif b.id in [1,3,13]:
		b.spin=1.7*b.direction


func mood_of(index:int) -> String:
	return _buddies[index].mood.mode if index>=0 and index<_buddies.size() else "calm"


# Wake at the first real contact, even if it is too gentle to bounce.
func _wake(b:Buddy, by_collision:=false) -> void:
	if b.mood.mode!="lazy": return
	# Roll once on leaving sleep. The impact itself cannot transmit the new anger.
	var hotheaded:=b.trait_id==Temper.Trait.HOTHEADED
	var grumpy:=by_collision and _rng.randf()<(.90 if hotheaded else WAKE_ANGER_CHANCE)
	if grumpy and social.enabled and not _quiet:
		b.relay_until=_clock+5.5
		b.relay_hops=0
	b.mood.set_mode("angry" if grumpy else "calm",HOTHEAD_ANGER_SECONDS if grumpy and hotheaded else -1.,false)
	b.mood.shown=b.mood.mode
	b.mood.intensity=0.
	b.sleep=false
	b.activity=0
	b.wait=.65
	if b.prop in [0,9]:
		# Carry the height of the cushion into gravity instead of snapping down.
		if b.prop==0 and b.use_time>0.: b.y=maxf(b.y,_floor_y(b)-b.box.end.y)
		b.prop=-1
		b.use_time=0.
		b.message_time=0.
		b.target=b.x


func _mood_ink(b:Buddy) -> Color:
	# The stage also draws UI, text, particles and furniture. Mark neutral
	# sprites explicitly so only the character quads get edge filtering.
	var tint:=Temper.ink(b.mood.shown, b.mood.intensity)
	return Color.MAGENTA if tint==Color.WHITE else tint


func set_mood(index:int,mode:String) -> bool:
	if index<0 or index>=_buddies.size() or mode not in Temper.MODES:
		return false
	var b:=_buddies[index]
	b.mood.set_mode(mode)
	if not _quiet and b.prop<0 and b not in _actors and b!=_held and b.laugh_time<0.:
		b.activity=0
		b.wait=.30 if mode=="angry" else 1.65
		if mode=="calm" and b.motion<=0.:
			b.target=b.x
	queue_redraw()
	return true


func _say_line(lines: Array) -> String:
	return lines[1] if _english else lines[0]


func _can_catch(b:Buddy) -> bool:
	return b.mood.mode=="calm" and b.mood.quiet_time<=0. and b!=_held and b.prop<0 and b.laugh_time<0. and b not in _actors and b.celebrating<=0. and not social.active.has(b)


func _share_anger(sender:Buddy,other:Buddy) -> void:
	# Only the instigator can pass it on. One bump never turns into a riot.
	if sender.mood.mode=="angry" and sender.mood.can_share and sender not in _actors and _can_catch(other):
		sender.mood.can_share=false
		other.mood.set_mode("angry",4.6,false)
		other.wait=.65


func _bless(god:Buddy) -> bool:
	if _quiet or god.id!=14 or not _can_catch(god) or god.motion>0.: return false
	var near:Array[Buddy]=[]
	for other in _buddies:
		if other==god or not _can_catch(other) or other.fallen>0. or other.motion>0. or other.y>4.: continue
		if _gap(other,god)<184.: near.append(other)
	if near.is_empty(): return false
	var guest:=near[_rng.randi_range(0,near.size()-1)]
	_stop_idle(guest)
	guest.activity=0
	guest.mood.set_mode("happy",9.,false)
	var start:=_puffs.size()
	_burst(god.center,MAPLE,4)
	_burst(guest.center-Vector2(0.,guest.size.y*.26),MAPLE,6)
	for i in range(start,_puffs.size()): _puffs[i].star=true
	return true


func _share_joy(sender:Buddy) -> void:
	var mood:=sender.mood
	# Each new link takes a beat to laugh. Roster order should never let
	# a contagious wave cross a whole row within one rendered frame.
	if social.enabled and not mood.laugh_chain.is_empty() and mood.elapsed<.55:return
	var ordinary:=mood.can_share and mood.elapsed>=1.6 and mood.elapsed<=6.
	var neighbour:Buddy
	var nearest:=JOY_RADIUS
	for other in _buddies:
		if other==sender:continue
		var cheerful:=other.trait_id==Temper.Trait.CHEERFUL
		if not (cheerful or ordinary) or not _can_catch(other):continue
		var distance:=_gap(sender,other)
		if cheerful:
			# One independent chance per listener and happy episode. A missed
			# roll cannot be overridden by the ordinary guaranteed spread.
			var key:=other.get_instance_id()
			if distance>=JOY_RADIUS or mood.cheer_attempts.has(key):continue
			mood.cheer_attempts[key]=true
			if _rng.randf()<CHEERFUL_CATCH_CHANCE:
				_infect(sender,other)
		elif distance<nearest:
			nearest=distance
			neighbour=other
	if neighbour!=null:
		mood.can_share=false
		_infect(sender,neighbour)

func _infect(sender:Buddy,other:Buddy) -> void:
	other.mood.set_mode("happy",8.,false)
	other.activity=0
	if not social.enabled:return
	var chain:Array=sender.mood.laugh_chain.duplicate()
	# Instance IDs do not keep a removed pet or the owner of this chain alive.
	if chain.is_empty():chain.append(sender.get_instance_id())
	chain.append(other.get_instance_id())
	other.mood.laugh_chain=chain
	if chain.size()>=3:
		other.vy=maxf(other.vy,116.)
		_burst(other.center,MINT,3)
		if social._until.get("giggles",0.)<=_clock:
			social._until["giggles"]=_clock+35.
			var actors:Array=[]
			for key in chain:
				var pet:=instance_from_id(key)
				if pet in _buddies:actors.append(pet)
			report_encounter("giggles",actors)


func _update_moods(dt:float) -> void:
	# Advance only once per rendered frame. Physics may divide a throw into
	# many steps, which must not multiply a social or animation trigger.
	for b in _buddies:
		var mood:=b.mood
		b.retreat=maxf(0.,b.retreat-dt)
		mood.tick(dt,_quiet)
		if mood.mode!="angry" or _quiet:b.relay_until=0.
		if social.active.has(b): continue
		if b.id==14 and not _quiet:
			b.bless_in-=dt
			if b.bless_in<=0.:
				b.bless_in=_rng.randf_range(12.,21.)
				if _rng.randf()<.44: _bless(b)
		if _quiet or b==_held or b in _actors or mood.mode!="happy":
			continue
		_share_joy(b)
		if b.id in [0,5] or b.laugh_time>=0. or b.prop>=0 or b.reaction>0. or b.celebrating>0. or b.motion>0. or b.fallen>0.:
			continue
		# A pair of unequal, gravity-driven skips rather than a vertical tween.
		mood.skip_time-=dt
		if mood.skip_time<=0. and b.y<=.1 and b.vy==0.:
			b.vy=(120. if mood.skip_twice else 172.)*sqrt(float(FALL_SPEED[b.id]))
			mood.skip_time=3.6+b.phase*.14 if mood.skip_twice else .47
			mood.skip_twice=not mood.skip_twice


func _tick_visit(b:Buddy, dt:float) -> void:
	if b.use_time<=0.: return
	b.use_time=maxf(0.,b.use_time-dt)
	if b.use_time>0.: return
	if b.prop==7:
		# One result for the entire desk, only when the session completes.
		var mode:String=["happy","angry","lazy"][_rng.randi_range(0,2)]
		b.mood.set_mode(mode,-1.,false)
		_share_furniture(b,"",mode,1.,-1.)
	b.prop=-1
	b.prop_slot=-1
	b.target=b.x
	b.goal_y=b.floor_y
	b.wait=.22


func _furniture_mood(b:Buddy) -> void:
	# The desk resolves on departure. All other effects roll once on arrival.
	match b.prop:
		0: b.mood.set_mode("lazy",16.,false)
		1,4,10: b.mood.set_mode("happy",14.,false)
		2:
			if _rng.randf()<.30: b.mood.set_mode("angry",8.,false)
			else: b.mood.set_mode("calm",0.,false)
		3,5,6,8: b.mood.set_mode("calm",0.,false)
		9: b.mood.set_mode("lazy",12.,false)
		11: b.mood.set_mode("happy",12.,false)
	if _quiet or _scene==0: return
	match b.prop:
		0: _share_furniture(b,"","lazy",.40,10.)
		1: _share_furniture(b,"","happy",.40,8.)
		2: _share_furniture(b,"","angry",.25,6.)
		5: _share_furniture(b,"","lazy",.35,8.)
		6: _share_furniture(b,"","happy",.40,8.)
		8: _share_furniture(b,"angry","calm",.35,0.)
		9: _share_furniture(b,"","lazy",.30,12.)
		10: _share_furniture(b,"","happy",.35,10.)
		11: _share_furniture(b,"lazy","calm",.50,0.)


func _share_furniture(b:Buddy, required:String, next:String, chance:float, seconds:float) -> void:
	var index:=_visitor_slot(b)
	if index<0 or index>=_prop_boxes.size(): return
	if chance<1. and _rng.randf()>=chance: return
	var area:=_prop_rect(index)
	var center:=area.get_center()
	for guest in _buddies:
		if guest==b or (not required.is_empty() and guest.mood.mode!=required): continue
		if guest.box.get_center().distance_squared_to(center)>area.size.x*area.size.x: continue
		if guest.mood.mode=="lazy" and next!="lazy": _wake(guest)
		guest.mood.set_mode(next,seconds,false)
		# Give the same mood even to a busy pet, without cancelling a drag,
		# a separate visit, a skit, or a throw in progress.
		if guest==_held or guest in _actors or guest.prop>=0 or guest.motion>0. or guest.fallen>0.: continue
		_stop_idle(guest)
		guest.activity=0
		guest.sleep=false
		guest.target=guest.x
		guest.goal_y=guest.floor_y
		guest.vx=0.
		guest.wait=.35 if next=="angry" else 1.4
		guest.direction=1 if center.x>guest.x else -1
		match b.prop:
			0: guest.activity=5
			1:
				if guest.id in [0,5]: _sync_joy_laugh(guest)
				guest.vy=190.*sqrt(float(FALL_SPEED[guest.id]))
			10:
				guest.activity=4
				guest.wait=seconds


func _say(b: Buddy, zh: String, en: String, duration: float) -> void:
	b.message = en if _english else zh
	b.message_time = duration


func _visit_prop(index: int, actor: Buddy = null) -> void:
	if index < 0 or index >= _prop_boxes.size():
		return
	social.cancel_prop(self,index)
	_pressed_prop = index
	_prop_time = 0.46
	var point := _prop_rect(index).get_center()
	if actor == null:
		var distance := INF
		var fallback:Buddy
		var busy_distance := INF
		for b in _buddies:
			if b.laugh_time >= 0.0 or b==_held or social.hidden.has(b):
				continue
			if _visitor_slot(b) == index:
				actor = b
				break
			var gap:=b.box.get_center().distance_squared_to(point)
			if b.prop>=0:
				if gap<busy_distance:
					fallback=b
					busy_distance=gap
			elif gap < distance:
				actor = b
				distance = gap
		if actor==null: actor=fallback
	if actor == null or actor.laugh_time >= 0.0:
		return
	if _actors.has(actor):
		_end_scene()
	social.cancel(self,actor)
	_walk_to_prop(actor, index)
	_burst(point, MINT, 6)


func _work_x(b: Buddy, index: int) -> float:
	# The CRT ends at x=246 and the keyboard at x=320 in the 448px prop.
	# Keep the worker's left flank at the keyboard, not over the screen.
	var area := _prop_rect(index)
	var x:=area.position.x + area.size.x * 0.578 + b.size.x * 0.47
	if _roam and not playground and _prop_floor(index)>_height-156.:
		x=minf(x,_width-106.-b.size.x*.5)
	return _fit_x(b,x)


func _walk_to_prop(b: Buddy, index: int) -> void:
	_reset_pose(b)
	var area := _prop_boxes[index]
	b.prop = _furniture[index]
	b.prop_slot = index
	b.goal_y = _prop_floor(index)
	# Manual drag gets priority. The previous visitor walks back to its own spot.
	for guest in _buddies:
		if guest != b and _visitor_slot(guest) == index:
			guest.prop = -1
			guest.prop_slot = -1
			guest.use_time = 0.0
			guest.message_time = 0.0
			guest.target = guest.x
			guest.goal_y = guest.floor_y
			guest.wait = 1.7
	var x := area.get_center().x
	if b.prop == 7:
		x = _work_x(b, index)
	b.direction = 1 if x > _right * 0.5 else -1
	if b.prop in [3, 4, 5, 8, 9, 10, 11]:
		x -= b.direction * area.size.x * 0.47
	b.target = _fit_x(b, x)
	b.activity = 0
	b.use_time = 0
	b.wait = 0.0
	b.motion = 0.0
	b.reaction = 0.0
	b.vx = 0.0


func _burst(point: Vector2, color: Color, count: int) -> void:
	if _puffs.size() > 64:
		return
	for k in count:
		var v := Vector2(_rng.randf_range(-100, 100), _rng.randf_range(-148, -40))
		_puffs.append({"p": point, "v": v, "c": color if k % 3 else PAPER,
			"r": _rng.randf_range(2.4, 5.0), "t": _rng.randf_range(0.45, 0.8), "star": k % 3 == 0})


func celebrate(id: int) -> void:
	if not _quiet and nursery_box.has_area():
		_burst(nursery_box.get_center(), MAPLE, 15)
	for i in range(_buddies.size() - 1, -1, -1):
		var b := _buddies[i]
		if b.id != id or b == _held or b.laugh_time >= 0.0:
			continue
		if not _quiet and not _actors.has(b) and b.prop < 0 and b.motion <= 0.0:
			_reset_pose(b)
			# A second print of a known pet is a greeting, not a respawn.
			if b.y <= 0.1 and b.reaction <= 0.0:
				b.vy = 173.0 * sqrt(float(FALL_SPEED[b.id]))
			b.celebrating = 1.8
			b.wait = 1.6
			_say(b, "报到！", "Hello!", 1.8)
		break


func play_story() -> void:
	if _shuffle.is_empty():
		for i in ACTS.size():
			_shuffle.append(i)
		_shuffle.shuffle()
		if _shuffle.back() == last_story:
			_shuffle.reverse()
	replay(int(_shuffle.pop_back()))


func replay(index: int, recorded_cast := false) -> void:
	if index < 0 or index >= ACTS.size() or _buddies.is_empty() or _quiet:
		return
	social.cancel_all(self)
	_end_scene()
	_scene = index
	_age = 0.0
	_captured = false
	# The group jump is a vertical layer over every current activity. No
	# selection radius, line-up, chair eviction or forced turn toward a mark.
	if index == 0:
		for b in _buddies:
			if b == _held: continue
			_actors.append(b)
			_marks.append(b.x)
		return
	# An album stage contains only the original participants, in photo order.
	# Don't choose a new lead or drop someone outside the desktop search radius.
	if recorded_cast:
		_actors.assign(_buddies)
		_mark_actors()
		return
	var available: Array[Buddy] = []
	for b in _buddies:
		if b == _held or b.prop >= 0 or b.use_time > 0.0 or b.motion > 0.0 or b.laugh_time >= 0.0:
			continue
		if b.reaction > 0.0 or b.celebrating > 0.0 or b.y > 5.0:
			continue
		available.append(b)
	if available.is_empty():
		# Retry this exact skit after the current interaction finishes.
		return
	var lead := available[_rng.randi_range(0, available.size() - 1)]
	var count := 1 if index in [1, 7, 8, 9, 14] else (2 if index in [6, 10, 16, 18] else 3)
	available.sort_custom(func(a: Buddy, b: Buddy) -> bool: return absf(a.x - lead.x) < absf(b.x - lead.x))
	for b in available:
		if _actors.size() >= count or absf(b.x - lead.x) > 312.0:
			break
		_actors.append(b)
	_actors.sort_custom(func(a: Buddy, b: Buddy) -> bool: return a.x < b.x)
	_mark_actors()


func _mark_actors() -> void:
	for i in _actors.size():
		var b := _actors[i]
		b.activity = 0
		b.message_time = 0.0
		b.target = b.x
		_marks.append(b.x)
		if _actors.size() > 1:
			b.direction = 1 if i == 0 else -1


func _end_scene() -> void:
	for b in _actors:
		if _scene==0:
			if b==_actors[0]:b.message_time=0
			continue
		# Catch an interrupted jump at the actual displayed height.
		var float_height := 14.0 + 8.0 * sin((_clock + b.phase) * 2.4) if b.id in [12, 14, 15] and not _quiet else 0.0
		b.y = maxf(b.y, b.above - float_height)
		b.angle = wrapf(b.lean - b.roll, -PI, PI)
		b.target = _fit_x(b, b.x)
		b.wait = _rng.randf_range(0.9, 3.2)
		if b.motion<=0.:b.vx=0.
		b.message_time = 0
	_actors.clear()
	_marks.clear()
	_scene = -1
	_next_story = _rng.randf_range(57.0, 112.0)


func _advance_scene(dt: float) -> void:
	if _scene == -1:
		if not social.events.is_empty():return
		if not _quiet and _held == null and not _buddies.is_empty():
			_next_story -= dt
			if _next_story <= 0.0:
				play_story()
		return
	if _actors.is_empty():
		if _quiet or _buddies.is_empty():
			_end_scene()
			return
		_age -= dt
		if _age <= 0.0:
			replay(_scene)
			_age = -0.3 if _actors.is_empty() else 0.0
		return
	var before := _age
	_age += dt
	if before < 1.12 and _age >= 1.12:
		_actors[0].message = ACTS[_scene][3 if _english else 2]
		_actors[0].message_time = 2.45
	if before < 2.0 and _age >= 2.0:
		if _scene in [0, 3, 5, 7, 8, 12, 14, 17, 18]:
			for b in _actors:
				_burst(b.center, CORAL if _scene == 18 else MAPLE, 7)
	if _age > 5.2:
		_end_scene()


# The headless display reports a minimized dummy window even during a simulation.
static func minimized(window:Window) -> bool:
	return window.mode==Window.MODE_MINIMIZED and DisplayServer.get_name()!="headless"

func _process(delta: float) -> void:
	if not _ready_for_stage or not is_visible_in_tree() or not get_window().visible or minimized(get_window()):
		return
	var dt := minf(delta, 0.08)
	_clock += dt
	_update_moods(dt)
	var mouse := get_local_mouse_position()
	_poll_prop_drag(mouse)
	social.hand.pointer_step(self,mouse,dt)
	if _held != null and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Time.get_ticks_msec() - _last_move_ms > 160:
		_release(mouse)
	# Local motion events can stop while the cursor is over the desktop.
	_hover = null if get_window().get_flag(Window.FLAG_MOUSE_PASSTHROUGH) else _actor_at(mouse)
	_prop_time = maxf(0, _prop_time - dt)
	_advance_scene(dt)
	var steps:=_contact_steps(dt)
	for step in steps:
		_simulate(dt/steps,minf(delta,0.25)/steps)
	var voice_active:=_voice_owner!=null and _voice_owner.laugh_time>=0 and _voice_owner.laugh_time<=LAUGH_TURN/LAUGH_FPS
	if not voice_active or silent or _quiet:
		if _laugh_voice.playing: _laugh_voice.stop()
		_voice_owner = null
	for i in range(_puffs.size() - 1, -1, -1):
		var v := _puffs[i]
		v.t -= dt
		if v.t <= 0.0:
			_puffs.remove_at(i)
		else:
			v.v.y += 238.0 * dt
			v.p += v.v * dt
	queue_redraw()
	if _scene != -1 and _age >= 2.51 and not _captured:
		_captured = true
		last_story = _scene
		var cast_ids: Array = []
		for b in _actors:
			cast_ids.append(b.id)
		story.emit(_say_line(ACTS[_scene]), cast_ids)


func _contact_steps(dt:float)->int:
	# Subdivide a throw (including spin) before crossing even a small neighbour.
	# An ordinary resting desk needs just one pass per rendered frame.
	if _quiet or _buddies.size()<2: return 1
	var speed:=0.0
	var leap_speed:=0.
	# Don't make every full-sized pet run tiny substeps just
	# because one is bouncing. Still sample at least four times per body.
	var crowded:=_roam and _buddies.size()>MAX_CAST
	var stride:=7. if crowded else 4.
	for b in _buddies:
		if b==_held: continue
		if b.id==16 and b.idle_age>=0.:
			# Include the first accelerating frame, even while the previous
			# speed still reads zero. Do not skip a pet on landing.
			leap_speed=maxf(leap_speed,_leap_step_speed(b,dt))
		else:
			var velocity:=Vector2(b.vx,b.vy)
			if _roam:velocity.y=absf(b.vy)+maxf(absf(b.pace_y),absf(b.drift_y))
			speed=maxf(speed,velocity.length()+0.5*b.size.length()*absf(b.spin))
		stride=minf(stride,maxf(1.0,(.25 if crowded else .18)*minf(b.size.x,b.size.y)))
	var leap_steps:=clampi(ceili(leap_speed*dt/stride),1,12)
	return maxi(leap_steps,clampi(ceili(speed*dt/stride),1,64))


func _cat_view(age:float) -> int:
	# Tuck the paws just before turning. The second half of each revolution
	# reuses the side views in reverse order, mirrored about the body axis.
	var u:=(age-CAT_LAUNCH)/CAT_SPIN
	if u<-.035 or u>1.035: return -1
	u=clampf(u,0.,1.)
	var phase:=u-.04*sin(TAU*u)
	return roundi(phase*8.*10.)%10


func _phone_glance_age(b:Buddy) -> float:
	# The sprite and movement share the moment the frog looks up.
	return b.idle_age-(b.idle_span-PHONE_FINISH)


func _start_idle(b:Buddy) -> bool:
	if b.fallen>0. or b.topple: return false
	if _quiet or _scene!=-1 or b==_held or b.mood.mode!="calm": return false
	if b.prop>=0 or b.use_time>0. or b.laugh_time>=0. or b.motion>0.: return false
	if b.y>.25 or absf(b.vy)>.5 or b.reaction>0. or b.celebrating>0.: return false
	if absf(b.target-b.x)>1. or absf(b.vx)>1. or (_roam and absf(b.goal_y-b.floor_y)>1.): return false
	for other in _buddies:
		if other.idle_age>=0.: return false
	var span:=0.
	if b.id==16 and social.enabled and social._until.get("catch",0.)<=_clock:
		for whale in _buddies:
			if whale.id==18 and whale.mood.mode=="happy" and _gap(whale,b)<510. and whale.motion<=0. and social._eligible(self,whale,true):
				if social.begin(self,"catch",[whale,b],false):return true
	match b.id:
		0: span=PHONE_RAISE+_rng.randf_range(2.,7.)+PHONE_FINISH
		1: span=2.7
		11:
			if _poses.has("cat_turn"): span=CAT_LAUNCH+CAT_SPIN+CAT_SETTLE
		2,6,16: span=_start_trick(b)
	if span<=0.: return false
	b.idle_span=span
	b.next_idle=_clock+_rng.randf_range(15.,29.)
	b.idle_age=0.
	b.previous_x=b.x
	b.target=b.x
	b.vx=0.
	b.vy=0.
	b.angle=0.
	b.spin=0.
	b.roll=0.
	b.activity=0
	b.message_time=0.
	return true


func _stop_idle(b:Buddy) -> void:
	if b.idle_age<0.: return
	if b.id in [2,6,16]: _stop_trick(b)
	if b.id==11 and b.idle_age<b.idle_span and _scene!=0:
		# Preserve the airborne centre when unfolding into the normal sprite.
		# Drag offsets and the next gravity step then start at the visible cat.
		b.y=maxf(0.,b.above-(b.size.y-_art_size(b).y)*.5)
	b.idle_age=-1.
	b.idle_span=0.
	b.wait=maxf(b.wait,2.)


func _reset_pose(b:Buddy) -> void:
	_stop_idle(b)
	b.nap_after_crawl=false
	b.topple=false
	b.fallen=0.


func _simulate(dt:float, laugh_delta:float) -> void:
	social.tick(self,dt)
	for b in _buddies:
		if b in _actors or _scene==0 or b==_held or _quiet:
			_reset_pose(b)
		elif b.mood.mode!="calm" or b.prop>=0 or b.celebrating>0.:
			_stop_idle(b)
		if b.id in [7,17]:
			# Damped spring. Contact adds velocity, never a sudden resize.
			b.squeeze_speed-=(32.*b.squeeze+8.*b.squeeze_speed)*dt
			b.squeeze=clampf(b.squeeze+b.squeeze_speed*dt,-.105,.28)
		_update_focus(b,dt)
		if _scene==0 and b!=_held and not b in _actors:
			_actors.append(b)
			_marks.append(b.x)
		if b.id in [0,5] and not social.active.has(b):_sync_joy_laugh(b)
		if b.laugh_time>=0:
			if not b.joy_laugh:b.laugh_time+=laugh_delta
			if b.joy_laugh or (b.laugh_time<(PUP_DURATION if b.id==5 else LAUGH_DURATION) and b.id in [0,5]):
				if b.joy_laugh and b.use_time>0.:
					_tick_visit(b,dt)
				if b!=_held:_live(b,dt)
				_laugh_pose(b)
				_group_jump(b,dt)
				continue
			_end_laugh(b)
		if b!=_held:
			if b.idle_age>=0.:
				b.previous_x=b.x
				b.idle_age=minf(b.idle_age+dt,b.idle_span)
				b.impact_cooldown=maxf(0.,b.impact_cooldown-dt)
				b.landing=maxf(0.,b.landing-5.2*dt)
				if b.id in [2,6,16]: _advance_trick(b,dt)
				if b.idle_age>=b.idle_span: _stop_idle(b)
			else:
				_live(b,dt)
		elif _dragging:
			b.angle=move_toward(b.angle,0,dt*1.45)
		_pose(b)
		_group_jump(b,dt)
	_resolve_contacts(dt)
	if not _collision_cast.is_empty():
		social.begin(self,"pileup",_collision_cast,false)
		_collision_cast=[]
	if _roam and dock_block.has_area() and dock_block.end.x>=_width-20. and dock_block.end.y>=_height-25.:
		for b in _buddies:
			if b!=_held and b.use_time<=0.:_avoid_dock(b)


func _avoid_dock(b:Buddy) -> void:
	# Reserve just the toolbar, not a full-height invisible wall. Visitors
	# can slide along it towards an item above or to the left of the dock.
	var left:=dock_block.position.x-b.size.x*.5-5.
	var top:=dock_block.position.y-5.
	if b.prop<0 and b.target>left and b.goal_y>top:
		if b.target-left<b.goal_y-top:b.target=left
		else:b.goal_y=top
	if b.x<=left or b.floor_y<=top:return
	if b.x-left<b.floor_y-top:
		_shift_body(b,left-b.x)
		b.vx=minf(b.vx,0.)
	else:
		_shift_depth(b,top-b.floor_y)
		b.drift_y=minf(b.drift_y,0.)


func _group_jump(b:Buddy, dt:float):
	var lift:=0.0
	if _scene==0 and b!=_held:
		# Four synchronous ballistic hops. One clock for everyone, even a
		# desk visitor, an airborne mascot or a frog watching a video.
		var phase:=(_age-1.11)/0.94
		if phase>=0.0 and phase<4.0:
			var q:=fposmod(phase,1.0)
			lift=42.0*4.0*q*(1.0-q)
	b.jump_offset=minf(maxf(0.0,b.box.position.y-2.0),move_toward(b.jump_offset,lift,dt*215.0))
	b.center.y-=b.jump_offset
	b.box.position.y-=b.jump_offset
	if b.jump_offset>0 and _seat_index(b)>=0:
		var tex:Texture2D=_tex[b.id]
		b.box.size.y=minf(b.box.size.y+b.jump_offset,b.box.size.x*float(tex.get_height())/tex.get_width())
		b.center=b.box.get_center()
	if b.jump_offset>0: _alpha_pose(b)


func _sync_joy_laugh(b:Buddy) -> void:
	# The mood clock advances once per frame, independent of physics substeps.
	# Enter here for all sources of happiness, including contagion and furniture.
	if b.mood.mode!="happy":b.laugh_offset=0.
	if b.mood.mode!="happy" or _quiet or (_dragging and _held==b):
		if b.joy_laugh or (_quiet and b.laugh_time>=0.):_end_laugh(b)
		return
	if not b.joy_laugh:
		if b.motion>0. or (b.prop>=0 and b.use_time<=0.) or (b in _actors and _scene!=0):return
		if b.laugh_time>=0.:
			# A later tap can change the mood halfway through the click animation.
			# Continue from that frame, without rewinding audio or the mood clock.
			b.laugh_offset=b.laugh_time
			if b.id==5 and b.laugh_offset>=PUP_SETTLE+PUP_LOOP:
				b.laugh_offset-=PUP_DURATION
		else:_begin_laugh(b)
		b.joy_laugh=true
	var elapsed:=b.mood.elapsed+b.laugh_offset
	var left:=b.mood.remaining
	if b.id==0:
		# Complete each full forward/reverse cycle before shortening the
		# last one. A cheerful frog ends upright without holding a still frame.
		var phase:=fposmod(elapsed,LAUGH_DURATION)
		b.laugh_time=phase if phase+left>=LAUGH_DURATION-.00001 or phase<=left else maxf(0.,LAUGH_DURATION-left)
	elif elapsed<0.:b.laugh_time=PUP_DURATION+elapsed
	elif left<=PUP_RISE:b.laugh_time=PUP_DURATION-left
	elif elapsed<PUP_SETTLE:b.laugh_time=elapsed
	else:b.laugh_time=PUP_SETTLE+fposmod(elapsed-PUP_SETTLE,PUP_LOOP)

func _begin_laugh(b: Buddy, by_tap:=false):
	b.laugh_time=0
	b.motion=0
	b.vx=0
	b.vy=0
	b.drift_y=0.
	b.pace_y=0.
	b.goal_y=b.floor_y
	b.spin=0
	b.roll=0
	b.angle=0
	b.reaction=0
	b.activity=0
	b.celebrating=0
	b.message_time=0
	b.icon=""
	b.flip=b.direction==1
	b.target=b.x
	if b.id==0 and (by_tap or b.mood.elapsed<.15) and not silent and not _quiet and not _laugh_voice.playing and DisplayServer.get_name()!="headless":
		_voice_owner=b
		_laugh_voice.play()

func _end_laugh(b: Buddy):
	b.laugh_time=-1
	b.joy_laugh=false
	b.wait=1.5
	b.above=0
	b.target=b.x
	if _voice_owner==b:
		_laugh_voice.stop()
		_voice_owner=null

static func _laugh_frame(seconds:float) -> int:
	# One shared timeline for the body, contact shadow and boundary adjustment.
	var tick:=clampi(floori(seconds*LAUGH_FPS+0.00001),0,2*LAUGH_TURN)
	return LAUGH_TURN-absi(tick-LAUGH_TURN)

static func _pup_frame(seconds:float) -> int:
	if seconds<PUP_SETTLE or seconds>=PUP_SETTLE+PUP_LOOP:return -1
	var cs:=mini(PUP_LOOP_CS-1,floori((seconds-PUP_SETTLE)*100.*PUP_SPEED+.00001))
	if cs>=PUP_CLIP_CS:
		cs=PUP_TIMES[-1]-1-(cs-PUP_CLIP_CS)
	return PUP_TIMES.bsearch(cs,false)-1

static func _pup_uv(n:int) -> Rect2:
	return Rect2((n%7)*204+2,(n/7)*198+2,200,194)

func _pup_pose(b:Buddy) -> void:
	# Duck into the sitting pose, then rise on the same foot line. Keep the
	# original spacing and timing between all 28 frames of the supplied GIF.
	var t:=b.laugh_time
	var seated:=_pup_frame(t)>=0
	b.flip=b.direction==1 if seated else b.direction==-1
	var size:=b.size
	if seated:
		var scale_px:=b.size.y/188.
		size=Vector2(200,194)*scale_px
	else:
		var crouch:=smoothstep(0.,PUP_SETTLE,t)*(1.-smoothstep(PUP_SETTLE+PUP_LOOP,PUP_DURATION,t))
		size.y*=1.-.15*crouch
	b.center=Vector2(clampf(b.x,size.x*.5,_right-size.x*.5),_floor_y(b)-b.y+(size.y*2./194. if seated else 0.))
	b.box=Rect2(b.center-Vector2(size.x*.5,size.y),size)
	_alpha_pose(b)

func _laugh_pose(b: Buddy):
	var h:=b.size.y
	if b.use_time>0. and b.prop==1 and 1 in _furniture:
		b.y=_prop_boxes[_visitor_slot(b)].size.x*(136./448.)+absf(sin(b.use_time*4.))*31.
	if b.id==5:
		_pup_pose(b)
		return
	var w:=h*0.86
	var center_x:=clampf(b.x, w*0.5+1, _right-w*0.5-1)
	var f:=smoothstep(0.0,0.55,_laugh_frame(b.laugh_time)/LAUGH_FPS)
	b.center=Vector2(lerpf(b.x,center_x,f),_floor_y(b)-b.y)
	b.box=Rect2(b.center-Vector2(w*0.5,h*1.05),Vector2(w,h*1.08))
	_alpha_pose(b)

func _laugh_uv(n:int)->Rect2:
	return Rect2(Vector2(164*(n%12)+2,222*((n%144)/12)+2),Vector2(160,218))

func _laugh_unit(b:Buddy,n:int)->float:
	return b.size.y/lerpf(186.0,183.0,smoothstep(0.0,12.0,n))

func _draw_laugh(b: Buddy):
	if b.id==5:
		var frame:=_pup_frame(b.laugh_time)
		draw_set_transform(b.box.get_center(),0,Vector2(-1,1) if b.flip else Vector2.ONE)
		var r:=Rect2(-b.box.size*.5,b.box.size)
		if frame>=0:draw_texture_rect_region(PUP_LAUGH,r,_pup_uv(frame),_mood_ink(b))
		else:draw_texture_rect(_tex[5],r,false,_mood_ink(b))
		draw_set_transform(Vector2.ZERO)
		return
	var n:=_laugh_frame(b.laugh_time)
	var uv:=_laugh_uv(n)
	var unit:=_laugh_unit(b,n)
	var foot:=b.center
	draw_set_transform(foot,0,Vector2(-1,1) if b.flip else Vector2.ONE)
	var ink:=_mood_ink(b)
	draw_texture_rect_region(LAUGH_PAGES[n/144],Rect2(Vector2(-80,-204)*unit,uv.size*unit),uv,ink)
	if n<10:
		# The still has slightly softer lighting. Ease it in at the shared pose.
		ink.a=1.0-smoothstep(0.0,10.0,n)
		draw_texture_rect(_tex[0], Rect2(Vector2(-b.size.x*0.5,-b.size.y),b.size),false,ink)
	draw_set_transform(Vector2.ZERO)

func _collision_response(b: Buddy, velocity: float, outward: int, speed: float, lively: bool) -> void:
	if _roam:
		b.goal_y=b.floor_y
		b.drift_y=0.
		b.pace_y=0.
	if b.inverse_mass <= 0.0:
		return
	b.nap_after_crawl=false
	if lively:b.fallen=0.
	if b.prop>=0 and b.use_time<=0: b.prop=-1
	b.target = b.x
	b.activity = 0
	b.vx = clampf(velocity, -345.0, 345.0)
	if not lively:
		b.motion = 0.16 if absf(b.vx) > 4.0 else 0.0
		b.wait = maxf(b.wait, 0.8)
		return
	# A little active kick is mixed into low-speed elastic impacts. A heavy
	# pet barely hops while a thrown egg makes a much bigger arc.
	var kick := (16.0 + minf(speed, 300.0) * 0.08) * clampf(b.inverse_mass, 0.72, 1.33)
	if b.vx * outward < kick:
		b.vx = kick * outward
	var spring := (105.0 + minf(speed, 500.0) * 0.20) * sqrt(float(FALL_SPEED[b.id]))
	if b.id in [7,17]:
		b.squeeze_speed=maxf(b.squeeze_speed,1.65+minf(speed*.008,1.45))
		spring*=.40
		b.vx*=.62
	if b.id==1 and speed>32.:
		b.topple=true
	b.vy = maxf(b.vy, spring * clampf(b.inverse_mass, 0.78, 1.25))
	b.spin = outward * (3.4 if b.id in [2, 6, 16] else (1.65 if b.topple else 0.68))
	b.motion = 0.34 + minf(speed * 0.0007, 0.23)
	b.wait = _rng.randf_range(1.3, 3.1)
	b.impact_cooldown = 0.60
	b.impact_count += 1

func _angry_hit(target:Buddy, outward:int, speed:float) -> void:
	if target.inverse_mass<=0.: return
	var strength:=clampf(target.inverse_mass,.76,1.24)
	target.vx=outward*minf(440.,absf(target.vx)*1.35+56.*strength)
	target.vy=maxf(target.vy, minf(295.,176.+speed*.32)*sqrt(float(FALL_SPEED[target.id]))*strength)
	target.spin*=1.55
	target.motion=maxf(.54,target.motion)
	target.hard_landing=true

func _hit_flash(point:Vector2) -> void:
	if _puffs.size()>55:return
	for i in 9:
		var ray:=Vector2.from_angle(TAU*i/9.+.12)
		_puffs.append({"p":point+ray*3.,"v":ray*(140. if i%2==0 else 92.)-Vector2(0,25),
			"c":PAPER if i%2==0 else CORAL,"r":5.8,"t":.30,"star":true})


func _alpha_contact(a:Buddy,b:Buddy,cutoff:=INF,vertical:=false)->Vector3:
	# Positive X is the horizontal distance to separate the two touching
	# opaque runs. Y/Z mark a real contact pixel for the impact sparks.
	if not a.collider.intersects(b.collider) or a.alpha==null or b.alpha==null:
		return Vector3.ZERO
	var ca:=a.collider
	var cb:=b.collider
	var ta:=a.to_pixel
	var tb:=b.to_pixel
	if vertical:
		# The same opaque-run test works along screen Y by swapping scan axes.
		ca=Rect2(Vector2(ca.position.y,ca.position.x),Vector2(ca.size.y,ca.size.x))
		cb=Rect2(Vector2(cb.position.y,cb.position.x),Vector2(cb.size.y,cb.size.x))
		ta=Transform2D(ta.y,ta.x,ta.origin)
		tb=Transform2D(tb.y,tb.x,tb.origin)
	var area:=ca.intersection(cb)
	var x0:=ceili(area.position.x-0.5)
	var x1:=ceili(area.end.x-0.5)
	if x1<=x0: return Vector3.ZERO
	var result:=Vector3.ZERO
	var ma:=a.alpha
	var mb:=b.alpha
	var ra:=a.pixel_region
	var rb:=b.pixel_region
	var outer_a:=ceili(ca.end.x-0.5)
	var outer_b:=ceili(cb.position.x-0.5)
	for y in range(ceili(area.position.y-0.5),ceili(area.end.y-0.5)):
		var origin:=Vector2(x0+0.5,y+0.5)
		var pa:=ta*origin
		var pb:=tb*origin
		var x:=x0
		while x<x1:
			if ra.has_point(pa) and ma.get_bit(floori(pa.x),floori(pa.y)) and rb.has_point(pb) and mb.get_bit(floori(pb.x),floori(pb.y)):
				# Search only the two contacting runs. Empty holes and separate
				# limbs are not joined across the transparent part of a row.
				var start:=x
				var sample:=pb-tb.x
				while start>outer_b and rb.has_point(sample) and mb.get_bit(floori(sample.x),floori(sample.y)):
					start-=1
					sample-=tb.x
				var hit_x:=x
				x+=1
				pa+=ta.x
				while x<outer_a and ra.has_point(pa) and ma.get_bit(floori(pa.x),floori(pa.y)):
					x+=1
					pa+=ta.x
				if x-start>result.x:
					result=Vector3(x-start,hit_x+0.5,y+0.5)
					if x-start>=outer_a-outer_b or result.x>=cutoff: return result
				pb=tb*Vector2(x+0.5,y+0.5)
			else:
				x+=1
				pa+=ta.x
				pb+=tb.x
	return result


func _shift_body(b:Buddy,dx:float)->void:
	if absf(dx)<0.00001: return
	if b.motion>0.0 or absf(b.target-b.x)<1.0: b.target=b.x+dx
	var actor:=_actors.find(b)
	if actor>=0:_marks[actor]+=dx
	b.x+=dx
	b.center.x+=dx
	b.box.position.x+=dx
	b.collider.position.x+=dx
	b.to_pixel.origin-=b.to_pixel.x*dx


func _shift_depth(b:Buddy,dy:float)->void:
	if absf(dy)<.00001:return
	if b.motion>0. or absf(b.goal_y-b.floor_y)<1.:b.goal_y=b.floor_y+dy
	b.floor_y+=dy
	b.center.y+=dy
	b.box.position.y+=dy
	b.collider.position.y+=dy
	b.to_pixel.origin-=b.to_pixel.y*dy

func _resolve_depth(a:Buddy,b:Buddy,sideways:float)->bool:
	# A head-on encounter from above should not displace both pets sideways.
	if a.inverse_mass+b.inverse_mass<=0.:return false
	var first:=a if a.collider.get_center().y<b.collider.get_center().y else b
	var last:=b if first==a else a
	# A glancing pixel on a turning wing or paw can be shallower in X even
	# during a straight vertical charge. Use the full contact depth in that case.
	var rush:=(first.mood.mode=="angry" or last.mood.mode=="angry") and first.pace_y-last.pace_y>maxf(10.,2.*absf(first.vx-last.vx))
	var contact:=_alpha_contact(first,last,INF if rush else sideways,true)
	if contact.x<=0. or (contact.x>sideways and not rush):return false
	if contact.x==sideways and first.pace_y-last.pace_y<=absf(first.vx-last.vx):return false
	var up:=maxf(0.,first.floor_y-_top_edge(first)) if first.inverse_mass>0. else 0.
	var down:=maxf(0.,_ground-last.floor_y) if last.inverse_mass>0. else 0.
	if up+down<contact.x:return false
	var total:=first.inverse_mass+last.inverse_mass
	var shift:=minf(up,maxf(contact.x-down,contact.x*first.inverse_mass/total))
	var closing:=first.pace_y-last.pace_y
	if closing>.01:
		var lively:=closing>=11. and (first.impact_cooldown<=0. or last.impact_cooldown<=0.)
		var impulse:=(1.74 if lively else 1.08)*closing/total
		var va:=first.pace_y-impulse*first.inverse_mass
		var vb:=last.pace_y+impulse*last.inverse_mass
		var hit_a:=lively and first.mood.mode=="angry" and first.pace_y>10. and first.impact_cooldown<=0.
		var hit_b:=lively and last.mood.mode=="angry" and last.pace_y< -10. and last.impact_cooldown<=0.
		for pet in [first,last]:
			if pet.inverse_mass<=0.:continue
			var direction:=-1 if pet==first else 1
			var sideways_speed:float=pet.vx
			_collision_response(pet,pet.vx,direction,closing,lively)
			if hit_a or hit_b:pet.vx=sideways_speed*.4
			pet.drift_y=clampf(va if pet==first else vb,-345.,345.)
			pet.motion=maxf(pet.motion,.18)
		if lively:
			_share_anger(first,last)
			_share_anger(last,first)
			if hit_a or hit_b:
				if hit_a:_consider_pileup(first,last)
				if hit_b:_consider_pileup(last,first)
				if hit_a:last.drift_y=minf(440.,absf(last.drift_y)*1.35+56.)
				if hit_b:first.drift_y=-minf(440.,absf(first.drift_y)*1.35+56.)
				_hit_flash(Vector2(contact.z,contact.y))
			else:_burst(Vector2(contact.z,contact.y),MAPLE,4)
	_shift_depth(first,-shift)
	_shift_depth(last,contact.x-shift)
	return true

func _finish_crossings(b:Buddy) -> void:
	# On leaving a pass-through animation, check the full body once.
	# Then forget each passer as soon as the two silhouettes are clear.
	var previous:Variant=_crossings[b]
	var remaining:Array[Buddy]=[]
	for other in (_buddies if previous==null else previous):
		if other==b or other==_held or other not in _buddies: continue
		if _alpha_contact(b,other,1.).x>0.: remaining.append(other)
	if remaining.is_empty(): _crossings.erase(b)
	else: _crossings[b]=remaining


func _in_show(b:Buddy) -> bool:
	return social.active.has(b) or b in _actors

func _passing(a:Buddy,b:Buddy) -> bool:
	if _in_show(a) or _in_show(b):return true
	return (a in _crossings and _crossings[a]!=null and b in _crossings[a]) or (b in _crossings and _crossings[b]!=null and a in _crossings[b])


func _contact_moods(a:Buddy,b:Buddy,contacts:Dictionary) -> void:
	if a.id==19 or b.id==19 or a.trait_id in [Temper.Trait.NORMAL,Temper.Trait.HOTHEADED] or b.trait_id in [Temper.Trait.NORMAL,Temper.Trait.HOTHEADED]:
		# Stable even when the two bodies trade places or share a species.
		var x:=a.get_instance_id()
		var y:=b.get_instance_id()
		var key:=[mini(x,y),maxi(x,y)]
		var first:=not contacts.has(key) and not _hot_contacts.has(key)
		contacts[key]=true
		if first:
			for pet:Buddy in [a,b]:
				if pet.id==19 and pet.retreat<=0.:pet.retreat=1.05
				if pet.mood.mode not in ["calm","happy"]:continue
				var hot:=pet.trait_id==Temper.Trait.HOTHEADED
				if not hot and pet.trait_id!=Temper.Trait.NORMAL:continue
				if _rng.randf()<(HOTHEAD_BUMP_CHANCE if hot else NORMAL_BUMP_CHANCE):
					if pet.laugh_time>=0.: _end_laugh(pet)
					pet.mood.set_mode("angry",HOTHEAD_ANGER_SECONDS if hot else -1.,false)
					pet.activity=0
					pet.wait=.30
	# A relay begins with an actual grumpy wake-up. Only contact with
	# another sleeper passes the baton. It is never a timed area effect.
	if _is_runner(a) and b.mood.mode=="lazy":
		_relay_touch(a,b)
	elif _is_runner(b) and a.mood.mode=="lazy":
		_relay_touch(b,a)
	else:
		_wake(a,true)
		_wake(b,true)

func _is_runner(b:Buddy) -> bool:
	return social.enabled and b.relay_until>_clock and b.mood.mode=="angry" and b.prop<0 and not social.active.has(b)

func _relay_touch(sender:Buddy,other:Buddy) -> void:
	sender.relay_until=0.
	# The previous runner calms down on hand-off instead of overtaking
	# a smaller, slower companion and waking the next sleeper itself.
	sender.mood.set_mode("calm",0.,false)
	sender.wait=1.6
	_wake(other)
	other.mood.set_mode("angry",HOTHEAD_ANGER_SECONDS if other.trait_id==Temper.Trait.HOTHEADED else -1.,false)
	other.relay_hops=sender.relay_hops+1
	other.relay_until=_clock+5.5 if other.relay_hops<6 else 0.
	_burst(other.center,CORAL,5)
	if social._until.get("relay",0.)<=_clock:
		social._until["relay"]=_clock+35.
		report_encounter("relay",[sender,other])

func _sleeper(b:Buddy) -> Buddy:
	var target:Buddy
	var best:=INF
	for other in _buddies:
		if other.mood.mode!="lazy" or other==_held or other.prop>=0 or other in _actors or social.active.has(other):continue
		var gap:=_gap(b,other)
		if gap<best:
			target=other
			best=gap
	return target


var _collision_cast:Array=[]

func _consider_pileup(sender:Buddy,target:Buddy) -> void:
	# Finish the contact solver before a new animation takes control of velocity.
	if _roam and social.enabled and target.trait_id==Temper.Trait.HOTHEADED and _collision_cast.is_empty():
		_collision_cast=social.Spectacle.chase(self,sender,target)

func _resolve_contacts(dt:float)->void:
	if dt<=0:return
	if _quiet or _buddies.size()<2:
		_hot_contacts.clear()
		return
	var contacts:={}
	var bodies:Array[Buddy]=[]
	for b in _buddies:
		if b==_held:
			_crossings.erase(b)
			continue
		# Choreography owns the entire body, including launches and reveals.
		# Scripted impacts can still measure contact via _alpha_contact.
		if b.use_time>0. or _in_show(b) or social.hidden.has(b):
			_crossings[b]=null
			continue
		if b in _crossings: _finish_crossings(b)
		# Other animations change the pixel mask, never the mass of a free body.
		var mass:=clampf(0.52+b.size.x*b.size.y/11500.0+(float(FALL_SPEED[b.id])-1.0)*0.52,0.43,1.62)
		b.inverse_mass=1.0/mass
		bodies.append(b)
	bodies.sort_custom(func(a:Buddy,b:Buddy)->bool:
		if a.previous_x!=b.previous_x: return a.previous_x<b.previous_x
		if a.vx!=b.vx: return a.vx>b.vx
		return a.get_instance_id()<b.get_instance_id())
	# No reserved landing slots. An airborne actor can pass over a shorter
	# neighbour and still touch a third actor. Revisit only moved pairs.
	# Bodies are ordered by previous X. On the first pass we can stop once
	# even the widest leftward reach is out of range. Any later correction
	# is revisited using the moved set below.
	var max_reach:=0.
	for body in bodies:max_reach=maxf(max_reach,body.previous_x-body.collider.position.x)
	var moved:=0
	# Leave room for a correction to travel down a packed row and back
	# from the edge. Unobstructed rows still stop after the first pass.
	for iteration in maxi(8, bodies.size()*2):
		var changed:=0
		# A returning pet can compress a full row. After three ordinary
		# passes, sweep the remaining pressure to either end of the row.
		var sweep:=not _roam and iteration>=3 and iteration<7
		var reverse:=sweep and iteration%2==0
		for row in bodies.size()-1:
			var i:int=bodies.size()-2-row if reverse else row
			for j in range(i+1,bodies.size()):
				if iteration==0 and bodies[j].previous_x>bodies[i].collider.end.x+max_reach:break
				var pair:=(1<<i)|(1<<j)
				if iteration>0 and (moved&pair)==0: continue
				var a:=bodies[i]
				var b:=bodies[j]
				if not a.collider.intersects(b.collider): continue
				if _passing(a,b): continue
				var contact:=_alpha_contact(a,b)
				if contact.x<=0: continue
				_contact_moods(a,b,contacts)
				for soft in [a,b]:
					# Gentle placement has no incoming velocity. Let the soft
					# surface yield once without repeatedly pumping the spring.
					if soft.id in [7,17] and soft.impact_cooldown<=0. and soft.squeeze<.01 and absf(soft.squeeze_speed)<.08:
						soft.squeeze_speed=1.18
				var leap:bool=(a.id==16 and a.idle_age>=0.) or (b.id==16 and b.idle_age>=0.)
				if a.idle_age>=0.: _stop_idle(a)
				if b.idle_age>=0.: _stop_idle(b)
				var total:=a.inverse_mass+b.inverse_mass
				# Inside a cutout the nearest surface may face the other way.
				# Try the shorter escape first. If still touching after two passes,
				# separate in the original order so adjacent opaque runs cannot
				# make the same pair oscillate between two blocked positions.
				if contact.x>1 and iteration<2:
					var back:=_alpha_contact(b,a,contact.x)
					if back.x>0 and back.x<contact.x:
						contact=back
						a=bodies[j]
						b=bodies[i]
				if _roam and _resolve_depth(a,b,contact.x):
					changed|=pair
					continue
				var closing:=a.vx-b.vx
				if (leap or a.motion>0.70 or b.motion>0.70) and (a.y-b.y)*(a.vy-b.vy)<0:
					closing=maxf(closing,65.0+minf(absf(a.vy-b.vy),360.0)*0.44)
				if closing>0.01:
					var ready:=a.impact_cooldown<=0.0 or b.impact_cooldown<=0.0
					var lively:=ready and closing>=11.0
					# Capture who actually charged before rebound or mood transmission.
					var rush_a:=lively and a.mood.mode=="angry" and a.vx>10. and a.impact_cooldown<=0.
					var rush_b:=lively and b.mood.mode=="angry" and b.vx< -10. and b.impact_cooldown<=0.
					var impulse:=(1.74 if lively else 1.08)*closing/total
					_collision_response(a,a.vx-impulse*a.inverse_mass,-1,closing,lively)
					_collision_response(b,b.vx+impulse*b.inverse_mass,1,closing,lively)
					if lively:
						_share_anger(a,b)
						_share_anger(b,a)
						if rush_a or rush_b:
							if rush_a:_consider_pileup(a,b)
							if rush_b:_consider_pileup(b,a)
							if rush_a:_angry_hit(b,1,closing)
							if rush_b:_angry_hit(a,-1,closing)
							_hit_flash(Vector2(contact.y,contact.z))
						else:
							var start:=_puffs.size()
							_burst(Vector2(contact.y,contact.z),MAPLE if closing<175 else MINT,4 if closing<175 else 7)
							for n in range(start,mini(_puffs.size(),start+2)): _puffs[n].star=true
				# Near an edge, give the movable neighbour the unused correction.
				var room_a:=maxf(0,a.x-_fit_x(a,0))
				var room_b:=maxf(0,_fit_x(b,_right)-b.x)
				var left:=minf(room_a,maxf(contact.x*a.inverse_mass/total,contact.x-room_b))
				if sweep:left=minf(room_a,contact.x if reverse else maxf(0.,contact.x-room_b))
				var right:=minf(room_b,contact.x-left)
				if left>0.00001:
					_shift_body(a,-left)
					changed|=pair
				if right>0.00001:
					_shift_body(b,right)
					changed|=pair
		if changed==0: break
		moved=changed
	_hot_contacts=contacts


func _wander(b: Buddy) -> void:
	if b.laugh_time >= 0.0:
		return
	b.activity = 0
	b.goal_y=b.floor_y
	if b.mood.mode=="angry":
		# Roaming anger is steered every step in _live, even mid-walk.
		if _roam:return
		b.target=_fit_x(b,b.x+(204. if b.x<_right*.5 else -204.))
		b.wait=.72
		return
	if b.id in [0,1,2,6,11,16] and _clock>=b.next_idle and _start_idle(b):
		return
	if b.id in [7,17]:
		var side:=1 if _rng.randf()<.5 else -1
		if b.x<92.: side=1
		elif b.x>_right-92.: side=-1
		b.target=_fit_x(b,b.x+side*_rng.randf_range(28.,72.))
		if _roam:b.goal_y=clampf(b.floor_y+_rng.randf_range(-65.,65.),_top_edge(b),_ground)
		b.wait=_rng.randf_range(10.,18.)
		b.nap_after_crawl=b.trait_id==Temper.Trait.SLEEPY
		return
	if not _furniture.is_empty() and _rng.randf() < 0.26:
		var choice := _rng.randi_range(0, _furniture.size() - 1)
		var free := choice != drag_prop_index
		for guest in _buddies:
			if guest == b or guest == _held:
				continue
			if _visitor_slot(guest) == choice:
				free = false
				break
		if free:
			_walk_to_prop(b, choice)
			return
	# Keep spontaneous happiness at 14%. Only the sleepy idle gets a boost.
	var sleepy:=b.trait_id==Temper.Trait.SLEEPY and b.mood.mode=="calm" and b.mood.quiet_time<=0.
	if _rng.randf() < (.56 if sleepy else .28):
		b.activity = 1 if _rng.randf()<(.75 if sleepy else .5) else 3
		b.wait = _rng.randf_range(2.2, 5.8)
		if b.mood.mode=="calm" and b.mood.quiet_time<=0.:
			if b.activity==1:
				b.mood.set_mode("lazy",16. if sleepy else 8.)
				b.activity=0 # The mood itself controls the sleeping pose.
			if b.activity==3: b.mood.set_mode("happy",9.)
		return
	# A destination can be occupied. Some walks are deliberate visits to the
	# nearest free colleague, so an idling pair can meet even on a wide screen.
	var heading := 1 if _rng.randf() < 0.5 else -1
	var distance := _rng.randf_range(70.0, 214.0)
	if b.x + heading * 45.0 < b.size.x * 0.5 or b.x + heading * 45.0 > _right - b.size.x * 0.5:
		heading *= -1
	b.target = _fit_x(b, b.x + heading * distance)
	if _roam:
		b.target=_fit_x(b,_rng.randf_range(0.,_right))
		b.goal_y=_rng.randf_range(_top_edge(b),_ground)
	if _rng.randf() < 0.38:
		var nearest := INF
		for other in _buddies:
			if other == b or other == _held or other.prop >= 0 or other.laugh_time >= 0 or _in_show(other):
				continue
			var gap := _gap(other,b)
			if gap < nearest:
				nearest = gap
				b.target = _fit_x(b, other.x)
				if _roam:b.goal_y=maxf(_top_edge(b),other.floor_y)
	b.wait = _rng.randf_range(1.7, 5.0)


func _pursue(b:Buddy,dt:float,previous:Vector2,sleeper:Buddy=null) -> void:
	# Aim at bodies, not shadows. Re-evaluate each step, so dragging a target
	# away or removing it from the roster never leaves a stale destination.
	var nearest:=INF
	var aim:=Vector2.ZERO
	var center:=Vector2(b.x,_floor_y(b)-b.size.y*.5-b.y)
	b.activity=0
	b.nap_after_crawl=false
	if b.impact_cooldown<=0.:
		for other in _buddies:
			if sleeper!=null and other!=sleeper:continue
			if other==b or other==_held or other.use_time>0. or social.hidden.has(other) or _passing(b,other):continue
			var point:=other.collider.get_center()
			var d:=point.distance_squared_to(center)
			if d<nearest:
				nearest=d
				aim=point
	if nearest==INF and b.id==19 and b.impact_cooldown<=0.:
		if absf(b.x-_fit_x(b,b.x+b.direction*8.))<1.:b.direction=-b.direction
		aim=center+Vector2(b.direction*150.,0.)
		nearest=150.*150.
	if nearest==INF:
		b.vx=0.
		b.roll=move_toward(b.roll,0.,dt*8.)
	else:
		var here:=Vector2(b.x,_floor_y(b))
		var goal:=Vector2(_fit_x(b,aim.x),clampf(aim.y+b.size.y*.5+b.y,_top_edge(b),_ground) if _roam else _ground)
		var direction:=here.direction_to(goal)
		var speed:=clampf(Vector2(_width,_height).length()*.16,240.,420.)
		if b.id==19:speed*=1.55
		var travel:=minf(speed,maxf(0.,previous.dot(direction))+(2250. if b.id==19 else 1250.)*dt)*dt
		var next:=here.move_toward(goal,travel)
		var delta:=next-here
		if absf(direction.x)>.08:b.direction=1 if direction.x>0. else -1
		b.x=next.x
		if _roam:b.floor_y=next.y
		b.vx=delta.x/maxf(.00001,dt)
		# A vertical approach still turns a full revolution. Keep the sign
		# near vertical so small changes to the target don't flip the sprite.
		var radius:=maxf(26.,b.size.y*.45)
		b.roll=wrapf(b.roll+b.direction*delta.length()/radius,-PI,PI)
	b.target=b.x
	b.goal_y=b.floor_y
	b.wait=.45


func _live(b: Buddy, dt: float) -> void:
	var performing:=social.active.has(b) and b.motion<=0.
	if not performing: b.previous_x = b.x
	var old_floor:=b.floor_y
	var previous_velocity:=Vector2(b.vx,b.pace_y)
	if not performing: b.pace_y=0.
	b.impact_cooldown = maxf(0.0, b.impact_cooldown - dt)
	b.reaction = maxf(b.reaction - dt, 0)
	b.message_time = maxf(b.message_time - dt, 0)
	b.celebrating = maxf(b.celebrating - dt, 0)
	b.next_hop = maxf(b.next_hop - dt, 0)
	b.landing = maxf(0.0, b.landing - dt * 5.2)
	if performing:
		_step_jump(b,dt,-1)
		return
	if b.fallen>0. and b.motion<=0.:
		b.fallen=maxf(0.,b.fallen-dt)
		b.target=b.x
		b.vx=0.
		return
	var ai := _actors.find(b)
	# A laughing pet stays put voluntarily, but integrates the same impulse,
	# gravity, wall bounce and cooldown as a walking pet when struck.
	if b.laugh_time>=0. and b.motion<=0.:
		b.vx=0.
		if b.use_time<=0.:_step_jump(b,dt,-1)
		return
	var old_x := b.x
	var natural: Vector2 = b.get_meta("natural_size", b.size)
	if b.size.x < natural.x - 0.001 and b.prop < 0 and not _quiet and ai < 0:
		var room := minf(old_x, _right - old_x) * 2.0 - 4.0
		for neighbour in _buddies:
			if b != neighbour and neighbour != _held and neighbour.use_time<=0. and not _passing(b,neighbour):
				room = minf(room, 2.0 * absf(neighbour.x - old_x) - neighbour.size.x - 6.0)
		if room > b.size.x:
			b.size = natural * (minf(minf(natural.x, room), b.size.x + 37.0 * dt) / natural.x)
	var left := _fit_x(b, 0)
	var right := _fit_x(b, _right)
	var lower := minf(old_x, left)
	var upper := maxf(old_x, right)
	var sleeper:=_sleeper(b) if _is_runner(b) and b.motion<=0. else null
	var chase:=(_roam or sleeper!=null or b.id==19) and b.mood.mode=="angry" and b.prop<0 and not _quiet and ai<0 and b.motion<=0.
	if not chase and b.id not in [2,6] and b.roll!=0.:
		b.roll=move_toward(b.roll,0.,dt*8.)
	if ai>=0 and b.motion<=0.:
		var next := _marks[ai]
		var t := clampf((_age - 1.0) / 4.0, 0.0, 1.0)
		# Short, local steps. The seat-change gag never crosses another body.
		if _scene == 10:
			next += b.direction * 19.0 * sin(t * TAU) * sin(t * PI)
		elif _scene == 16:
			next -= 26.0 * sin(t * TAU) * sin(t * PI)
			b.direction = 1
		b.x = move_toward(old_x, clampf(next, lower, upper), 56.0 * dt)
		b.vx = (b.x - old_x) / maxf(dt, 0.001)
		b.step += absf(b.x - old_x) * 0.184
		b.roll = move_toward(b.roll, 0.0, dt * 5.4)
	elif b.motion > 0.0 and not _quiet:
		b.motion = maxf(0, b.motion - dt)
		# A scripted launch can outlast the short shove timer. Keep the
		# remaining momentum until landing, including smaller rebounds.
		if social.active.has(b) and (b.y>0. or b.vy>0.):
			b.motion=maxf(b.motion,dt)
		if _roam:
			var py:=b.floor_y+b.drift_y*dt
			b.floor_y=clampf(py,_top_edge(b),_ground)
			if absf(py-b.floor_y)>.01:b.drift_y*=-.55
			b.drift_y*=exp(-dt*(2.2 if b.y<=0. else .82))
			if b.motion<=0.:b.drift_y=0.
			b.goal_y=b.floor_y
		var px := b.x + b.vx * dt
		b.x = clampf(px, lower, upper)
		if absf(b.x - px) > 0.02:
			b.vx *= -0.59
			b.spin *= -0.6
		# The prone sprite has its head on the right. Track the last real
		# travel direction, including wall rebounds, before landing zeroes vx.
		if b.id==1 and b.topple and absf(b.vx)>1.:
			b.direction=1 if b.vx>0. else -1
		b.vx *= exp(-dt * (2.20 if b.y <= 0.0 else 0.82))
		b.target = b.x
		if ai>=0:_marks[ai]=b.x
	elif _quiet:
		b.vx = 0.0
		b.motion = 0.0
		b.drift_y=0.
		if b.prop<0:b.goal_y=b.floor_y
		b.roll = move_toward(b.roll, 0.0, dt * 5.4)
		b.activity = 0
		if b.prop < 0:
			b.target = b.x
	elif b.use_time > 0.0:
		_tick_visit(b,dt)
	elif chase:
		_pursue(b,dt,previous_velocity,sleeper)
	elif b.mood.mode=="lazy" and b.prop<0:
		b.goal_y=b.floor_y
		b.vx=move_toward(b.vx,0.,320.*dt)
		b.x=clampf(b.x+b.vx*dt,lower,upper)
		b.target=b.x
		b.roll=move_toward(b.roll,0.,dt*5.4)
	elif absf(b.target - b.x) > 1.0 or (_roam and absf(b.goal_y-b.floor_y)>1.):
		if not _roam or absf(b.target-b.x)>1.: b.direction = 1 if b.target > b.x else -1
		var path:=Vector2(b.target-b.x,b.goal_y-b.floor_y if _roam else 0.)
		var distance:=path.length()
		var speed := 33.0 + fmod(b.phase * 17.0, 22.0)
		if b.id in [1, 2, 3, 6, 16]:
			speed *= 1.66
		if b.id in [7, 17]:
			speed *= .215*(1.+.61*sin(_clock*4.3+b.phase))
		if b.mood.mode=="angry": speed=maxf(93.,speed*1.95)
		elif b.mood.mode=="happy": speed*=1.18
		if _roam and b.id not in [7,17]:speed*=1.6
		if b.id==19:speed*=.34*(1.+.57*sin(b.step*1.9))
		if b.prop >= 0:
			speed = clampf(distance * 1.28, 112. if _roam else 85., 260. if _roam else 128.)
		if _roam:
			var speed_2d:=maxf(speed,94.) if b.id==16 else speed
			if b.id!=16 or b.next_hop<=0. or b.y>0. or b.vy!=0.:
				b.floor_y=move_toward(b.floor_y,b.goal_y,speed_2d*absf(path.y)/distance*dt)
			speed=speed_2d*absf(path.x)/distance
		if b.id==16 and b.next_hop>0.:
			# Keep momentum through the arc, then plant the feet briefly.
			if b.y==0. and b.vy==0.: b.vx=0.
		elif b.id==16 and b.y<=.1 and b.vy==0.:
			# A short hop starts on the same tick as the forward impulse.
			# Shorten the air time when the destination is close.
			var travel:=distance
			var gravity:=810.*float(FALL_SPEED[16])
			b.vx=b.direction*(speed if _roam else maxf(speed,94.))
			var flight:=minf(.43,travel/maxf(1.,Vector2(b.vx,(b.floor_y-old_floor)/maxf(.001,dt)).length()))
			if flight>.13:
				b.vy=.5*gravity*(flight+dt)
				b.next_hop=flight+.09
		else:
			b.vx = move_toward(b.vx, b.direction * speed, 342.0 * dt)
		var intended := move_toward(old_x, b.target, absf(b.vx) * dt)
		b.x = clampf(intended, lower, upper)
		if absf(b.x - intended) > 0.001:
			b.vx = 0
			b.target = b.x
			b.wait = _rng.randf_range(0.55, 1.9)
			if b.prop >= 0:
				var j := _visitor_slot(b)
				var reach := 0.245 if b.prop == 6 else 0.57
				if j < 0:
					b.prop = -1
				elif b.prop == 7:
					if absf(_work_x(b, j) - b.x) > _prop_boxes[j].size.x * 0.12:
						b.prop = -1
				elif absf(_prop_boxes[j].get_center().x - b.x) > _prop_boxes[j].size.x * reach:
					b.prop = -1
		var walked:=Vector2(b.x-old_x,b.floor_y-old_floor).length()
		b.step += walked * 0.184
		if b.id in [2, 6]:
			b.roll = wrapf(b.roll + b.direction*walked / (b.size.y * 0.45), -PI, PI)
		if b.id==1 and b.y < 0.1 and b.next_hop == 0:
			b.vy = 130
			b.next_hop = 0.58
	else:
		b.vx = 0.0
		b.roll = move_toward(b.roll, 0.0, dt * 5.4)
		if b.prop >= 0:
			if _roam:b.floor_y=b.goal_y
			b.use_time = _rng.randf_range(4.3, 7.0)
			_furniture_mood(b)
			b.message = _say_line(PROP_SAYS[b.prop])
			b.message_time = 1.75
			var j := _visitor_slot(b)
			if j >= 0:
				b.direction = 1 if b.prop==2 or (b.prop!=7 and _prop_boxes[j].get_center().x>b.x) else -1
				if b.id==19 and b.prop==2 and social.enabled and not _quiet and _scene<0:
					var visit:=b.use_time
					b.prop=-1
					b.use_time=0.
					if social.begin(self,"belt",[b],true,j):
						b.prop_slot=-1
						b.message_time=0.
						return
					b.prop=2
					b.use_time=visit
				if b.prop in [2,7]:
					b.vy = 0.0
					b.y = 0.0
					b.spin = 0.0
					b.angle = 0.0
					b.roll = 0.0
		elif b.reaction == 0:
			if b.nap_after_crawl:
				b.nap_after_crawl=false
				if b.mood.mode=="calm" and b.mood.quiet_time<=0. and _rng.randf()<.42:
					b.mood.set_mode("lazy",16.)
			b.wait -= dt
			if b.wait <= 0.0 and b != _hover:
				_wander(b)
	if _roam:
		b.pace_y=(b.floor_y-old_floor)/maxf(.001,dt)
	_step_jump(b,dt,ai)


func _step_jump(b:Buddy,dt:float,ai:int) -> void:
	if b.vy != 0.0 or b.y > 0.0:
		b.vy -= 810.0 * dt * FALL_SPEED[b.id]
		b.y += b.vy * dt
		var ceiling := _floor_y(b) - b.size.y - 4.0
		if b.laugh_time>=0. and b.id==0:
			ceiling=_floor_y(b)-204.*_laugh_unit(b,_laugh_frame(b.laugh_time))-4.
		if b.y > ceiling:
			b.y = ceiling
			b.vy = -absf(b.vy) * 0.42
		if b.y <= 0:
			b.y = 0
			b.landing = clampf(absf(b.vy) / 410.0, 0, 1)
			if b.hard_landing:
				b.hard_landing=false
				if not _quiet:
					b.landing=1.
					_burst(Vector2(b.x,_floor_y(b)-4),MAPLE,3)
			var bounce := 0.50 if b.id in [2, 6, 16] else 0.24
			if b.id==16 and b.next_hop>0. and b.motion<=0. and b.reaction<=0.: bounce=0.
			if b.id in [7,17] and not _quiet and b.vy< -85.:
				b.squeeze_speed=maxf(b.squeeze_speed,minf(2.85,-.011*b.vy))
				bounce=.08
			if b.id==1 and (b.topple or (b.motion>0. and absf(b.angle)>.45)) and not _quiet and ai<0 and b.prop<0:
				if not b.topple:
					b.direction=1 if b.angle>0. else -1
				b.topple=false
				b.fallen=1.42
				b.wait=.68
				b.vx=0.
				b.angle=0.
				b.spin=0.
				b.motion=0.
				b.reaction=0.
				b.target=b.x
				bounce=0.
			b.vy = -b.vy * bounce if b.vy < -127 else 0.0
			b.spin *= 0.48
	if absf(b.spin) > 0.04 and (b.y > 0 or b.motion > 0):
		b.angle = wrapf(b.angle + b.spin * dt, -PI, PI)
	else:
		b.spin = 0.0
		b.angle = move_toward(b.angle, 0.0, dt * 6.3)


const LEAP_PREP := .13
const LEAP_SETTLE := .18

func _start_trick(b:Buddy) -> float:
	if b.id not in [2,6,16] or b.y>.25 or absf(b.vy)>.5: return 0.
	if b.id==16:
		# Pick a landing gap near the far edge. It is a target, not a reserved
		# slot. Other pets can still move into the arc and intercept it.
		var side:=1 if b.x<=_right*.5 else -1
		var pad:=b.size.x*.5+6.
		var end:=_right-pad if side>0 else pad
		if side>0 and _roam and dock_block.has_area() and dock_block.end.x>=_width-20. and dock_block.end.y>=_height-25. and b.floor_y>dock_block.position.y-5.:
			end=dock_block.position.x-pad
		var goal:=end
		for pass_id in _buddies.size():
			var before:=goal
			for other in _buddies:
				if other==b or other==_held or other.use_time>0. or _passing(b,other): continue
				var r:=other.collider
				if goal+pad>r.position.x and goal-pad<r.end.x:
					goal=r.position.x-pad if side>0 else r.end.x+pad
			if is_equal_approx(before,goal): break
		if absf(goal-end)>_right*.22: goal=_fit_x(b,_right if side>0 else 0.)
		var distance:=absf(goal-b.x)
		if distance<110.: return 0.
		b.trick_origin=b.x
		b.trick_destination=goal
		b.direction=side
		b.leap_rates=Vector2(_leap_rate(b,b.x,side,distance),_leap_rate(b,goal,-side,distance))
		return LEAP_PREP+clampf(.72+distance/3200.,.80,1.57)+LEAP_SETTLE
	b.trick_turn=1 if _rng.randi_range(0,1)==1 else -1
	return 1.30 if b.id==2 else 1.02


func _leap_apex(b:Buddy) -> float:
	return minf(minf(150.,_floor_y(b)-b.size.length()-3.),absf(b.trick_destination-b.trick_origin)*.32)


func _leap_rate(b:Buddy,edge:float,side:int,distance:float) -> float:
	# For a clear run the horizontal speed is constant. Only steepen
	# the end of the arc where a neighbour actually needs clearance.
	var rate:=1.
	var apex:=_leap_apex(b)
	for other in _buddies:
		if other==b or other==_held or other.use_time>0. or (other.x-edge)*side<=0. or _passing(b,other): continue
		var bounds:=other.collider
		var gap:=absf(bounds.get_center().x-edge)-.5*(bounds.size.x+b.size.x)
		var height:=clampf((_floor_y(b)-bounds.position.y+2.)/apex,0.,1.)
		var u:=.5*(1.-sqrt(1.-height))
		if u>.001: rate=minf(rate,gap/(distance*u))
	return clampf(rate,.20,1.)


func _leap_progress(b:Buddy,u:float) -> float:
	var launch:=u*(1.-smoothstep(.10,.82,u))
	var arrival:=(1.-u)*(1.-smoothstep(.10,.82,1.-u))
	return u-(1.-b.leap_rates.x)*launch+(1.-b.leap_rates.y)*arrival


func _leap_step_speed(b:Buddy,dt:float) -> float:
	var flight:=b.idle_span-LEAP_PREP-LEAP_SETTLE
	var t:=b.idle_age-LEAP_PREP
	if t+dt<=0. or t>=flight: return 0.
	var a:=clampf(t/flight,0.,1.)
	var z:=clampf((t+dt)/flight,0.,1.)
	var dx:=absf(b.trick_destination-b.trick_origin)*(_leap_progress(b,z)-_leap_progress(b,a))
	var vy:=4.*_leap_apex(b)*maxf(absf(1.-2.*a),absf(1.-2.*z))/flight
	return Vector2(dx/maxf(dt,.00001),vy).length()


func _advance_trick(b:Buddy,dt:float) -> void:
	if b.id not in [2,6,16]: return
	b.landing=0.
	if b.id in [2,6]:
		b.roll=b.trick_turn*TAU*smoothstep(.03,.955,b.idle_age/b.idle_span)
		b.vx=0.
		return
	var flight:float=b.idle_span-LEAP_PREP-LEAP_SETTLE
	var u:=clampf((b.idle_age-LEAP_PREP)/flight,0.,1.)
	var dx:=b.trick_destination-b.trick_origin
	b.x=_fit_x(b,b.trick_origin+dx*_leap_progress(b,u))
	b.vx=(b.x-b.previous_x)/maxf(dt,.00001)
	b.target=b.x
	var apex:=_leap_apex(b)
	b.y=4.*apex*u*(1.-u)
	b.vy=4.*apex*(1.-2.*u)/flight if u>0. and u<1. else 0.


func _stop_trick(b:Buddy) -> void:
	if b.id not in [2,6,16]: return
	b.target=b.x
	b.roll=wrapf(b.roll,-PI,PI)
	if b.idle_age>=b.idle_span:
		b.y=0.
		b.vx=0.
		b.vy=0.
		b.roll=0.
		b.angle=0.


func _trick_pose(b:Buddy) -> void:
	# The bean has feet and the egg is not an ellipse. Project the opaque
	# contour onto the floor so neither end sinks through it during a roll.
	if b.id==16:
		var flight:=b.idle_span-LEAP_PREP-LEAP_SETTLE
		var t:=b.idle_age-LEAP_PREP
		var u:=clampf(t/flight,0.,1.)
		var crouch:=smoothstep(-LEAP_PREP,-.044,t)*(1.-smoothstep(-.044,0.,t))
		var settle:=smoothstep(0.,.052,t-flight)*(1.-smoothstep(.052,LEAP_SETTLE,t-flight))
		var push:=smoothstep(-.045,0.,t)*(1.-smoothstep(0.,.105,t))
		var squash:=.24*crouch-.11*push+.21*settle
		b.zoom=1.
		b.squish=Vector2(1.+squash*.52,1.-squash)
		b.lean=b.direction*(.09*crouch-.22*push-.26*sin(TAU*u)+.09*settle)
	else:
		b.lean=b.roll
		b.zoom=1.
	b.above=b.y
	var texture:Texture2D=_tex[b.id]
	if not _trick_profiles.has(texture):
		var mask:=_bitmap(texture)
		var points:=PackedVector2Array()
		for poly in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,mask.get_size()),.45):
			points.append_array(poly)
		var border:=Geometry2D.convex_hull(points)
		for i in border.size(): border[i]=border[i]/texture.get_size()-Vector2(.5,.5)
		_trick_profiles[texture]=border
	var scale_px:=_art_size(b)
	if b.flip: scale_px.x*=-1.
	var transform:=Transform2D(b.lean,scale_px,0.,Vector2.ZERO)
	var bounds:=Rect2()
	for vertex in _trick_profiles[texture]: bounds=bounds.expand(transform*vertex)
	var px:=clampf(b.x,.5-bounds.position.x,_right-.5-bounds.end.x)
	b.center=Vector2(px,_floor_y(b)-b.above-bounds.end.y)
	b.box=Rect2(b.center+bounds.position,bounds.size)


func _update_focus(b: Buddy, dt:float) -> void:
	# Keep the easing clock separate from the currently running timer.
	# Pausing mid-breath reverses the same curve without re-lining up the cast.
	var available:=b!=_held and b.laugh_time<0 and b.reaction<=0 and b.y<1.0 and b not in _actors
	if _quiet and available:
		b.focus_age+=dt
		if b.focus_age>=0.05*b.phase:
			b.focus_weight=move_toward(b.focus_weight,1.0,dt*0.9)
	else:
		b.focus_weight=move_toward(b.focus_weight,0.0,dt*1.3)
		if b.focus_weight<=0.0:
			b.focus_age=0.0


func _focus_glow(b: Buddy) -> float:
	if b.focus_weight<=0.0 or b==_held or b.laugh_time>=0.0 or b.use_time>0.0:
		return 0.0
	var age:=b.focus_age-b.phase*0.05
	return b.focus_weight*smoothstep(0.0,0.58,age)*(1.0-smoothstep(1.05,2.45,age))


func _pose(b: Buddy) -> void:
	var t := _clock + b.phase
	var last_zoom := b.zoom
	var last_lift := b.above
	var moving := absf(b.vx) > 0.8 or (_roam and absf(b.pace_y)>.8)
	var rise := 0.0
	var sway := 0.0
	var dx := 0.0
	b.sleep = false
	b.lid = 0.0
	b.tint=Color.WHITE
	b.mirror = false
	b.icon = ""
	b.zoom = 1.0
	b.lean = b.angle + b.roll
	if b.prop==2 and b.use_time>0.: b.direction=1
	b.flip = int(FACING[b.id]) != b.direction
	var ai := _actors.find(b) if _scene!=0 else -1
	if b == _held and _dragging:
		b.lean += (0.18 if b.id in [3, 5, 11] else 0.038) * sin(t * 7.0)
		b.icon = HELD_ICONS[b.id]
		if b.id in [2, 6, 16]:
			b.lean += 0.7 * sin(t * 4.5)
	elif ai >= 0 and _age > 1.0:
		var a := _age - 1.0
		var wave := sin(PI * clampf(a / 4.2, 0.0, 1.0))
		var beat := a * 5.3 - ai * 0.45
		var ease := smoothstep(0.0, 0.33, a) * smoothstep(0.0, 0.44, 4.2 - a)
		# Only fellow performers can limit a sway. Passers are behind the act.
		var room := minf(b.x, _right - b.x) - b.size.x * 0.5
		for other in _actors:
			if other != b and other != _held:
				var radius := 0.5 * (maxf(other.box.size.x, other.size.x) if other.laugh_time >= 0.0 else other.size.x)
				room = minf(room, (absf(other.x - b.x) - 0.5 * b.size.x - radius) * 0.5)
		room = maxf(0.0, room - 1.0)
		var swing := clampf(2.0 * room / maxf(1, b.size.y), 0.0, 0.5)
		match _scene:
			1:
				if room >= (b.size.length() - b.size.x) * 0.5:
					b.lean += TAU * smoothstep(0.5, 2.1, a) * b.direction
				else:
					sway = swing * sin(beat)
					rise = 12.0 * absf(sin(beat))
			2: sway = sin(a * 3.8) * 0.37 * wave
			3: b.icon = "star"
			4: b.sleep = true
			5: b.icon = "coin"
			6:
				sway = sin(a * 2.2) * b.direction * 0.14
				b.icon = "?"
			7:
				rise = maxf(0.0, 1.0 - pow((a - 1.7) / 0.94, 2.0)) * 73.0
				sway = wave * 0.09 * sin(a * 36)
			8:
				b.zoom += minf(0.29, room * 2.0 / b.size.x) * wave
				b.icon = "!"
			9:
				b.mirror = room >= 21.0
				if not b.mirror:
					b.icon = "?"
					sway = sin(beat * 2.0) * swing
			10: rise = maxf(0.0, 1.0 - pow((a - 1.1) / 0.79, 2.0)) * 53.0 if ai % 2 == 0 else 0.0
			11: b.icon = "food"
			12: b.icon = "page"
			13:
				b.icon = "note"
				rise = 8.0 * absf(sin(beat))
			14: b.zoom -= 0.49 * wave
			15:
				sway = sin(beat * 0.39) * 0.45
				rise = wave * (44 + sin(beat) * 8)
			16: sway = 0.11 * sin(beat * 2)
			17:
				dx = minf(14.0, room * 0.55) * sin(beat) * ease
				swing *= 0.45
				sway = cos(beat) * 0.25
				rise = 16.0 * absf(sin(beat))
				b.icon = "note"
			18: b.icon = "heart"
			19:
				b.icon = "page"
				sway = 0.055 * sin(beat * 1.8)
		sway = clampf(sway, -swing, swing) * ease
		rise *= ease
	elif b.fallen>0.:
		b.lean=0.
		b.zoom-=.065*(1.-smoothstep(0.,.16,b.fallen))
	elif b.idle_age>=0.:
		var age:=b.idle_age
		if b.id==11:
			var spin_end:=CAT_LAUNCH+CAT_SPIN
			var lift:=smoothstep(.07,CAT_LAUNCH+.04,age)*(1.-smoothstep(spin_end,spin_end+.18,age))
			rise=b.size.y*lift*(.60+.038*sin((age-CAT_LAUNCH)*TAU*1.35))
			sway=.025*lift*sin(age*8.)*b.direction
		elif b.id==0:
			# A small scrolling nod, an abrupt look up, then lower the phone.
			var glance_age:=_phone_glance_age(b)
			var lower_age:=glance_age-PHONE_GLANCE
			var look:=smoothstep(-.06,.09,glance_age)*(1.-smoothstep(-.03,.26,lower_age))
			sway=b.direction*(.043+.015*sin(age*9.))*(1.-look)*smoothstep(.15,.54,age)*(1.-smoothstep(.12,.67,lower_age))
			sway-=.045*b.direction*look
			b.zoom+=.025*look
		elif b.id==1:
			for beat in [.48,.88,1.71,2.11]:
				b.zoom+=.055*maxf(0.,1.-absf(age-beat)/.18)
	elif b.reaction > 0:
		match b.id:
			0:
				sway = sin(t * 28) * 0.11
				b.icon = "ha"
			1, 16: b.icon = "star"
			2, 9: b.icon = "food"
			3, 17: b.icon = "coin"
			4, 5, 11: b.icon = "heart"
			6, 13: sway = 0.2 * sin(t * 18)
			7: b.lean += 0.15 * sin(t * 8)
			8, 12: b.icon = "bubbles"
			10:
				b.zoom += 0.1
				b.icon = "!"
			14, 15:
				rise = 15 * (1 + sin(t * 3))
				b.icon = "star"
	elif _quiet and (b.use_time <= 0.0 or b.prop not in [0,6,7]):
		# Wind down a trampoline or treadmill visit instead of freezing the
		# pet in midair. Keep its actual spot on the sofa, box or workstation.
		if b.id in [12,14,15,18] and b.use_time<=0.0:
			rise=14.0+8.0*sin(t*2.4)
			sway=sin(t*2.0)*0.095
	elif b.use_time > 0.0:
		var prop_index := _visitor_slot(b)
		var s := _prop_boxes[prop_index].size.x if prop_index >= 0 else 100.0
		match b.prop:
			0:
				rise = s * (130.0 / 448.0)
				b.lean += 0.13
				b.sleep = true
			1: rise = s * (136.0 / 448.0) + absf(sin(b.use_time * 4.0)) * 31.0
			2:
				sway = .105 + sin(t * 23) * .075
				rise = s * (87.0 / 448.0) + absf(sin(t * 16)) * 10
			3, 5: b.icon = "bubbles"
			4: b.lean += 0.09 * sin(t * 8)
			6:
				if not _quiet: b.icon = "?"
				rise = maxf(0, s * 0.51 - b.size.y * (0.43 + 0.1 * sin(b.use_time * 2.4)))
			7:
				b.direction = -1
				b.flip = int(FACING[b.id]) != -1
				# Lean toward the keys from ground level. A tiny double tap
				# echoes the flashes on the keyboard without lifting the feet.
				var keystroke := 0.0 if _quiet else pow(maxf(0, sin(_clock * 14.0)), 4.0)
				b.lean = -0.082 - 0.044 * keystroke
				dx = 0.5 * b.size.y * sin(b.lean)
				last_lift = 0.0
			8: b.icon = "heart"
			9: b.icon = "star"
			10:
				b.icon = "note"
				b.lean += 0.21 * sin(_clock * 6.6)
			11: b.icon = "food"
	else:
		if b.id==16 and moving and b.motion<=0.:
			sway=-.19*b.direction*clampf(b.vy/155.,-1.,1.)
		elif b.id==18 and b.y<=.1 and b.motion<=0.:
			var wave:=t*2.35+b.step*.12
			rise=12.+7.*sin(wave)
			sway=-b.direction*.125*cos(wave)
			if fposmod(t,9.)<1.25:b.icon="bubbles"
		elif moving and b.id not in [2, 6, 7, 12, 14, 15, 16, 17, 19]:
			rise = absf(sin(b.step)) * 4.0
			sway = cos(b.step) * 0.065
		elif b.activity == 1:
			b.sleep = true
		elif b.activity == 3:
			b.lean += 0.08 * sin(t * 2.5)
			b.icon = "star" if b.id in [14, 17] else "note"
		if b.id in [12, 14, 15] and not b.sleep:
			rise += 14.0 + 8.0 * sin(t * 2.4)
			sway = sin(t * 2.0) * 0.095
		if b.id == 12 and moving:
			b.icon = "bubbles"
	if not _quiet and b!=_held and b.prop<0 and b not in _actors and b.motion<=0. and b.reaction<=0. and b.celebrating<=0. and b.fallen<=0.:
		var weight:=b.mood.intensity if b.mood.shown==b.mood.mode else 0.
		match b.mood.mode:
			"happy":
				if b.activity==4:
					b.icon="note"
					sway+=.21*sin(_clock*6.6)
				else:
					sway+=.068*weight*sin(t*5.6)
				b.sleep=false
			"angry":
				sway+=weight*(b.direction*.11+.037*sin(t*23.))
				b.sleep=false
				b.icon=""
			"lazy":
				b.sleep=true
				b.icon=""
				sway+=.049*weight*sin(t*1.6)
				b.zoom-=weight*(.025+.012*sin(t*1.6))
				if b.activity==5:
					var yawn:=sin(PI*clampf(b.mood.elapsed/1.2,0.,1.))
					b.zoom+=.09*yawn
					sway-=.24*b.direction*yawn
	if b == _hover and not _quiet and b != _held and ai < 0:
		b.zoom += 0.028
	if b.celebrating > 0.0:
		b.icon = "star"
	b.lean += sway
	if b.sleep:
		b.lean += 0.14 * b.direction
	var breath:=0.008*sin(t*(1.65 if b.sleep else 2.35))
	if b.focus_weight>0.0 and not b.sleep and b!=_held and ai<0 and b.reaction<=0.0:
		var amount:=smoothstep(0.0,1.0,b.focus_weight)
		# Each individual has a different breathing period. The head dips
		# slightly on a long exhale. Pivot at the feet rather than the belly.
		var rhythm:=_clock*(1.08+0.17*sin(b.phase)+0.033*(b.id%4))+b.phase
		var inhale:=sin(rhythm)
		var exhale:=smoothstep(-0.65,0.95,-inhale)
		var slow_nod:=smoothstep(0.44,1.0,sin(rhythm*0.48-b.phase))
		var dip:=exhale*(0.24+0.76*slow_nod)
		var floaty:=b.id in [12,14,15]
		var resting:=b.use_time>0.0 and b.prop in [6,7]
		var tilt:float=(0.02+0.047*dip)*b.direction*amount
		if floaty and not resting:
			rise=lerpf(rise,14.0+3.3*inhale,amount)
			b.lean-=sway*amount
			tilt=0.026*sin(rhythm-0.6)*amount
		elif b.id in [2,6,7,16,17]:
			tilt=0.025*sin(rhythm*0.63)*amount
		elif b.id==9:
			tilt+=0.037*exhale*b.direction*amount
		if resting:
			tilt*=0.36
		b.lean+=tilt
		dx+=0.5*b.size.y*sin(tilt)
		breath=lerpf(breath,0.017*inhale-0.013*dip,amount)
		if not resting:
			# A long blink when settling in, followed by occasional slow blinks.
			var age:=b.focus_age-b.phase*0.05
			var initial:=smoothstep(0.41,0.83,age)*(1.0-smoothstep(2.3,2.94,age))
			b.lid=maxf(initial,smoothstep(0.54,0.83,dip)*smoothstep(3.1,3.8,age))*smoothstep(0.1,0.7,b.focus_weight)
	b.zoom += breath
	b.zoom = move_toward(last_zoom, b.zoom, 0.055)
	b.above = minf(_floor_y(b) - b.size.y * b.zoom - 3.0, b.y + rise)
	if b != _held and b.y == 0.0 and b.box.has_area():
		b.above = move_toward(last_lift, b.above, 10.0)
	b.frame=_actor_frame(b,moving)
	if b.id==0 and b.frame and b.frame==_poses.get("frog_fury"):
		b.flip=b.direction<0
		b.icon=""
		if b.y<=0. and b!=_held: b.lean=b.roll+(b.lean-b.roll)*(.25 if moving else .08)
	b.squish=Vector2.ONE
	if b.id==11 and b.idle_age>=0.:
		var age:=b.idle_age
		var end:=CAT_LAUNCH+CAT_SPIN
		var tuck:=smoothstep(.09,CAT_LAUNCH,age)*(1.-smoothstep(end,end+.16,age))
		var crouch:=smoothstep(0.,.07,age)*(1.-smoothstep(.07,.13,age))
		var land:=smoothstep(end+.13,end+.18,age)*(1.-smoothstep(end+.18,b.idle_span,age))
		var press:=.105*crouch+.13*land
		b.squish=Vector2(1.+press*.5,1.-.24*tuck-press)
	if b.id in [7,17] and _seat_index(b)<0:
		var crawl:=0. if _quiet or b.y>0. or b.motion>0. or b.prop>=0 else clampf(absf(b.vx)/7.,0.,1.)
		var wave:=_clock*4.3+b.phase
		var strain:=b.squeeze+.10*crawl*sin(wave-.6)
		b.squish=Vector2(1./sqrt(1.-strain),1.-strain)
		b.lean+=.088*b.direction*crawl*cos(wave)
	if b.id==19 and _poses.has("snail"):social.Snail.natural(self,b,moving)
	if social.active.has(b):social.pose(self,b)
	var size := _art_size(b)
	var c := absf(cos(b.lean))
	var s := absf(sin(b.lean))
	var ext := Vector2(size.x * c + size.y * s, size.x * s + size.y * c)
	var support := sqrt(pow(size.y * c, 2) + pow(size.x * s, 2))
	b.center = Vector2(b.x + dx, _floor_y(b) - b.above - support * 0.5 + b.landing * 2.2)
	if b!=_held and ((_roam and b.roll!=0.) or (size.x>b.size.x+1. and (b.frame!=_tex[b.id] or b.id in [7,17]))):
		var margin:=minf(_right*.5,ext.x*.5+1.)
		b.center.x=clampf(b.center.x,margin,_right-margin)
		if _roam and b.roll!=0.:
			var half:=minf(_height*.5,ext.y*.5+1.)
			b.center.y=clampf(b.center.y,half,_height-half)
	b.box = Rect2(b.center - ext * 0.5, ext)
	var seat := _seat_index(b)
	if seat >= 0:
		b.lean=0.0
		b.mirror=false
		var rect:=_prop_rect(seat)
		var edge:=_lip(seat)
		# The top of the new box narrows to 251/448 of its width at
		# the back. Keep the whole visitor inside that opening.
		var span:=minf(size.x,rect.size.x*0.554)
		var ht:=size.y*span/maxf(0.01,size.x)
		var peek := 0.0 if _quiet else 0.035 * sin(b.use_time * 2.4)
		var visible:=minf(ht*(0.66+peek),rect.size.y*0.60)
		var cx:=clampf(b.x,rect.get_center().x-rect.size.x*0.28+span/2,rect.get_center().x+rect.size.x*0.28-span/2)
		b.box=Rect2(cx-span/2,edge-visible,span,visible)
		b.center=b.box.get_center()
	if b.idle_age>=0. and b.id in [2,6,16]:
		_trick_pose(b)
	_alpha_pose(b)
	if b.id==0: b.box=b.collider


func _prop_rect(i:int)->Rect2:
	return prop_art_rect(_furniture[i],_prop_boxes[i],_prop_floor(i))


func prop_art_rect(id:int,rect:Rect2,floor_y:float)->Rect2:
	if id==7:
		var h:=rect.size.x*391.0/448.0
		rect.position.y+=rect.size.y*0.955-h
		rect.size.y=h
	elif _props.size()>id and _props[id] and _props[id].get_width()==448:
		rect.position.y = floor_y - rect.size.y * (425.0 / 448.0)
	return rect


func _lip(i:int)->float:
	var edge := 241.0 / 448.0 if _props[6].get_width()==448 else 0.48
	var rect:=_prop_rect(i)
	return rect.position.y+rect.size.y*edge


func _seat_index(b:Buddy)->int:
	if b.prop!=6 or b.use_time<=0.0 or b==_held or b.laugh_time>=0.0:
		return -1
	var i:=_visitor_slot(b)
	if i<0 or i>=_prop_boxes.size():return -1
	if absf(b.x-_prop_boxes[i].get_center().x)>_prop_boxes[i].size.x*0.26:return -1
	return i


func _draw_seated(b:Buddy):
	# Only the active box visitor samples a shortened source rectangle.
	var tex:Texture2D=_tex[b.id]
	var uv:=Rect2(Vector2.ZERO,Vector2(tex.get_width(),tex.get_width()*b.box.size.y/maxf(0.01,b.box.size.x)))
	var direction:=Vector2(-1,1) if b.flip else Vector2.ONE
	draw_set_transform(b.box.get_center(),0,direction)
	draw_texture_rect_region(tex,Rect2(-b.box.size*0.5,b.box.size),uv,_mood_ink(b))
	draw_set_transform(Vector2.ZERO)


func report_encounter(kind:String,cast:Array) -> void:
	var ids:Array=[]
	for b in cast:ids.append(b.id)
	_photo_cast=cast
	encounter.emit(kind,ids)
	_photo_cast=[]


# A one-frame stage shares the live poses and textures, but has no logic,
# input, UI, furniture or bystanders. Render at album resolution regardless
# of the desktop's zoom, then trim the final transparent margin after drawing.
func photo_frame(kind:String) -> SubViewport:
	var cast:Array=_actors if kind.is_empty() else _photo_cast
	if cast.is_empty():return null
	var frame=get_script().new()
	frame._portrait=true
	frame._ready_for_stage=true
	frame.texture_filter=texture_filter
	frame.material=material
	frame._tex=_tex
	frame._poses=_poses
	frame.expressions=expressions
	frame._right=_right
	frame._height=_height
	frame._font=_font
	frame._clock=_clock
	frame._ground=_ground
	frame._roam=_roam
	frame._english=_english
	if kind.is_empty():frame._actors.assign(cast)
	var box:=Rect2()
	for event in social.events:
		if event.kind==kind and event.cast[0] in cast:
			frame.social.events.append(event)
			var slot:int=event.prop_index
			if slot>=0 and slot<_prop_boxes.size():
				frame._props=_props
				frame._prop_boxes=_prop_boxes
				frame._furniture=_furniture
				frame._portrait_prop=slot
				box=_prop_rect(slot)
			break
	for b in _buddies:
		if b not in cast:continue
		frame._buddies.append(b)
		if social.active.has(b):frame.social.active[b]=social.active[b]
		if social.hidden.has(b):
			frame.social.hidden[b]=true
			continue
		var rect:=b.collider.merge(b.box).expand(Vector2(b.center.x,_floor_y(b)))
		if b.message_time>0.:
			var half:=_font.get_string_size(b.message,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x*.5+13.
			rect=rect.merge(Rect2(b.center.x-half,b.box.position.y-39.,half*2.,39.))
		box=rect if not box.has_area() else box.merge(rect)
	for b in social.front:
		if b in cast:frame.social.front[b]=true
	if not box.has_area():
		frame.free()
		return null
	# Keep contact sparks near the action and allow room for arcs, stars,
	# jumping pets, and bubbles that would otherwise clip at the screen edge.
	for puff in _puffs:
		if box.grow(22.).has_point(puff.p):frame._puffs.append(puff)
	box=box.grow(52.).grow_side(SIDE_TOP,42.)
	var zoom:=minf(3.5,minf(1920./box.size.x,1200./box.size.y))
	var view:=SubViewport.new()
	view.transparent_bg=true
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	view.size=Vector2i((box.size*zoom).ceil())
	frame.position=(-box.position*zoom).round()
	frame.scale=Vector2.ONE*zoom
	frame.process_mode=Node.PROCESS_MODE_DISABLED
	view.add_child(frame)
	return view


var _portrait_prop:=-1

func _draw() -> void:
	if not _ready_for_stage:
		return
	if playground:
		draw_rect(Rect2(-1,-1,_width+2,_height+2),Color("f6f1e8"))
	if _portrait and not social.events.is_empty() and social.events[0].kind=="photobomb":
		social.draw(self)
		return
	# A single floor pass keeps the shadow of a later or elevated actor
	# behind every sprite, independent of grab order or encounter layers.
	for b in _buddies:
		if not social.hidden.has(b):_draw_actor_shadow(b)
	for i in _prop_boxes.size():
		if _portrait and i!=_portrait_prop:continue
		_draw_prop_shadow(i)
	# Everything in the room sits behind the cast. Only the cardboard
	# visitor is drawn between the two layers of its own prop.
	for i in _prop_boxes.size():
		if _portrait and i!=_portrait_prop:continue
		_draw_prop(i, false)
	for guest in _buddies:
		var seat := _seat_index(guest)
		if seat >= 0:
			_draw_seated(guest)
			_draw_prop(seat,true)
	# Passers walk in front of furniture, but behind the entire performance.
	for guest in _buddies:
		if guest!=_held and guest.use_time>0. and _seat_index(guest)<0:
			_draw_actor(guest)
	for foreground in [false,true]:
		if foreground:social.backdrop(self)
		for b in _buddies:
			if b==_held or b.use_time>0. or social.front.has(b) or social.hidden.has(b):continue
			if _in_show(b)!=foreground:continue
			_draw_actor(b)
	for b in social.front:
		if b!=_held and not social.hidden.has(b):_draw_actor(b)
	social.draw(self)
	if _held != null:
		_draw_actor(_held)
	for v in _puffs:
		var radius := float(v.r) * minf(1, float(v.t) * 3)
		if v.star:
			_star(v.p, radius * 1.65, v.c)
		else:
			draw_circle(v.p, radius + 1.0, INK, true, -1.0, true)
			draw_circle(v.p, radius, v.c, true, -1.0, true)
	for b in _buddies:
		if b.message_time > 0.0 and b != _held and not social.hidden.has(b):
			_bubble(b.message, b.center.x, b.box.position.y - 7)
	if _dragging and _held != null and nursery_box.has_area():
		var hot:=nursery_box.has_point(get_local_mouse_position())
		var label:=("Set source" if _english else "松开设为原稿") if hot else ("Drop here" if _english else "拖到这里复印")
		if _held.id in [18,19]:
			label="Drop to clone" if _english else "松开原样复印"
		elif partner_id>=0:
			var slot:="B" if drop_slot==1 else "A"
			label=(("Set parent " if _english else "松开设为亲本 ") if hot else ("Parent " if _english else "放入亲本 "))+slot
		draw_arc(nursery_box.get_center(),32.,0.,TAU,80,MINT if hot else MAPLE,3.,true)
		_bubble(label,nursery_box.get_center().x,nursery_box.position.y-20.,true)


func _draw_actor_shadow(b:Buddy) -> void:
	if b.id>=_tex.size() or not _tex[b.id]:return
	if b.use_time>0. and b.prop in [0,1,2,6]:return
	var foot:=Vector2(b.center.x,_floor_y(b)-1.)
	if b.laugh_time>=0.:
		if b.id==5:
			var seated:=_pup_frame(b.laugh_time)>=0
			_oval(foot,Vector2(b.size.x*(.36 if seated else .49),3.6),SHADOW)
		else:
			var k:=smoothstep(12.5,12.9,_laugh_frame(b.laugh_time)/LAUGH_FPS)
			_oval(foot,Vector2(b.size.x*(.47+.29*k),3.4),SHADOW)
		return
	var spread:=clampf(1.-b.above/220.,.36,1.)
	var width:=b.size.x if b.id==11 and b.idle_age>=0. else _art_size(b).x
	var footprint:=Vector2(width*.49*spread,4.3*spread)
	foot.y+=.2
	_oval(foot,footprint,SHADOW)
	_oval(foot,footprint*Vector2(.71,.64),SHADOW)


func _draw_prop_shadow(i:int) -> void:
	var id:=_furniture[i]
	if id>=_props.size() or not _props[id]:return
	var rect:=_prop_rect(i)
	if i==drag_prop_index and drag_prop_active:
		_oval(Vector2(rect.get_center().x,_prop_floor(i)-1),Vector2(rect.size.x*.43,4),Color(0,0,0,.19))
		rect.position.y-=6
	if id==7:
		for portion in [.12,.88]:
			_oval(Vector2(rect.position.x+rect.size.x*portion,rect.end.y),Vector2(rect.size.x*.12,2.4),SHADOW)


func _draw_prop(i: int, foreground: bool) -> void:
	var id := _furniture[i]
	if id >= _props.size() or not _props[id]:
		return
	var img: Texture2D = _props[id]
	var rect := _prop_rect(i)
	if i==drag_prop_index and drag_prop_active:
		rect.position.y-=6
	elif i == _pressed_prop and _prop_time > 0.0 and id not in [6,7]:
		rect.position.y -= 4.0 * sin(_prop_time / 0.46 * PI)
	if foreground:
		if id != 6:
			return
		var t := 240.0 / 448.0 if img.get_width() == 448 else 0.467
		var mask := Rect2(Vector2(0, img.get_height() * t), img.get_size() * Vector2(1, 1 - t))
		var dst := Rect2(rect.position + Vector2(0, rect.size.y * t), rect.size * Vector2(1, 1 - t))
		draw_texture_rect_region(img, dst, mask)
	else:
		draw_texture_rect(img, rect, false)
		if id == 7:
			for b in _buddies:
				if _visitor_slot(b) == i and b.use_time > 0.0 and b != _held and b.laugh_time < 0:
					_work_screen(rect)
					break


func _work_screen(rect: Rect2) -> void:
	# Subtle typing cursor on the glass and matching keystrokes on the ivory
	# keyboard, registered to the 448 x 391 desktop artwork.
	var unit := rect.size.x / 448.0
	var keystep := 4 if _quiet else floori(_clock * 4.46) % 12
	var glow := Color("bdf8ab")
	var origin := rect.position + Vector2(130,53) * unit
	for row in 3:
		var line := origin + Vector2(0, 20 * row) * unit
		var chars := [6, 9, 1 + keystep % 8]
		draw_line(line, line + Vector2(chars[row] * 8 * unit,0), glow, maxf(1, unit * 4), true)
	if _quiet:
		return
	var key := rect.position + Vector2(152 + (keystep * 5 % 7) * 20, 169 + 9 * (keystep % 3)) * unit
	_round_box(Rect2(key - Vector2(7,4) * unit, Vector2(14,8) * unit), Color("7acabe"), unit * 2.0)


func _focus_motes(b: Buddy, size:Vector2) -> void:
	var glow:=_focus_glow(b)
	if glow<=0.0: return
	# A few warm points rise on the first breath, then leave the desk clear.
	for i in 2:
		var t:=clampf((b.focus_age-0.05*b.phase-0.31*i)/2.0,0.,1.)
		var strength:=glow*sin(t*PI)
		var side:float=b.direction*(-1. if i==1 else 1.)
		var p:=b.center+Vector2(side*(size.x*(0.56-0.16*t)+4.*sin(3.1*t+i+b.phase)),size.y*(0.16-0.83*t+0.10*i))
		var radius:=1.78 if i==1 else 1.33
		for k in 6:
			draw_circle(p,(3.4-0.39*k)*radius,Color(1.,.8,.31,(.028+.025*k)*strength),true,-1.,true)
		draw_circle(p,radius,Color(1.,.98,.83,.97*strength),true,-1.,true)


func _draw_actor(b: Buddy) -> void:
	if b.id >= _tex.size() or not _tex[b.id]:
		return
	if b.laugh_time>=0:
		_draw_laugh(b)
		return
	var size := _art_size(b)
	var t := _clock + b.phase
	var tint := _mood_ink(b)
	if b.id==0 and b.frame and b.frame==_poses.get("frog_fury") and b.mood.shown=="angry" and tint.r==0.:
		# Use the raised-palm portrait's crimson palette on the same mood clock.
		tint.g=.5
	if b == _held and _dragging:
		tint.a = 0.92
	if b.id!=19 and b.lid>0.0 and b.frame==_tex[b.id] and tint.r>0.9:
		tint=Color(0.2,b.id/255.0,b.lid,tint.a)
	_focus_motes(b,size)
	if b.id in [14, 17] and not _quiet and social.active.get(b,{}).get("kind","") not in ["charge","blackout","poweroff"]:
		var offset := Vector2(-size.x * 0.51, -size.y * 0.22)
		_star(b.center + offset, 3.0 + 1.8 * sin(t * 3), MAPLE)
		_star(b.center - offset, 4.0 - 1.8 * sin(t * 3), PAPER)
	var frame:Texture2D = b.frame if b.frame!=null else _tex[b.id]
	var local := Rect2(-size * 0.5, size)
	var orientation := Vector2(-1, 1) if b.flip else Vector2.ONE
	if b.mirror:
		for dir in [-1, 1]:
			draw_set_transform(b.center + Vector2(dir * 21, 0), b.lean, orientation)
			draw_texture_rect(_tex[b.id], local, false, Color(0.,1.,1.,.47))
	draw_set_transform(b.center, b.lean, orientation)
	draw_texture_rect(frame, local, false, tint if b.tint==Color.WHITE else b.tint)
	draw_set_transform(Vector2.ZERO)
	if b.mood.mode!="calm" and b.mood.shown==b.mood.mode and not _quiet and b!=_held and b not in _actors and b.prop<0 and b.message_time<=0.:
		_mood_accents(b)
	if b.message_time > 0 and b.icon in ["!", "?", "ha"]:
		return
	if b.sleep:
		var zz := Vector2(b.center.x + size.x * 0.34, b.box.position.y + 2.0 * sin(t * 2))
		_text("z", zz + Vector2(-4, 3), 13, PAPER)
		_text("Z", zz + Vector2(6, -7), 16, PAPER)
	if b.icon != "":
		_icon(b, size, t)


func _mood_accents(b:Buddy) -> void:
	var amount:=b.mood.intensity
	if b.mood.mode=="happy" and b.y>0. and b.motion<=0.:
		# The glints follow the apex of a skip, not a constant particle loop.
		var flare:=smoothstep(0.,10.,b.y)*amount
		for side in [-1,1]:
			var point:=b.center+Vector2(side*(b.box.size.x*.47+5.),b.box.size.y*(-.22+.08*side))
			_star(point,(4.+side)*flare,Color("ffad30"))
			_star(point,(2.45+.7*side)*flare,Color("fff9d7"))
	elif b.mood.mode=="angry":
		# Two short puffs of steam that rise and dissipate behind the head.
		for i in 2:
			var u:=fposmod(b.mood.elapsed*1.08-.26*i,1.65)
			if u>1.:continue
			var fade:=sin(u*PI)*amount
			var point:=Vector2(b.center.x+b.direction*(b.box.size.x*.15-8.*u),b.box.position.y-1.-14.*u)
			var r:=1.6+3.35*u
			draw_circle(point,r+1.4,Color(1.,.54,.36,.29*fade),true,-1.,true)
			draw_circle(point,r,Color(1.,.92,.78,.92*fade),true,-1.,true)
			draw_circle(point-Vector2(r*.58,r*.61),r*.70,Color(1.,.97,.88,.88*fade),true,-1.,true)


func _icon(b: Buddy, size: Vector2, t: float) -> void:
	var direction := b.direction
	if b.center.x < 58:
		direction = 1
	elif b.center.x > _right - 36:
		direction = -1
	var pt := b.center + Vector2(direction * size.x * 0.47, -size.y * 0.32 - sin(4 * t) * 3.0)
	pt.y = maxf(pt.y, 13.0)
	match b.icon:
		"heart":
			for color in [INK, CORAL]:
				var r := 4.9 if color == INK else 3.6
				draw_circle(pt + Vector2(-3.3, -1.0), r, color, true, -1, true)
				draw_circle(pt + Vector2(3.3, -1.0), r, color, true, -1, true)
				draw_colored_polygon(PackedVector2Array([pt - Vector2(r * 1.56, 0), pt + Vector2(r * 1.56, 0), pt + Vector2(0, r * 1.9)]), color)
		"star":
			_star(pt, 9.0, INK)
			_star(pt, 6.8, MAPLE)
			_star(pt + Vector2(-10, -5), 3.0, PAPER)
		"coin":
			Icons.draw(self,"coin",pt,20.,Color.WHITE)
		"note":
			draw_line(pt + Vector2(1, 4), pt + Vector2(1, -8), INK, 3.3, true)
			draw_line(pt + Vector2(0, -7), pt + Vector2(7, -5), INK, 4.3, true)
			_oval(pt + Vector2(-2, 4), Vector2(5.5, 4.5), INK)
			_oval(pt + Vector2(-2, 4), Vector2(3.6, 2.6), CORAL)
		"bubbles":
			for i in 3:
				var travel := fposmod(t * 0.7 + i / 3.0, 1.0)
				var q := pt + Vector2(5.0 * sin(travel * TAU), -travel * 22.0)
				draw_circle(q, 4.3 - travel * 2.2, MINT, true, -1, true)
				draw_circle(q, 4.3 - travel * 2.2, TURQUOISE, false, 1.15, true)
		"food":
			_oval(pt, Vector2(11.0, 8.5), INK)
			_oval(pt, Vector2(9.2, 6.7), PAPER)
			draw_circle(pt, 4.4, Color("ffad30"), true, -1, true)
		"page":
			_round_box(Rect2(pt - Vector2(8, 10), Vector2(16, 20)), INK, 3)
			_round_box(Rect2(pt - Vector2(6.5, 8.5), Vector2(13, 17)), PAPER, 2)
			for i in 3:
				draw_line(pt + Vector2(-4, 4 * i - 4), pt + Vector2(4, 4 * i - 4), TURQUOISE, 1.2)
		"ha": _text("HA" if _english else "哈", pt, 14, MAPLE)
		"!", "?": _text(b.icon, pt + Vector2(-4, 6), 21, MAPLE)


func _round_box(r: Rect2, color: Color, radius: float) -> void:
	var rad := minf(radius, minf(r.size.x, r.size.y) * 0.5)
	draw_rect(Rect2(r.position + Vector2(rad, 0), r.size - Vector2(rad * 2, 0)), color)
	draw_rect(Rect2(r.position + Vector2(0, rad), r.size - Vector2(0, rad * 2)), color)
	for x in [r.position.x + rad, r.end.x - rad]:
		for y in [r.position.y + rad, r.end.y - rad]:
			draw_circle(Vector2(x, y), rad, color, true, -1.0, true)


func _oval(center: Vector2, radius: Vector2, col: Color) -> void:
	draw_set_transform(center, 0, Vector2(1, radius.y / maxf(0.01, radius.x)))
	draw_circle(Vector2.ZERO, radius.x, col, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func _star(pt: Vector2, r: float, col: Color) -> void:
	if r < 0.65:
		return
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(Vector2.from_angle(PI * i / 4.0) * r * (1.0 if i % 2 == 0 else 0.34))
	draw_set_transform(pt)
	draw_colored_polygon(pts, col)
	draw_set_transform(Vector2.ZERO)


func _text(content: String, pos: Vector2, fs: int, color: Color) -> void:
	draw_string_outline(_font, pos.round(), content, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, INK)
	draw_string(_font, pos.round(), content, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _bubble(content: String, x: float, base: float, accent := false) -> void:
	var fs := 13
	var size := Vector2(ceilf(_font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) + 22.0, 27.0)
	var edge:=_width-2. if accent else _right-3.
	var cx := x if _portrait else clampf(x, size.x * 0.5 + 2, edge - size.x * 0.5)
	var y := base if _portrait else maxf(size.y + 2, base)
	var r := Rect2(Vector2(cx - size.x * 0.5, y - size.y).round(), size)
	var fill := MINT if accent else PAPER
	var tip := Vector2(clampf(x, r.position.x + 12, r.end.x - 12), r.end.y)
	draw_colored_polygon(PackedVector2Array([tip - Vector2(8, 2), tip + Vector2(7, -2), tip + Vector2(-2, 6)]), INK)
	_round_box(r, INK, 10)
	_round_box(r.grow(-1.75), fill, 8.25)
	draw_colored_polygon(PackedVector2Array([tip - Vector2(5, 3), tip + Vector2(4, -3), tip + Vector2(-2, 3)]), fill)
	if _portrait:
		# Rasterize lettering at the photograph's resolution.
		var px:=maxi(fs,roundi(fs*scale.x))
		var factor:=float(px)/fs
		draw_set_transform(r.get_center(),0.,Vector2.ONE/factor)
		var width:=r.size.x*factor
		draw_string(_font,Vector2(-.5*width,(_font.get_ascent(px)-_font.get_descent(px))*.5).round(),content,HORIZONTAL_ALIGNMENT_CENTER,width,px,INK)
		draw_set_transform(Vector2.ZERO)
		return
	var baseline := r.get_center().y + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5
	draw_string(_font, Vector2(r.position.x, baseline).round(), content, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, INK)
