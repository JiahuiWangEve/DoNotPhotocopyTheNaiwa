extends RefCounted

signal printed(id: int, fresh: bool)
## Reports the phase which ended, after advancing to the next state.
signal phase_changed(phase: String)

## The simulation has no scene or rendering dependencies. All ids match the sprite atlas.
const FROGS := [
	["奶蛙", "Milkyfrog", "每天准时打卡。工位至今无人认领。", "Clocks in on time. Nobody has ever seen it at its desk."],
	["小奶蛙", "Mini Milkyfrog", "第一次请假，理由是想再长大一点。", "Asked for a day off to grow a little taller."],
	["奶蛋", "Milky Egg", "观察三个月后，我们确认它只是一颗蛋。", "After three months of observation, we can confirm it is an egg."],
	["奶鼠", "Milky Mouse", "失踪的回形针，全在它尾巴上。", "All the missing paper clips are on its tail."],
	["奶粉", "Pink Frog", "拒绝解释自己为什么是粉色的。", "Declines to explain the pink."],
	["奶狗", "Milky Pup", "听到下班两个字，尾巴就会开始打字。", "Its tail starts typing the moment you say 'home time'."],
	["奶豆", "Milky Bean", "曾在键盘缝里独立生活了十七天。", "Lived between two keys for seventeen days."],
	["奶屎", "Milky Poo", "从没见过它移动，但每次都在别的地方。", "Never seen moving. Never in the same place twice."],
	["豆奶", "Soy Milk", "手里的碗是祖传的，里面盛着午休。", "Carries an heirloom bowl full of lunch breaks."],
	["奶鸡", "Milky Rooster", "上班不打鸣，开会时才打。", "Only crows when someone starts a meeting."],
	["奶格玛", "Milky Sigma", "思考了半天，决定再练一组。", "After deep reflection, it chose one more set."],
	["奶猫", "Milky Cat", "负责把文件从桌面推到地上。", "Files all documents under the desk."],
	["奶鱼", "Milky Fish", "在空气里游泳，偶尔浮出水面换水。", "Swims in air. Surfaces occasionally for water."],
	["大耳奶兔", "Lop Bunny", "能听见三间办公室外拆零食的声音。", "Can hear a snack wrapper three offices away."],
	["奶神", "Milk Deity", "无需工牌，靠发光通过门禁。", "Its glow doubles as a security badge."],
	["奶天使", "Milk Angel", "翅膀的主要用途是给复印机散热。", "Uses its wings to cool the copier."],
	["奶跳蛙", "Hopper", "从不走路。地板对它意见很大。", "Refuses to walk. The floor has lodged a complaint."],
	["金奶屎", "Golden Poo", "财务部拒绝把它列为固定资产。", "The accountants refuse to list it as an asset."],
	["deepmilk", "deepmilk", "潜水很久了，等大家到齐才冒泡。", "Lurked in the deep until everyone else showed up."],
	["奶蜗","Milky Snail","等了二十个小时，它说自己已经在跑了。","Twenty hours later, it insists it was sprinting."]
]

const PROPS := [
	["沙发", "Sofa"], ["蹦床", "Trampoline"], ["跑步机", "Treadmill"],
	["饮水机", "Water cooler"], ["电视", "TV"], ["鱼缸", "Fish tank"],
	["纸箱", "Cardboard box"], ["电脑桌", "Workstation"], ["盆栽", "Plant"],
	["落地灯", "Floor lamp"], ["唱片机", "Turntable"], ["咖啡机", "Coffee maker"]
]
const SHOP_PROPS := [0,1,2,5,6,7,8,10,11]
const RETIRED_PROPS := [3,4,9]
const TRAITS := [["普通", "Normal"], ["笑点低", "Giggly"], ["暴脾气", "Grumpy"], ["瞌睡虫", "Sleepy"]]
const TRAIT_COST := 60
const HIDDEN := [14, 15, 17]
# Stable atlas IDs keep 1.x saves and animation lookups compatible.
# Only ACTIVE participates in play. Its order gives the display numbers.
const BREEDABLE := [0,9,15,2,1,7,6,16,5,14,3,13,17,11]
const REWARD := 18
const SNAIL := 19
const PATIENCE := 20
const ACTIVE := [0,9,15,2,1,7,6,16,5,14,3,13,17,11,REWARD,SNAIL]
const MAX_CAST := 10
const MAX_WALK_CAST := 20
const MAX_ROAM_CAST := 100
const MAX_PLAY_CAST := MAX_ROAM_CAST
const DEFAULT_ROAM_LIMIT := 10
const DEFAULT_LIMIT := 5
const MAX_FURNITURE := 8
const FURNITURE_STEP := 20
const FOCUS_COST := 25
const ALBUM_COST := 40
const PLAYGROUND_COST := 25
const SAVE_VERSION := 9
var study_book:=preload("res://scripts/study_book.gd").new()
const SPACES := [0,1,3]
const SPACE_PRICES := {0:10, 1:0, 3:30}
const Mail = preload("res://scripts/inbox.gd")
const REGULAR_SECONDS := 60.0 * 60.0
const DISCOVERY_SECONDS := [60., 60., 60., 600., 1200., 1800.]
const FRESH_COINS := 20
const REPEAT_COINS := 32
const ENCOUNTER_COINS := 10
const RUSH_SECONDS := 900.
const RUSH_SECONDS_PER_COIN := 30.
const FOCUS_INTERVAL := 300.
const FOCUS_ADVANCE := 60.
const FOCUS_COINS := 2
const STARTERS := [0,9]
const OFFLINE_LIMIT := 8.0 * 3600.0
const DEBUG_RATES := [30, 120, 600]

# First listed path for a child is its basic clue. Keys are unordered,
# including doubles. Unlisted pairs can only pass on one of their parents.
const PAIRS := [
	[0,9,15,"把奶鸡的翅膀借给奶蛙。","A frog borrows a pair of wings."],
	[9,9,2,"两只鸡认真讨论了一下谁先来。","Two roosters settle the chicken-or-egg debate."],
	[0,0,1,"原样太占地方，缩小一号。","Same frog, travel size."],
	[0,2,7,"奶蛙把原料吃了。","The frog ate the ingredients."],
	[2,2,6,"两个蛋黄，浓缩成一粒。","Two yolks, condensed into a bean."],
	[6,6,16,"两粒豆子在机器里弹个不停。","The beans will not stop bouncing."],
	[7,7,5,"香味太浓，隔壁的奶狗自己跑来了。","The smell brought the pup next door."],
	[0,15,14,"奶蛙一脚踏进了光里。","One small step into the light."],
	[1,6,3,"小奶蛙的豆子被谁偷偷搬走了？","Who stole the little frog’s bean?"],
	[9,15,13,"翅膀装在了头顶。","The wings landed on top of the head."],
	[7,14,17,"镀了一层神圣的金光。","A most unexpected object of worship."],
	[3,3,11,"两只奶鼠吵醒了天敌。","Two mice woke their natural enemy."],
	# Eight alternate paths. A recipe must lead to a third species.
	[1,1,6,"小号再缩一号，缩成了豆。","Mini, then miniature."],
	[2,6,3,"蛋和豆一起放进粮仓，招来了偷吃的奶鼠。","An egg and a bean lure a hungry mouse."],
	[0,13,16,"奶蛙跟兔子学会了连蹦。","The bunny taught the frog to hop."],
	[1,15,13,"小奶蛙把天使的翅膀戴在了头顶。","The little frog wears its wings as ears."],
	[15,15,14,"一对天使，凑够了神力。","Two angels pooled their powers."],
	[7,15,17,"净化失败，意外镀了层金。","Purification failed. Gilding succeeded."],
	[3,5,11,"奶狗拿耗子，奶猫来抢活了。","A cat came to reclaim the pup’s mouse-catching job."],
	[17,17,5,"镀了两层金，也瞒不过奶狗的鼻子。","Even gold cannot fool that nose."]
]
var _by_pair := {}
var _routes := {}
var migrated := false
var refunded := 0
var reward_pending := false
var snail_pending:=false

var data: Dictionary
# These controls are session-only. Save copier work in ordinary machine seconds.
var debug_enabled := false
var debug_rate := 120
var _path := ""
var _backup_used := false
var _rng := RandomNumberGenerator.new()
var _tz_seconds := 0

func _init() -> void:
	_tz_seconds = Time.get_time_zone_from_system().bias * 60
	for route in PAIRS:
		_by_pair[pair_key(route[0],route[1])]=route
		if not _routes.has(route[2]): _routes[route[2]]=[]
		_routes[route[2]].append(route)
	data = _new_save()

func _new_save() -> Dictionary:
	var d := {
		"version": SAVE_VERSION, "saved_at": 0.0, "lang": "zh", "coins": 35, "total": 0,
		"counts": [], "seen": [], "touches": [], "recipes": [], "last_id": 0, "encounters": {},
		"spaces": [1], "inbox": [],
		"source": 0, "partner": 9, "mode": 1, "tried": {}, "progress": 0.0, "auto_print": true,
		"other_progress": 0.0, "patient_jobs":0, "boosted_hour":false, "rush_count": 0, "quick_rush_count": 0, "focus_credit": 0.0, "banked_seconds": 0.0,
		"focus_owned": false, "album_owned": false, "playground_owned": false, "owned": [8], "placed": [8], "traits": {},
		"passive": 0.0, "focus_min": 25, "short_min": 5, "long_min": 15,
		"study":{}, "studies":[], "companions":{}, "phase_duration":0,
		"auto_next": false, "overtime": true, "phase": "idle", "remaining": 0.0,
		"paused": false, "rounds": 0, "days": {}, "focus_sessions": {}, "focus_day": "", "ui": {}
	}
	for i in FROGS.size():
		d.counts.append(1 if i in STARTERS else 0)
		d.touches.append(0)
		d.seen.append(Time.get_date_string_from_system() if i in STARTERS else "")
		d.recipes.append([])
	_restore_space(d.ui)
	_restore_furniture(d)
	return d

func _pick(row: Array, column := 0) -> String:
	return row[column + (1 if data.lang == "en" else 0)]

func name_of(id: int) -> String:
	return _pick(FROGS[id])

func bio(id: int) -> String:
	return _pick(FROGS[id], 2)

func prop_name(i: int) -> String:
	return _pick(PROPS[i])

func trait_name(trait_id: int) -> String:
	return _pick(TRAITS[trait_id]) if trait_id >= 0 and trait_id < TRAITS.size() else ""

func has_trait(id: int, trait_id: int) -> bool:
	if id not in ACTIVE or data.counts[id] <= 0: return false
	if trait_id == 0: return true
	return trait_id > 0 and trait_id < TRAITS.size() and data.traits.has("%d/%d"%[id,trait_id])

func buy_trait(id: int, trait_id: int) -> bool:
	if id not in ACTIVE or data.counts[id] <= 0 or trait_id <= 0 or trait_id >= TRAITS.size(): return false
	if data.coins < TRAIT_COST or has_trait(id, trait_id): return false
	data.coins -= TRAIT_COST
	data.traits["%d/%d"%[id,trait_id]] = true
	return true

func pair_key(a:int,b:int) -> String:
	return "%d/%d"%[mini(a,b),maxi(a,b)]

func recipe(a:int,b:int) -> Array:
	return _by_pair.get(pair_key(a,b),[])

func suggest(a:int,b:int) -> int:
	if a not in BREEDABLE or b not in BREEDABLE:return -1
	var match_pair:=recipe(a,b)
	if not match_pair.is_empty(): return match_pair[2]
	return a if a==b else -1

func preview() -> int:
	return data.source if data.mode==0 else suggest(data.source,data.partner)

func pair_caption(a:int,b:int) -> String:
	if data.mode==0: return _pick(["照着原样再印一只。","One exact copy."])
	var route:=recipe(a,b)
	if not route.is_empty():return _pick(route,3)
	if a==b:return _pick(["这对会生出同种成员。","The offspring will be the same species."])
	return _pick(["随亲本之一，各有一半机会。","An even chance of either parent."])

func can_pair(a:int,b:int) -> bool:
	return a in BREEDABLE and b in BREEDABLE and data.counts[a]>0 and data.counts[b]>0

func route_for(id:int)->Array:
	if id not in BREEDABLE or id in STARTERS:return []
	var saved:Array=data.recipes[id]
	if saved.size()==2 and suggest(saved[0],saved[1])==id:return saved
	var routes:Array=_routes.get(id,[])
	for route in routes:
		if can_pair(route[0],route[1]):return [route[0],route[1]]
	return [routes[0][0],routes[0][1]] if not routes.is_empty() else []

func hint(id:int) -> String:
	if id==SNAIL:return _pick(["时间奖励","Time reward"])
	if id==REWARD:return _pick(["全收集奖励","Collection reward"])
	var path:=route_for(id)
	if path.is_empty():return _pick(["初始成员","Starter"])
	return "%s  ×  %s"%[name_of(path[0]),name_of(path[1])]

func set_pair(a:int,b:int) -> bool:
	return set_job(a,b,1)

func set_job(a:int,b:int,mode:int) -> bool:
	if mode==0:
		# A clone has only one source. Keep a legal B slot parked for pairing.
		if a not in ACTIVE or data.counts[a]<=0:return false
		if b not in BREEDABLE or data.counts[b]<=0:b=9
	elif mode!=1 or not can_pair(a,b):return false
	var was_short:=duration()<REGULAR_SECONDS
	data.source=a
	data.partner=b
	data.mode=mode
	# The introductory discount applies only to discoveries. Store the two
	# queues separately so a near-complete 60s job cannot fund a 60min clone.
	if was_short!=(duration()<REGULAR_SECONDS):
		var parked:float=data.progress
		data.progress=data.other_progress
		data.other_progress=parked
	return true

func next_pair() -> bool:
	# Prefer undiscovered species, then untouched recipes, then other known pairs.
	var tiers:=[[],[],[]]
	var here:=pair_key(data.source,data.partner)
	for pair in PAIRS:
		if not can_pair(pair[0],pair[1]):continue
		var key:=pair_key(pair[0],pair[1])
		var tier:=0 if data.counts[pair[2]]==0 else (1 if not data.tried.has(key) else 2)
		tiers[tier].append(pair)
	for pool in tiers:
		if pool.is_empty():continue
		var current: int=pool.find(recipe(data.source,data.partner)) if data.mode==1 else -1
		var entry:Array=pool[(current+1)%pool.size()]
		if current>=0 and pool.size()==1 and here==pair_key(entry[0],entry[1]):continue
		return set_pair(entry[0],entry[1])
	return false

func price(i: int) -> int:
	if i == 8 or i not in SHOP_PROPS: return 0
	var cost := FURNITURE_STEP
	for prop in SHOP_PROPS:
		if prop != 8 and prop in data.owned: cost += FURNITURE_STEP
	return cost

func buy(i: int) -> bool:
	if i not in SHOP_PROPS or i in data.owned: return false
	var cost := price(i)
	if data.coins < cost: return false
	data.coins -= cost
	data.owned.append(i)
	return true

func unlock(key: String) -> bool:
	if key not in ["focus", "album", "playground"]:
		return false
	var flag := key + "_owned"
	var cost:int={"focus":FOCUS_COST,"album":ALBUM_COST,"playground":PLAYGROUND_COST}[key]
	if data[flag] or data.coins < cost:
		return false
	data.coins -= cost
	data[flag] = true
	Mail.post(data,"tool",-1,key)
	return true

func has_space(space:int) -> bool:
	return space in SPACES and space in data.spaces

func space_price(space:int) -> int:
	return SPACE_PRICES.get(space,0)

func unlock_space(space:int) -> bool:
	if space not in SPACES or has_space(space) or data.coins < space_price(space):
		return false
	data.coins -= space_price(space)
	data.spaces.append(space)
	Mail.post(data,"space",space)
	return true

func discover_encounter(kind:String) -> bool:
	# Presence means the reward was paid. The flag becomes true only once
	# the first photo is on disk, possibly long after this discovery.
	if kind.is_empty() or data.encounters.has(kind):return false
	data.encounters[kind]=false
	data.coins+=ENCOUNTER_COINS
	Mail.post(data,"encounter",-1,kind,ENCOUNTER_COINS)
	return true

func _discovery_duration() -> float:
	var known:=0
	for id in BREEDABLE:
		if data.counts[id]>0:known+=1
	var step:=maxi(0,known-STARTERS.size())
	return DISCOVERY_SECONDS[step] if step<DISCOVERY_SECONDS.size() else REGULAR_SECONDS

func duration() -> float:
	var child:=preview()
	if child>=0 and data.counts[child]==0:
		return _discovery_duration()
	return REGULAR_SECONDS

func rush_price() -> int:
	var seconds:=duration()
	var amount:=clampf(seconds-data.progress,0.,RUSH_SECONDS)
	# Each queue keeps its own price while its progress is parked.
	var purchases:int=data.quick_rush_count if seconds<REGULAR_SECONDS else data.rush_count
	# Double each 30-second unit, including a prorated final purchase.
	return ceili(amount/RUSH_SECONDS_PER_COIN) * (1 << purchases)

func rush() -> bool:
	var cost:=rush_price()
	if cost<=0 or data.coins<cost:return false
	var seconds:=duration()
	data.coins-=cost
	if seconds<REGULAR_SECONDS:data.quick_rush_count+=1
	else:data.rush_count+=1
	# A purchase affects this job only, even if it is paused or almost done.
	data.progress=minf(seconds,data.progress+RUSH_SECONDS)
	_settle_jobs(false,Time.get_unix_time_from_system())
	return true

func copy_speed() -> float:
	return float(debug_rate) if debug_enabled and debug_rate in DEBUG_RATES else 1.0

func copy_seconds_left() -> float:
	return maxf(0.0, duration() - data.progress) / copy_speed()

func _settle_jobs(offline:bool,when:float) -> void:
	var seconds:=duration()
	while data.progress>=seconds-1e-8:
		data.progress=maxf(0.,data.progress-seconds)
		if seconds<REGULAR_SECONDS:
			# The next result of this same recipe will be a repeat.
			data.quick_rush_count=0
			data.progress+=data.other_progress
			data.other_progress=0.
		else:
			if data.rush_count==0 and not data.boosted_hour and data.patient_jobs<PATIENCE:
				data.patient_jobs+=1
				if data.patient_jobs==PATIENCE and data.counts[SNAIL]==0:
					data.counts[SNAIL]=1
					data.seen[SNAIL]=_day(when)
					snail_pending=true
					Mail.post(data,"gift",SNAIL,"",0,when)
			data.boosted_hour=false
			data.rush_count=0
		_copy(offline,when)
		seconds=duration()

func _copy(offline: bool, when: float) -> void:
	var id:=preview()
	if id<0:id=data.source if _rng.randf()<0.5 else data.partner
	if data.mode==1 and not recipe(data.source,data.partner).is_empty():
		data.tried[pair_key(data.source,data.partner)]=true
	var fresh: bool = data.counts[id] == 0
	if fresh:
		data.seen[id] = _day(when)
		data.recipes[id] = [data.source, data.partner]
	data.counts[id] += 1
	data.last_id = id
	data.total += 1
	var earned := FRESH_COINS if fresh else REPEAT_COINS
	data.coins += earned
	# Offline copies share one receipt. Keep each first meeting as well.
	if fresh or not offline:
		Mail.post(data,"fresh" if fresh else "repeat",id,"",earned,when)
	if fresh: _sync_reward(when)
	if not offline:
		printed.emit(id, fresh)

func _sync_reward(when:float) -> void:
	# Only the first whale is a gift. Later copies are ordinary paid jobs.
	for id in BREEDABLE:
		if data.counts[id]<=0:
			data.counts[REWARD]=0
			data.seen[REWARD]=""
			data.touches[REWARD]=0
			return
	if data.counts[REWARD]==0:
		data.counts[REWARD]=1
		reward_pending=true
		data.seen[REWARD]=_day(when)
		Mail.post(data,"gift",REWARD,"",0,when)
	elif data.seen[REWARD].is_empty():
		data.seen[REWARD]=_day(when)

func _day(timestamp: float) -> String:
	return Time.get_date_string_from_unix_time(floori(timestamp) + _tz_seconds)

func _focus_log(start: float, elapsed: float) -> void:
	# Store seconds, splitting sessions at local midnight.
	while elapsed > 0.0:
		var portion := minf(elapsed, 86400.0 - fposmod(start + _tz_seconds, 86400.0))
		var date := _day(start)
		data.days[date] = float(data.days.get(date, 0.0)) + portion
		# One row per session per local day. Pause/resume and overtime keep
		# the row open, but only time credited above is accumulated.
		if data.focus_day != date:
			data.focus_day = date
			if not data.focus_sessions.has(date):data.focus_sessions[date] = []
			data.focus_sessions[date].append([floori(fposmod(start + _tz_seconds, 86400.0)), 0.0])
		var row:Array = data.focus_sessions[date].back()
		row[1] += portion
		elapsed -= portion
		start += portion

func week() -> Array:
	var today := Time.get_unix_time_from_system()
	var result := []
	for day in range(6, -1, -1):
		var seconds := float(data.days.get(_day(today - day * 86400.0), 0.0))
		result.append(floori((seconds + 0.001) / 60.0))
	return result

func _phase(phase: String, minutes: int) -> void:
	if not data.focus_owned and phase != "idle": return
	if phase != "extra":data.focus_day = ""
	data.phase = phase
	data.paused = false
	data.phase_duration=minutes*60
	data.remaining = float(minutes) * 60.0

func _local_time(when:float)->float:
	return (when if when>0. else Time.get_unix_time_from_system())+_tz_seconds

func start_focus(when:=0.) -> void:
	if not data.focus_owned:return
	study_book.undo.clear()
	study_book.begin(data,_local_time(when))
	_phase("focus", data.focus_min)

func start_break() -> void:
	if not data.focus_owned:return
	study_book.undo.clear()
	if data.phase!="focus" and data.rounds > 0 and data.rounds % 4 == 0:
		_phase("long", data.long_min)
	else:
		_phase("short", data.short_min)

func stop_timer(manual:=true,when:=0.) -> void:
	study_book.finish(data,_local_time(when),manual)
	_phase("idle", 0)

func skip_timer() -> void:
	match data.phase:
		"focus","extra":start_break()
		"short","long","ready":start_focus()

func _finish_phase(offline: bool, when: float = 0.) -> void:
	var finished: String = data.phase
	Mail.post(data,"focus" if finished=="focus" else "break",-1,"",0,when)
	if finished == "focus":
		data.rounds += 1
		if not data.study.is_empty():data.study.rounds+=1
		if data.auto_next and not offline:
			if data.rounds%4==0:_phase("long",data.long_min)
			else:_phase("short",data.short_min)
		elif data.overtime and not data.auto_next:
			_phase("extra",0)
		else:stop_timer(false,when)
	elif data.auto_next and not offline:
		start_focus(when)
	elif data.overtime and not data.auto_next:
		_phase("ready",0)
	else:stop_timer(false,when)
	if not offline:
		phase_changed.emit(finished)

func _advance(seconds: float, offline: bool, now: float, allow_debug := true) -> void:
	if not is_finite(seconds) or seconds <= 0.0:
		return
	var remaining := seconds
	var rate := 1.0 if offline or not allow_debug else copy_speed()
	# Only playing time advances the copier. Earned focus credits can wait
	# until a paused job resumes, but are never multiplied by debug speed.
	if data.auto_print and data.banked_seconds>0.:
		data.progress+=data.banked_seconds
		data.banked_seconds=0.
		_settle_jobs(offline,now-seconds)
	while remaining > 0.0:
		var running: bool = data.focus_owned and not data.paused and data.phase not in ["idle","ready"] and not (offline and data.phase=="extra")
		var timed: bool = running and data.phase != "extra"
		var working:bool=running and (data.phase=="focus" or (data.phase=="extra" and not offline))
		var printing: bool = data.auto_print
		var chunk := remaining
		var machine_time := duration()
		if printing:
			chunk = minf(chunk, maxf(0.0, machine_time - data.progress) / rate)
		if timed:
			chunk = minf(chunk, maxf(0.0, data.remaining))
		if working:
			chunk=minf(chunk,FOCUS_INTERVAL-data.focus_credit)
		if running:
			data.remaining += -chunk if timed else chunk
		if printing:
			if rate>1. and machine_time==REGULAR_SECONDS and chunk>0.:data.boosted_hour=true
			data.progress += chunk * rate
		if not data.study.is_empty():
			if working:study_book.add(data,"work",chunk)
			elif data.paused:study_book.add(data,"pause",chunk)
			elif data.phase in ["short","long","ready"]:study_book.add(data,"rest",chunk)
		if working:
			_focus_log(now - remaining, chunk)
			data.focus_credit+=chunk
			if data.focus_credit>=FOCUS_INTERVAL-1e-9:
				data.focus_credit=maxf(0.,data.focus_credit-FOCUS_INTERVAL)
				data.coins+=FOCUS_COINS
				if not data.study.is_empty():data.study.coins+=FOCUS_COINS
				if printing: data.progress+=FOCUS_ADVANCE
				else: data.banked_seconds+=FOCUS_ADVANCE
		data.passive += chunk
		if data.passive >= 60.0 - 1e-9:
			var earned := floori((data.passive + 1e-9) / 60.0)
			data.passive = maxf(0.0, data.passive - float(earned) * 60.0)
			data.coins += earned
		remaining -= chunk
		if printing and data.progress >= machine_time - 1e-8:
			_settle_jobs(offline, now - remaining)
		if timed and data.remaining <= 1e-9:
			_finish_phase(offline,now-remaining)

func tick(seconds: float, allow_debug := true) -> void:
	_advance(seconds, false, Time.get_unix_time_from_system(), allow_debug)

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed := JSON.new()
	if parsed.parse(FileAccess.get_file_as_string(path)) != OK or not parsed.data is Dictionary:
		return {}
	var saved: Dictionary = parsed.data
	if not saved.get("counts") is Array or saved.counts.is_empty():
		return {}
	return saved

func _ids(values: Array, allowed: Array, limit: int, allow_duplicates := false) -> Array:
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
		0:return MAX_WALK_CAST
		3:return MAX_ROAM_CAST
		-1:return MAX_PLAY_CAST
	return MAX_CAST

func _cast_limit(value: Variant, fallback: int, space:=1) -> int:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or value != int(value): return clampi(fallback,1,cast_limit_for(space))
	return clampi(int(value), 1, cast_limit_for(space))

func _restore_space(ui: Dictionary) -> void:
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

func _furniture_positions(raw:Variant, owned:Array, space:int) -> Dictionary:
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

func _restore_furniture(d:Dictionary, version:=SAVE_VERSION) -> void:
	# Only inactive layouts live in this map. The current layout stays in
	# placed and furniture_positions so a direct replacement also persists.
	var ui:Dictionary=d.ui
	var saved:Dictionary=ui.furniture_layouts if version>=6 and ui.get("furniture_layouts") is Dictionary else {}
	var positions:Variant=ui.get("furniture_positions")
	d.placed=_ids(d.placed,d.owned,MAX_FURNITURE,true)
	ui.furniture_positions=_furniture_positions(positions,d.owned,ui.space)
	# The full-screen playground borrows the inventory, never a desktop layout.
	var play:Dictionary=ui.playground_layout if ui.get("playground_layout") is Dictionary else {}
	ui.playground_layout={
		"placed":_ids(play.placed if play.get("placed") is Array else [],d.owned,MAX_FURNITURE,true),
		"positions":_furniture_positions(play.get("positions"),d.owned,3)
	}
	ui.furniture_layouts={}
	for space in SPACES:
		if space==ui.space:continue
		var key:=str(space)
		var entry:Dictionary=saved[key] if saved.get(key) is Dictionary else {}
		var placed:Array=entry.placed if entry.get("placed") is Array else d.placed
		ui.furniture_layouts[key]={
			"placed":_ids(placed,d.owned,MAX_FURNITURE,true),
			"positions":_furniture_positions(entry.get("positions",positions),d.owned,space)
		}

func switch_space(space:int) -> bool:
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

func _restore_traits(version:int) -> void:
	# Only keep purchases for discovered species and recognised personalities.
	var owned := {}
	for id in ACTIVE:
		if data.counts[id] <= 0: continue
		for trait_id in range(1, TRAITS.size()):
			var key := "%d/%d"%[id,trait_id]
			if data.traits.get(key) is bool and data.traits[key]: owned[key] = true
	data.traits = owned
	var ui: Dictionary = data.ui
	if not ui.get("cast") is Array:
		ui.erase("cast")
		ui.erase("cast_traits")
		return
	var old_traits: Array = ui.cast_traits if ui.get("cast_traits") is Array else []
	# Old saves had no large reserve. The visible layout never trims a v6 roster.
	var roster_capacity:=MAX_ROAM_CAST if version>=6 else MAX_CAST
	var cast: Array = []
	var cast_traits: Array = []
	for slot in ui.cast.size():
		var value: Variant = ui.cast[slot]
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value != int(value): continue
		var id := int(value)
		if not has_trait(id,0) or cast.count(id)>=data.counts[id]: continue
		# Index the original arrays together before removing invalid members.
		var chosen: Variant = old_traits[slot] if slot < old_traits.size() else 0
		var trait_id := 0
		if typeof(chosen) in [TYPE_INT,TYPE_FLOAT] and chosen == int(chosen) and has_trait(id,int(chosen)):
			trait_id = int(chosen)
		cast.append(id)
		cast_traits.append(trait_id)
		if cast.size()>=roster_capacity:break
	ui.cast = cast
	ui.cast_traits = cast_traits

func _restore(saved: Dictionary) -> void:
	# JSON decodes numbers as floats. Restore scalar and indexed ids as ints.
	for key in data:
		if not saved.has(key):
			continue
		var v: Variant = saved[key]
		if typeof(data[key]) == TYPE_INT and typeof(v) in [TYPE_FLOAT, TYPE_INT]:
			data[key] = maxi(0, int(v))
		elif typeof(data[key]) == TYPE_FLOAT and typeof(v) in [TYPE_FLOAT, TYPE_INT]:
			data[key] = maxf(0.0, float(v))
		elif typeof(v) == typeof(data[key]) and key not in ["counts", "seen", "touches", "recipes"]:
			data[key] = v
	for key in ["counts", "seen", "touches", "recipes"]:
		if not saved.get(key) is Array:
			continue
		for i in ACTIVE:
			if i >= saved[key].size(): continue
			var value: Variant = saved[key][i]
			if key == "seen" and value is String:
				data.seen[i] = value
			elif key == "recipes" and value is Array and value.size() == 2:
				if typeof(value[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(value[1]) in [TYPE_INT, TYPE_FLOAT]:
					if int(saved.get("version",1))>=2:
						var a:=int(value[0])
						var b:=int(value[1])
						if a in ACTIVE and b in ACTIVE and suggest(a,b)==i:
							data.recipes[i]=[a,b]
			elif key in ["counts", "touches"] and typeof(value) in [TYPE_INT, TYPE_FLOAT]:
				data[key][i] = maxi(0, int(value))
	for id in STARTERS:
		data.counts[id]=maxi(1,data.counts[id])
		if data.seen[id].is_empty():data.seen[id]=Time.get_date_string_from_system()
	var old_version:=int(saved.get("version",1))
	data.patient_jobs=mini(data.patient_jobs,PATIENCE)
	if data.counts[SNAIL]>0:data.patient_jobs=PATIENCE
	Mail.restore(data,ACTIVE,SPACES)
	# Restore the gift and any copies before validating traits and cast slots.
	_sync_reward(Time.get_unix_time_from_system())
	# Only pre-shop saves are eligible for a copier upgrade refund.
	migrated=old_version<4
	data.version=SAVE_VERSION
	var legacy_seconds:=900.
	if migrated:
		var raw_level: Variant = saved.get("level", 0)
		var tier := clampi(int(raw_level), 0, 2) if typeof(raw_level) in [TYPE_INT, TYPE_FLOAT] else 0
		refunded = [0, 75, 265][tier]
		data.coins += refunded
		legacy_seconds=[1200.,1080.,900.][tier]
		# Never interrupt a session already underway at the time of upgrade.
		data.focus_owned = data.phase in ["focus", "short", "long", "extra"]
		data.album_owned = false
	for key in data.tried.keys():
		if not _by_pair.has(key):data.tried.erase(key)
	for kind in data.encounters.keys():
		if not kind is String or kind.is_empty() or not data.encounters[kind] is bool:
			data.encounters.erase(kind)
	_restore_space(data.ui)
	# Before v7 all desktop layouts were included. Preserve their access
	# independently of the full-screen playground purchase.
	data.spaces=SPACES.duplicate() if old_version<7 else _ids(data.spaces,SPACES,SPACES.size())
	for space in [1,data.ui.space]:
		if space not in data.spaces:data.spaces.append(space)
	_restore_traits(old_version)
	if data.ui.has("stories"):
		data.ui.stories = _ids(data.ui.stories,range(20),20) if data.ui.stories is Array else []
	if data.last_id not in ACTIVE or data.counts[data.last_id]==0: data.last_id=0
	if data.source not in ACTIVE or data.counts[data.source]==0 or (data.source not in BREEDABLE and data.mode!=0):
		data.source=0
	if old_version<2:
		# Version 1 used [source, operation], not [parent, parent].
		data.partner=9
		data.mode=1 if data.mode!=0 else 0
		if data.mode==1 and recipe(data.source,9).is_empty():
			for pair in PAIRS:
				if data.source in [pair[0],pair[1]] and can_pair(pair[0],pair[1]):
					data.partner=pair[0] if pair[1]==data.source else pair[1]
					break
	if data.mode not in [0,1]:data.mode=1
	if data.partner not in BREEDABLE or data.counts[data.partner]==0:data.partner=9
	for key in ["focus_min", "short_min", "long_min"]:
		data[key] = clampi(data[key], 1, 240)
	if not data.focus_owned or data.phase not in ["focus", "short", "long", "extra","ready"]:
		_phase("idle",0)
	if old_version<9:
		data.overtime=not data.auto_next
		data.phase_duration=60*int(data.short_min if data.phase=="short" else data.long_min if data.phase=="long" else data.focus_min)
	for key in data.companions.keys():
		var value:Variant=data.companions[key]
		if not key is String or not key.is_valid_int() or int(key) not in ACTIVE or typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value<0.:data.companions.erase(key)
	data.owned = _ids(data.owned, range(PROPS.size()), PROPS.size())
	if 8 not in data.owned:
		data.owned.append(8)
	_restore_furniture(data,old_version)
	var seconds:=duration()
	# Versions 5 and above already use the two queues and focus credits.
	if old_version<5:
		if data.total<3:legacy_seconds=[35.,70.,120.][data.total]
		data.progress=data.progress/legacy_seconds*seconds
		data.other_progress=0.
		data.rush_count=0
		data.focus_credit=0.
		data.banked_seconds=0.
	else:
		# The count follows the regular queue even while a quick job is active.
		# A fourth full rush would already have completed an hour-long job.
		if not saved.has("rush_count") and saved.get("rush_used") == true:
			data.rush_count=1
		data.rush_count=mini(data.rush_count,ceili(REGULAR_SECONDS/RUSH_SECONDS)-1)
	data.progress = minf(data.progress, seconds)
	var alternate:=REGULAR_SECONDS if seconds<REGULAR_SECONDS else _discovery_duration()
	data.other_progress=minf(data.other_progress,alternate)
	var quick_seconds:=minf(seconds,alternate)
	data.quick_rush_count=mini(data.quick_rush_count,ceili(quick_seconds/RUSH_SECONDS)-1) if quick_seconds<REGULAR_SECONDS else 0
	if seconds==REGULAR_SECONDS and alternate==REGULAR_SECONDS:data.other_progress=0.
	data.focus_credit=fmod(data.focus_credit,FOCUS_INTERVAL) if data.focus_owned else 0.
	if not data.focus_owned:data.banked_seconds=0.
	data.passive = fmod(data.passive, 60.0)
	_restore_focus_history()

func _restore_focus_history() -> void:
	for date in data.days.keys():
		var seconds:Variant = data.days[date]
		if typeof(seconds) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(seconds) or seconds <= 0 or not _valid_day(date):
			data.days.erase(date)
	for date in data.focus_sessions.keys():
		var rows:Variant = data.focus_sessions[date]
		if rows is Array and data.days.has(date):
			var clean := []
			for row in rows:
				if not row is Array or row.size()!=2:continue
				if typeof(row[0]) not in [TYPE_INT, TYPE_FLOAT] or typeof(row[1]) not in [TYPE_INT, TYPE_FLOAT]:continue
				if row[0]>=0 and row[0]<86400 and is_finite(row[1]) and row[1]>0:clean.append([int(row[0]),float(row[1])])
			if not clean.is_empty():
				data.focus_sessions[date]=clean
				continue
		data.focus_sessions.erase(date)
	if data.phase not in ["focus","extra"] or not data.focus_sessions.has(data.focus_day):
		data.focus_day=""
	study_book.restore(data,_local_time(data.saved_at))

static func _valid_day(date:String)->bool:
	if date.length()!=10:return false
	var y:=int(date.left(4))
	var m:=int(date.substr(5,2))
	var day:=int(date.right(2))
	if y<1 or m<1 or m>12 or day<1 or day>31:return false
	var first:=Time.get_unix_time_from_datetime_dict({"year":y,"month":m,"day":1})
	return Time.get_date_string_from_unix_time(first+(day-1)*86400)==date

func setup(path: String = "user://milkyfrog.json") -> int:
	migrated = false
	refunded = 0
	reward_pending = false
	snail_pending=false
	debug_enabled = false
	debug_rate = 120
	_path = path
	_backup_used = false
	study_book.undo.clear()
	data = _new_save()
	if path.is_empty():
		return 0
	var saved := _read(path)
	if saved.is_empty():
		saved = _read(path + ".new")
		if saved.is_empty():
			saved = _read(path + ".bak")
		_backup_used = true
	if saved.is_empty():
		return 0
	_restore(saved)
	var now := Time.get_unix_time_from_system()
	var elapsed := clampf(now - data.saved_at, 0.0, OFFLINE_LIMIT) if data.saved_at > 0 else 0.0
	var before: int = data.total
	var balance: int = data.coins
	var phase: String = data.phase
	# A closed app can finish the current session, but cannot start new ones.
	_advance(elapsed, true, now)
	if data.total>before:
		Mail.post(data,"away",data.last_id,"",data.coins-balance,now,data.total-before)
	if reward_pending or int(saved.get("version",1))<SAVE_VERSION or data.total != before or data.phase != phase or _backup_used:
		save()
	return data.total - before

enum ResetResult { DONE, REFUSED, WRITE_FAILED, CLEANUP_FAILED }

# Only remove photos referenced by this profile. A user can keep other files
# in the album folder, and entries imported from a save are untrusted paths.
func _collect_photos(saved:Dictionary, files:Dictionary) -> void:
	var ui:Variant=saved.get("ui")
	if not ui is Dictionary or not ui.get("album") is Array: return
	for shot in ui.album:
		if not shot is Dictionary or not shot.get("file") is String: continue
		var leaf:String=shot.file
		if leaf.length()!=17 or not leaf.ends_with(".png"): continue
		var stamp:=leaf.left(13)
		if stamp.is_valid_int() and str(int(stamp))==stamp and int(stamp)>0:
			files[leaf]=true

func reset_progress() -> ResetResult:
	if not debug_enabled: return ResetResult.REFUSED
	var previous:=data
	var fresh:=_new_save()
	for key in ["lang","focus_min","short_min","long_min","auto_next","overtime"]:
		fresh[key]=previous[key]
	fresh.auto_print=false
	var ui:Dictionary={}
	for key in ["scale","space","limit","limits","play_limit","hide_ui","screen","mute","fullscreen","quiet","newpet","behind","x","y","windows"]:
		if previous.ui.has(key):ui[key]=previous.ui[key]
	_restore_space(ui)
	fresh.ui=ui
	if ui.space!=1:fresh.spaces.append(ui.space)
	ui.merge({"cast":STARTERS.duplicate(),
		"panel":true,"album":[],"stories":[],"furniture_positions":{}})
	_restore_furniture(fresh)
	ui.cast_traits = []
	ui.cast_traits.resize(ui.cast.size())
	ui.cast_traits.fill(0)
	var photos:={}
	var path:=""
	if not _path.is_empty():
		path=ProjectSettings.globalize_path(_path)
		_collect_photos(previous,photos)
		for suffix in ["",".new",".bak"]:
			_collect_photos(_read(path+suffix),photos)
	data=fresh
	# The new save must be durable before we discard any album files.
	if not path.is_empty() and not save():
		data=previous
		return ResetResult.WRITE_FAILED
	migrated=false
	refunded=0
	reward_pending=false
	snail_pending=false
	study_book.undo.clear()
	if path.is_empty(): return ResetResult.DONE
	var failed:=false
	for suffix in [".bak",".new"]:
		var file:String=path+suffix
		if FileAccess.file_exists(file) and DirAccess.remove_absolute(file)!=OK:failed=true
	var album:=path.get_base_dir().path_join("album")
	var parent:=DirAccess.open(path.get_base_dir())
	if parent==null or parent.is_link("album"):
		if not photos.is_empty():failed=true
	else:
		for leaf in photos:
			var file:=album.path_join(leaf)
			if FileAccess.file_exists(file) and DirAccess.remove_absolute(file)!=OK:failed=true
	return ResetResult.CLEANUP_FAILED if failed else ResetResult.DONE

func save() -> bool:
	if _path.is_empty():
		return false
	_tz_seconds = Time.get_time_zone_from_system().bias * 60
	data.saved_at = Time.get_unix_time_from_system()
	var path := ProjectSettings.globalize_path(_path)
	var staging := path + ".new"
	var file := FileAccess.open(staging, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		return false
	if not _backup_used and FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			return false
	if DirAccess.rename_absolute(staging, path) != OK:
		return false
	_backup_used = false
	return true
