extends SceneTree

## godot --headless --path . --script res://tests/model_test.gd
const Model = preload("res://scripts/model.gd")
var checks := 0
var failures := 0

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(why)

func _init() -> void:
	var m := Model.new()
	m.setup("")
	var d := m.data
	var prints: Array = []
	var transitions: Array = []
	m.printed.connect(func(id: int, fresh: bool): prints.append([id, fresh]))
	m.phase_changed.connect(func(phase: String): transitions.append(phase))
	check(m.name_of(0) == "奶蛙" and m.name_of(7) == "奶屎", "Chinese names")
	d.lang = "en"
	check(m.name_of(0) == "Milkyfrog" and m.hint(17).contains("Milk Deity"), "English names and hidden clues")
	check(d.counts.count(1)==2 and d.counts[0]==1 and d.counts[9]==1,"two starter species")
	var seen:={}
	var reachable:=[0,9]
	for row in m.PAIRS:
		var key:=m.pair_key(row[0],row[1])
		check(row[0] in m.BREEDABLE and row[1] in m.BREEDABLE and row[2] in m.BREEDABLE,"retained breedable species only")
		check(row[2]!=row[0] and row[2]!=row[1],"special recipes yield a distinct child")
		check(not seen.has(key),"unique recipe "+key)
		seen[key]=true
		check(row[2]==m.suggest(row[1],row[0]),"both orders produce registered result")
	for pass_no in m.BREEDABLE.size():
		for row in m.PAIRS:
			if row[0] in reachable and row[1] in reachable and row[2] not in reachable:reachable.append(row[2])
	check(reachable.size()==14 and m.BREEDABLE.size()==14 and m.ACTIVE.size()==16,"14 breedable species plus two independent rewards")
	var combinations:=0
	for i in m.BREEDABLE:
		for j in m.BREEDABLE:
			if j<i:continue
			combinations+=1
			check(m.suggest(i,j)==m.suggest(j,i),"symmetric pair "+str(i)+"/"+str(j))
		if i in m.STARTERS:continue
		var route:=m.route_for(i)
		check(m.suggest(route[0],route[1])==i,"clue does not work for %d"%i)
	check(combinations==105 and seen.size()==20,"14 choose two with repetition")
	check(not m.set_pair(7,7),"locked parent")
	m.tick(59.5)
	check(d.total==0,"first copy too early")
	m.tick(0.5)
	check(prints==[[15,true]],"first pair yields an angel")
	check(m.set_pair(9,9),"allow double")
	m.tick(60.0)
	check(d.counts[2]==1 and d.counts[9]==1,"egg and parent not consumed")
	m.set_pair(2,2)
	m.tick(180.0)
	check(d.total==3 and d.counts[6]==1,"bean")
	check(d.coins==100,"income")
	check(m.duration()==3600.0 and not d.has("level"),"repeat now takes an hour")
	check(m.unlock("focus") and m.unlock("album") and d.coins==35,"permanent shop tools")
	check(m.buy(6) and not m.buy(6) and not m.buy(0) and d.coins==15, "price checks")
	_test_pairs()
	_test_pacing()
	_test_collection_paths()
	_test_deepmilk()
	_test_rush()
	_test_quick_rush()
	_test_focus_credit()
	_test_unlock()
	_test_encounters()
	_test_furniture()
	_test_furniture_layouts()
	_test_playground_layout()
	_test_spaces()
	_test_traits()
	_test_migration()
	d.auto_print = false
	var before: float = d.progress
	d.focus_min = 1
	d.short_min = 1
	d.long_min = 2
	d.overtime=false # Standard countdown
	m.start_focus()
	m.tick(30)
	d.paused = true
	m.tick(3600)
	check(d.remaining == 30.0 and d.progress == before, "paused timer and copier")
	d.paused = false
	m.tick(30)
	check(d.phase == "idle" and d.rounds == 1 and d.total == 3 and d.focus_credit==60., "short intervals accrue focus time without a free copy")
	check(transitions == ["focus"], "natural transition signal")
	d.auto_next = true
	m.start_focus()
	m.tick(60 * 5 + 2.5)
	check(d.phase == "long" and d.remaining == 117.5 and d.rounds == 4, "fourth round long break")
	check(m.week().size() == 7 and m.week().reduce(func(a, b): return a + b) >= 3, "weekly log")
	m.skip_timer()
	m.skip_timer()
	check(d.phase == "short" and d.rounds == 4, "skip without reward")
	d.auto_next=false
	d.overtime = true
	m.start_focus()
	m.tick(125.25)
	check(d.phase == "extra" and d.rounds == 5 and d.remaining == 65.25, "positive overtime")
	check(d.focus_credit==65.25 and d.banked_seconds==60.,"credit across short sessions and overtime")
	m.start_break()
	check(d.phase == "short", "manual break")
	m.stop_timer()
	check(d.phase == "idle" and not d.paused and d.remaining == 0.0, "timer reset")
	_test_focus_history()
	_test_debug_speed()
	_test_save()
	_test_reset()
	print("Milkyfrog model checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)

func _test_pairs():
	var m:=Model.new()
	m.setup("")
	var d:=m.data
	for row in [[9,9,2],[2,0,7],[7,7,5],[2,2,6],[9,0,15],[15,0,14],[14,7,17]]:
		check(m.set_pair(row[0],row[1]),"parents found")
		m.tick(m.duration())
		check(d.last_id==row[2],"deterministic output "+str(row))
		check(d.recipes[row[2]]==[row[0],row[1]],"actual discovery path")
	m.set_pair(7,7)
	m.tick(m.duration()*4)
	check(d.counts[5]==5 and d.tried.size()==7,"no random substitution or duplicate entries")
	m.set_pair(5,9)
	check(m.preview()==-1,"unknown pair preview")
	var before:int=d.counts[5]+d.counts[9]
	m.tick(m.duration()*10.)
	check(d.counts[5]+d.counts[9]==before+10,"unregistered pair only inherits")
	for i in m.BREEDABLE:
		d.counts[i]=maxi(1,d.counts[i])
		m.set_job(i,d.partner,0)
		m.tick(m.duration())
		check(d.last_id==i,"exact copy")
	m.setup("")
	for i in 55:
		if i>0:check(m.next_pair(),"can auto suggest")
		m.tick(m.duration())
		if m.data.tried.size()==m.PAIRS.size():break
	check(m.data.tried.size()==m.PAIRS.size() and m.ACTIVE.all(func(id):return id==m.SNAIL or m.data.counts[id]>0),"all pairs achievable through next suggestion")
	var old:=Model.new()
	old._restore({"version":1,"coins":902,"total":15,"counts":[7,1,4,1,0,0,0,2],"recipes":[[0,0],[0,2],[0,1]],"level":2,"source":7,"mode":6,"progress":415.5,"ui":{"cast":[7,7,2]}})
	check(old.data.version==Model.SAVE_VERSION and old.migrated and old.data.counts[9]==1 and old.data.counts[7]==2,"legacy chicken, existing family")
	check(old.data.ui.cast==[7,7,2] and is_equal_approx(old.data.progress/old.duration(),415.5/900.) and old.data.coins==1167 and not old.data.has("level"),"legacy progress and refund")
	check(old.data.recipes[2].is_empty() and old.hint(2)=="奶鸡  ×  奶鸡","legacy operations are not misread as parents")
	var legacy:=Model.new()
	legacy._restore({"version":2,"counts":[1,2,1,1,2,2,2,1,3,5,1,1,1,3,1,6,1,1],"source":4,"partner":8,"last_id":10,"tried":{"0/9":true,"8/10":true,"7/7":true,"5/7":true}})
	check(legacy.data.source==0 and legacy.data.partner==9 and legacy.data.last_id==0,"retired parent fallback")
	check(legacy.data.tried=={"0/9":true,"7/7":true} and legacy.ACTIVE.all(func(id):return id==legacy.SNAIL or legacy.data.counts[id]>0),"only active recipes, 14 pets plus reward")
	for id in [4,8,10,12]:
		check(legacy.data.counts[id]==0 and not legacy.set_pair(id,9) and legacy.suggest(id,id)==-1,"retired pet %d"%id)

func _test_pacing() -> void:
	var m:=Model.new()
	var d:=m.data
	var elapsed:=0.
	var expected:=[60.,60.,60.,600.,1200.,1800.,3600.,3600.,3600.,3600.,3600.,3600.]
	for slot in expected.size():
		if slot>0:check(m.next_pair(),"new discovery selected")
		var id:=m.preview()
		check(d.counts[id]==0 and m.duration()==expected[slot],"expected duration at discovery %d"%slot)
		check(m.rush_price()==[2,2,2,20,30,30,30,30,30,30,30,30][slot],"rush price at discovery %d"%slot)
		m.tick(expected[slot])
		elapsed+=expected[slot]
		check(d.counts[id]==1 and m.duration()==3600.,"same pair becomes regular")
	check(d.total==12 and elapsed==423.*60. and d.coins==698,"full family in 7h03")
	m.tick(3600.)
	check(d.total==13 and d.coins==790,"92 coins per hour with a repeated result")
	m.setup("")
	d=m.data
	m.tick(59.)
	check(m.set_pair(9,9) and d.progress==59.,"short jobs share their queue")
	check(not m.set_job(0,9,2) and d.progress==59. and d.source==9,"unknown mode rejected")
	check(m.set_job(9,9,0) and d.progress==0. and d.other_progress==59.,"new route cannot fast-forward a clone")
	m.tick(3601.)
	check(d.total==1 and d.counts[9]==2 and d.coins==35+61+32 and d.progress==1.,"hourly duplicates counted")
	check(m.set_pair(0,9) and d.progress==59. and m.duration()==60.,"duplicates do not consume discovery discount")
	m.tick(1.)
	check(d.total==2 and d.counts[15]==1 and m.duration()==3600. and d.progress==1.,"automatic return to regular queue")
	check(m.set_pair(15,15) and d.progress==0. and m.duration()==60.,"next unique discovery starts fresh")
	m.tick(60.)
	check(d.total==3 and d.counts[14]==1 and d.progress==1.,"preserved parked queue after second discovery")

func _test_collection_paths() -> void:
	# A minute per step. Swap to another undiscovered recipe as soon as its
	# predecessor completes. This path buys one rush per hour-long discovery.
	for variant in 4:
		var use_focus:bool=variant>=2
		var use_rush:bool=variant%2==1
		var m:=Model.new()
		var d:=m.data
		if use_focus:
			m.unlock("focus")
			d.auto_next=true
			m.start_focus()
		var charges:=0
		var minutes:=0
		var collected:=m.BREEDABLE.size()-m.STARTERS.size()
		while d.total<collected and minutes<500:
			var previous:int=d.total
			if use_rush and m.duration()==m.REGULAR_SECONDS and d.rush_count==0 and m.rush_price()>0:
				check(m.rush(),"can afford one rush on a long discovery")
				charges+=1
			m.tick(60.)
			minutes+=1
			if d.total!=previous and d.total<collected:m.next_pair()
		check(m.ACTIVE.all(func(id):return id==m.SNAIL or d.counts[id]==1),"all members collected without a repeat")
		check(charges==(6 if use_rush else 0),"expected number of rush charges")
		var wallet:int=d.coins
		var store_time:=minutes
		while d.coins+(m.FOCUS_COST if use_focus else 0)<3305 and store_time<3000:
			m.tick(60.)
			store_time+=1
		check([minutes,wallet,store_time]==[[423,698,2134],[333,428,2218],[365,731,1705],[288,448,1768]][variant],"collection and shop pacing for variant %d"%variant)
		print("Collection focus=",use_focus,", rush=",use_rush,", minutes=",minutes,", balance=",wallet,", shop at ",store_time," min")

func _test_deepmilk() -> void:
	var m:=Model.new()
	var d:=m.data
	var whale:=Model.REWARD
	var notices:=[]
	var observe:=func(id:int,fresh:bool): notices.append([id,fresh,m.reward_pending])
	m.printed.connect(observe)
	for i in 11:
		if i>0:m.next_pair()
		m.tick(m.duration())
	m.next_pair()
	var last:=m.preview()
	check(last>=0 and d.counts[last]==0 and d.counts[whale]==0 and not m.reward_pending,"one species short of the whale")
	check(not m.set_job(whale,9,0) and m.preview()==last,"cannot clone an unclaimed reward")
	var offline:=Model.new()
	offline._restore(d.duplicate(true))
	offline._advance(offline.duration(),true,Time.get_unix_time_from_system())
	check(offline.data.total==12 and offline.data.counts[whale]==1 and offline.reward_pending,"offline completion grants one whale")
	m.tick(m.duration())
	check(notices.size()==12 and notices.back()==[last,true,true] and d.last_id==last,"reward ready at final print without a second signal")
	check(d.total==12 and d.coins==698 and d.counts[whale]==1 and d.seen[whale]==d.seen[last],"no extra job or coins")
	check(m.name_of(whale)=="deepmilk" and m.route_for(whale).is_empty() and d.recipes[whale].is_empty(),"no recipe for the reward")
	check(not m.set_pair(whale,whale) and not m.set_pair(0,whale) and not m.set_pair(whale,9) and m.suggest(whale,whale)<0,"deepmilk is never a parent")
	m.reward_pending=false
	m.tick(m.duration())
	check(d.counts[whale]==1 and not m.reward_pending and notices.size()==13,"subsequent jobs do not award another")
	m.printed.disconnect(observe)
	var path:=ProjectSettings.globalize_path("res://tests/deepmilk-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	var old:=d.duplicate(true)
	for key in ["counts","seen","touches","recipes"]:old[key].resize(whale)
	old.auto_print=false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		check(false,"create legacy deepmilk fixture")
		return
	file.store_string(JSON.stringify(old))
	file.close()
	check(m.setup(path)==0 and m.reward_pending and m.data.counts[whale]==1,"completed v6 collection receives a gift at load")
	check(m.data.coins==old.coins and m.data.total==old.total and m.data.last_id==old.last_id,"legacy balances and print history unchanged")
	m.setup(path)
	d=m.data
	check(not m.reward_pending and d.counts[whale]==1,"legacy gift persisted once without a manual save")
	check(m.buy_trait(whale,1),"unlocked whale can equip a personality")
	check(m.set_job(whale,whale,0) and m.preview()==whale and m.duration()==3600.,"the reward is an ordinary one-hour clone source")
	var before:int=d.total
	var wallet:int=d.coins
	for price in [30,60,120,240]:
		check(m.rush_price()==price and m.rush(),"rush a whale at the normal rate")
	check(d.total==before+1 and d.last_id==whale and d.counts[whale]==2 and d.coins==wallet-450+m.REPEAT_COINS,"one clone costs one job, not another gift")
	check(not m.reward_pending and d.recipes[whale].is_empty() and not d.tried.has("18/18"),"copies create neither gift notices nor recipes")
	d.ui.cast=[whale,whale,whale]
	d.ui.cast_traits=[1,0,1]
	check(m.set_job(whale,3,0) and m.rush() and m.save(),"save another active whale job")
	m.setup(path)
	d=m.data
	check(d.counts[whale]==2 and d.ui.cast==[whale,whale] and d.ui.cast_traits==[1,0],"keep both whales with their own personalities, but trim a third")
	check(d.source==whale and d.partner==3 and d.mode==0 and d.last_id==whale and d.progress==900. and m.rush_price()==60 and not m.reward_pending,"restore copy queue and last whale")
	d.auto_print=true
	m._advance(6300.,true,Time.get_unix_time_from_system())
	check(d.counts[whale]==4 and d.total==before+3 and not m.reward_pending,"offline whale copies count normally")
	var bad:=d.duplicate(true)
	bad.mode=1
	bad.partner=whale
	var restored:=Model.new()
	restored._restore(bad)
	check(restored.data.source==0 and restored.data.partner==9,"invalid saved whale job repaired")
	d.counts[last]=0
	var incomplete:=Model.new()
	incomplete._restore(d.duplicate(true))
	check(incomplete.data.counts[whale]==0 and incomplete.data.ui.cast.is_empty() and not incomplete.has_trait(whale,1),"incomplete roster cannot keep an invalid reward")
	check(incomplete.data.source!=whale and incomplete.data.last_id!=whale and not incomplete.set_job(whale,9,0),"incomplete roster also drops an invalid whale job")
	offline.debug_enabled=true
	check(offline.reset_progress()==Model.ResetResult.DONE and offline.data.counts[whale]==0 and not offline.reward_pending,"debug reset clears the gift and pending notice")
	for suffix in ["",".bak",".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)

func _test_quick_rush() -> void:
	var m:=Model.new()
	var d:=m.data
	d.auto_print=false
	for price in [2,2,2,20]:
		var before:int=d.coins
		var result:=m.preview()
		check(m.rush_price()==price and m.rush(),"finish quick discovery at its listed price")
		check(d.counts[result]==1 and d.progress==0. and d.quick_rush_count==0 and not d.auto_print,"no excess rush or automatic restart")
		check(d.coins==before-price+m.FRESH_COINS and m.next_pair(),"pay once and move to next recipe")
	check(m.duration()==1200. and m.rush() and m.rush_price()==20,"five minutes remaining at double rate")
	var a:int=d.source
	var b:int=d.partner
	check(m.set_job(0,9,0) and m.rush_price()==30 and m.rush(),"start an independent regular job")
	var restored:=Model.new()
	restored._restore(JSON.parse_string(JSON.stringify(d)))
	m=restored
	d=m.data
	check(d.progress==900. and m.rush_price()==60,"regular price survives reload")
	check(m.set_pair(a,b) and d.progress==900. and m.rush_price()==20,"quick price survives reload")
	check(m.rush() and d.progress==900. and m.rush_price()==60,"finish only the discovery and retain regular price")
	check(m.next_pair() and m.duration()==1800. and m.rush_price()==30,"new discovery resets its own price")
	d.coins=30
	check(m.rush() and m.rush_price()==60 and not m.rush() and d.progress==900.,"second quick rush doubles without overdraft")
	d.auto_print=true
	m.tick(900.)
	check(d.quick_rush_count==0 and d.progress==900. and m.rush_price()==60,"free completion also preserves regular queue")

func _test_rush() -> void:
	var m:=Model.new()
	var d:=m.data
	d.coins=1
	check(m.rush_price()==2 and not m.rush() and d.coins==1 and d.quick_rush_count==0,"quick job needs sufficient coins")
	m.set_job(0,9,0)
	d.coins=29
	check(m.rush_price()==30 and not m.rush() and d.coins==29 and d.progress==0.,"no partial purchase")
	d.coins=30
	check(m.rush() and d.coins==0 and d.progress==900. and d.rush_count==1,"first rush deducts exactly once")
	d.coins=59
	check(m.rush_price()==60 and not m.rush() and d.coins==59 and d.rush_count==1,"failed purchase keeps the next price")
	m.set_job(9,9,0)
	check(d.progress==900. and m.rush_price()==60,"switching source cannot reset a rush")
	d.coins=420
	check(m.rush() and d.progress==1800. and d.coins==360 and m.rush_price()==120,"second rush doubles again")
	m.set_pair(9,9)
	check(m.rush_price()==2 and d.rush_count==2,"quick job preserves parked count")
	m.tick(20.)
	d.auto_print=false
	var path:=ProjectSettings.globalize_path("res://tests/rush-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	m._path=path
	check(m.save(),"save rush state")
	m.setup(path)
	d=m.data
	check(d.rush_count==2 and d.progress==20. and d.other_progress==1800.,"parked queue and rush survive reload")
	d.auto_print=true
	m.tick(40.)
	check(d.counts[2]==1 and d.progress==1800. and m.rush_price()==120,"discovery cannot remove the rush multiplier")
	var wallet:int=d.coins
	check(m.rush() and m.rush_price()==240 and d.coins==wallet-120,"third rush")
	check(m.rush() and d.coins==wallet-360+32,"fourth rush completes and pays once")
	check(d.counts[2]==2 and d.progress==0. and d.rush_count==0 and m.rush_price()==30,"next round starts at base price")
	check(m.rush(),"start next job")
	m.tick(2700.)
	check(d.counts[2]==3 and d.rush_count==0 and m.rush_price()==30,"natural completion resets price")
	for suffix in ["", ".bak", ".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)
	d.auto_print=false
	for rule in [[895.,30],[870.,29],[61.,3],[60.,2],[30.01,2],[30.,1],[.01,1]]:
		d.progress=3600.-rule[0]
		var count:int=d.total
		var before:int=d.coins
		check(m.rush_price()==rule[1] and m.rush(),"charge only remaining work")
		check(d.total==count+1 and d.coins==before-rule[1]+32 and d.progress==0. and d.rush_count==0 and not d.auto_print,"rush finishes exactly one job and keeps pause")
	d.progress=2639.
	check(m.rush() and m.rush_price()==6 and m.rush() and d.rush_count==0,"61 seconds at double price while paused")
	for old_version in [5,6]:
		var legacy:=Model.new()
		legacy._restore({"version":old_version,"mode":0,"progress":921.,"rush_used":true})
		check(legacy.data.rush_count==1 and legacy.rush_price()==60,"legacy rush counts as the first purchase")

func _test_focus_credit() -> void:
	var m:=Model.new()
	m.unlock("focus")
	m.set_job(0,9,0)
	var d:=m.data
	d.focus_min=1
	d.short_min=1
	d.long_min=1
	d.auto_next=true
	m.start_focus()
	m.tick(539.875)
	check(d.rounds==4 and d.coins==18 and d.focus_credit==299.875 and d.total==0,"no per-session copy or coins")
	d.paused=true
	m.tick(10.)
	check(d.focus_credit==299.875,"pause leaves partial credit")
	d.paused=false
	m.tick(.125)
	check(d.rounds==5 and d.phase=="short" and d.coins==21 and d.progress==610. and d.focus_credit==0.,"five completed minutes across sessions")
	m.tick(60.)
	check(d.phase=="focus" and d.focus_credit==0. and d.progress==670.,"break does not count toward focus rewards")
	m.tick(13.)
	m.stop_timer()
	m.start_focus()
	m.tick(7.)
	m.skip_timer()
	check(d.focus_credit==20.,"skip awards only elapsed time")
	d.auto_print=false
	d.auto_next=false
	d.overtime=false
	d.focus_min=25
	m.start_focus()
	m.tick(1500.)
	check(d.rounds==6 and d.progress==690. and d.focus_credit==20. and d.banked_seconds==300.,"five awards held during copier pause")
	d.auto_print=true
	m.tick(10.)
	check(d.progress==1000. and d.banked_seconds==0.,"resume applies bank once")
	m.tick(10.)
	check(d.progress==1010.,"bank cannot pay twice")
	d.overtime=true
	m.start_focus()
	m.tick(1780.)
	check(d.phase=="extra" and d.focus_credit==0. and d.progress==3150.,"online overtime earns progress")
	var before:int=d.coins
	m._advance(300.,true,Time.get_unix_time_from_system())
	check(d.focus_credit==0. and d.progress==3450. and d.coins==before+5,"unattended offline overtime does not farm rewards")
	var whole:=Model.new()
	var steps:=Model.new()
	for item in [whole,steps]:
		item.unlock("focus")
		item.data.auto_next=true
		item.start_focus()
	const PERIOD:=24*3600+125
	whole.tick(PERIOD)
	for step in range(0,PERIOD,13):steps.tick(mini(13,PERIOD-step))
	for key in ["total","counts","rounds","coins","phase","remaining","focus_credit","progress","passive"]:
		check(whole.data[key]==steps.data[key],"reward boundary invariant "+key)

func _test_unlock() -> void:
	var m:=Model.new()
	m.setup("")
	var d:=m.data
	check(d.version==Model.SAVE_VERSION and not d.focus_owned and not d.album_owned,"fresh tools are locked")
	check(not m.unlock("other") and not m.unlock("album") and d.coins==35,"unknown or expensive item")
	d.auto_print=false
	d.focus_min=1
	m.start_focus()
	m.start_break()
	m.skip_timer()
	m.tick(61)
	check(d.phase=="idle" and d.remaining==0. and d.rounds==0 and d.total==0 and d.days.is_empty(),"locked timer cannot run or log")
	check(d.coins==36,"passive income unaffected by locked focus")
	d.coins=40
	check(m.unlock("album") and d.album_owned and not d.focus_owned and d.coins==0,"exact balance buys album")
	check(not m.unlock("focus") and not d.focus_owned and d.coins==0,"focus needs coins")
	d.coins=65
	check(not m.unlock("album") and m.unlock("focus") and not m.unlock("focus") and d.coins==40,"duplicate purchases never charge")
	m.start_focus()
	m.tick(60)
	check(d.rounds==1 and d.total==0 and d.coins==41 and d.focus_credit==60.,"one minute no longer yields a copy")

func _test_furniture() -> void:
	var m:=Model.new()
	m.data.coins=720
	check(m.SHOP_PROPS.size()==9 and m.RETIRED_PROPS==[3,4,9],"nine current items and three legacy items")
	check(m.price(8)==0 and not m.buy(8),"starter plant cannot be charged")
	for item in [-1,3,4,9,12]:
		check(not m.buy(item) and m.data.coins==720,"unavailable item %d"%item)
	var cost:=20
	for item in [11,0,10,5,1,7,6,2]:
		var before:int=m.data.coins
		check(m.price(item)==cost and m.buy(item),"furniture at %d coins"%cost)
		check(not m.buy(item) and m.data.coins==before-cost,"one charge per item")
		cost+=20
	check(m.data.coins==0 and m.data.owned.size()==9,"all active furniture for exactly 720")
	var old:=Model.new()
	old._restore({"version":4,"coins":45,"owned":[8,3,4,9,6],"placed":[3,4,9]})
	check(old.data.placed==[3,4,9] and old.price(0)==40,"legacy purchases retained and excluded from price")
	old.data.placed.clear()
	check(old.price(0)==40 and old.buy(0) and old.data.coins==5,"unplaced ownership counts")
	var repeat:=Model.new()
	repeat._restore({"version":5,"owned":[8,0,8,0],"placed":[0,0,1,0,0,0,0,0,0,8]})
	check(repeat.data.owned==[8,0] and repeat.price(1)==40,"one unlock per kind regardless of placement count")
	check(repeat.data.placed==[0,0,0,0,0,0,0,0],"eight identical items allowed, locked items skipped")

func _test_furniture_layouts() -> void:
	var m:=Model.new()
	var d:=m.data
	d.placed.clear()
	d.ui.furniture_positions["8"]=.22
	check(m.switch_space(0) and d.placed==[8] and d.ui.furniture_positions.is_empty(),"new strip independent of corner")
	check(m.buy(7),"unlock desk on strip")
	d.placed=[7,7,8]
	d.ui.furniture_positions={"7":.12,"7:1":.72,"8":.92}
	check(m.switch_space(3) and d.ui.limit==10 and d.placed==[8],"roaming has own furniture and pet limit")
	check(7 in d.owned and not m.buy(7) and d.coins==15 and m.price(0)==40,"purchases and price shared")
	d.placed=[7,7]
	d.ui.furniture_positions={"7":[.12,.81],"7:1":[.93,.23]}
	var positions:Dictionary=d.ui.furniture_positions
	check(not m.switch_space(3) and not m.switch_space(2) and d.ui.space==3 and d.placed==[7,7],"same or invalid space ignored")
	check(m.switch_space(1) and d.ui.limit==5 and d.placed.is_empty() and d.ui.furniture_positions=={"8":.22},"empty layout remains empty")
	positions["7"][0]=.99
	check(m.switch_space(3) and d.placed==[7,7] and d.ui.furniture_positions=={"7":[.12,.81],"7:1":[.93,.23]},"roaming positions isolated from old stage references")
	var path:=ProjectSettings.globalize_path("res://tests/furniture-layout-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	m._path=path
	check(m.save(),"save active roaming and inactive strips")
	m.setup(path)
	d=m.data
	check(d.ui.space==3 and d.placed==[7,7] and d.ui.furniture_positions=={"7":[.12,.81],"7:1":[.93,.23]},"restore active paired positions")
	check(m.switch_space(0) and d.placed==[7,7,8] and d.ui.furniture_positions=={"7":.12,"7:1":.72,"8":.92},"restore repeated strip instances")
	check(m.save(),"save with roaming inactive")
	m.setup(path)
	d=m.data
	check(m.switch_space(1) and d.placed.is_empty() and d.ui.furniture_positions=={"8":.22},"empty layout survives restart")
	check(m.switch_space(3) and d.ui.furniture_positions["7:1"]==[.93,.23] and d.placed==[7,7],"roaming depth survives inactive restart")
	check(d.owned==[8,7] and d.coins==15,"no switching charges")
	var legacy:={"version":5,"counts":[1],"owned":[7,8],"placed":[7,8,7],"coins":87,"source":0,"partner":9,"mode":0,
		"auto_print":false,"progress":1317.5,"other_progress":23.5,"rush_used":true,"focus_owned":true,"focus_credit":145.25,"banked_seconds":120.,
		"ui":{"space":3,"limits":{"0":2,"1":7,"3":9},"furniture_positions":{"7":.23,"7:1":.91}}}
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify(legacy))
		file.close()
		m.setup(path)
		d=m.data
		check(m._read(path).version==Model.SAVE_VERSION and not m.migrated and m.refunded==0,"furniture migration committed without a refund")
		check(d.rush_count==1 and m.rush_price()==60,"v5 rush purchase migrated")
		for key in ["coins","progress","other_progress","focus_owned","focus_credit","banked_seconds"]:
			check(d[key]==legacy[key],"v5 economy unchanged "+key)
		for space in [3,1,0]:
			if d.ui.space!=space:m.switch_space(space)
			check(d.ui.limit==legacy.ui.limits[str(space)] and d.placed==legacy.placed and d.ui.furniture_positions==legacy.ui.furniture_positions,"independent v5 copy for space %d"%space)
			d.placed.clear()
			d.ui.furniture_positions.clear()
		check(m.switch_space(3) and d.placed.is_empty() and d.ui.furniture_positions.is_empty(),"migrated roaming can stay empty")
	else:check(false,"create v5 furniture fixture")
	for suffix in ["",".bak",".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)
	m.setup("")
	m._restore({"version":6,"owned":[7,8],"ui":{"space":1,"furniture_positions":{"7":1.4,"7:100":.2,"8":"hi"},
		"furniture_layouts":{"0":null,"3":{"placed":[0,7,7,8,8,8,8,8,8,8],"positions":{"7":[1.2,-.5],"7:1":[null,{}],"8":.83,"8:2":[true],"1":.4}}}}})
	check(m.data.ui.furniture_positions=={"7":1.},"bound and validate legacy coordinates")
	check(m.switch_space(3) and m.data.placed==[7,7,8,8,8,8,8,8] and m.data.ui.furniture_positions=={"7":[1.,0.],"8":.83},"bound and validate inactive coordinates and placement")
	check(m.switch_space(0) and m.data.placed==[8],"bad inactive layout recovers safely")

func _test_playground_layout() -> void:
	var m:=Model.new()
	var empty:={"placed":[],"positions":{}}
	check(m.data.ui.playground_layout==empty,"new playground starts empty")
	var desktop:={"7":[.14,.64],"8":[.68,.42]}
	m._restore({"version":6,"playground_owned":true,"owned":[7,8],"placed":[7,8],
		"ui":{"space":3,"furniture_positions":desktop.duplicate(true)}})
	check(m.data.ui.playground_layout==empty,"older playground does not inherit roaming furniture")
	var layout:={"placed":[8,7,8],"positions":{"8":[.36,.17],"7":[.68,.79],"8:1":[.81,.27]}}
	m.data.ui.playground_layout=layout.duplicate(true)
	var path:=ProjectSettings.globalize_path("res://tests/playground-layout-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	m._path=path
	check(m.save(),"save playground along with desktop")
	m.setup(path)
	check(m.data.ui.playground_layout==layout,"restore duplicate furniture with distinct 2D positions")
	for space in [1,0,3]:
		check(m.switch_space(space) and m.data.ui.playground_layout==layout,"playground independent of desktop mode %d"%space)
	m.data.ui.playground_layout.placed.clear()
	m.data.ui.playground_layout.positions["8"][0]=.93
	check(m.data.placed==[7,8] and m.data.ui.furniture_positions==desktop,"editing playground does not move desktop props")
	check(m.save(),"save cleared playground")
	m.setup(path)
	check(m.data.ui.playground_layout.placed.is_empty() and m.data.placed==[7,8],"empty playground stays empty after relaunch")
	for suffix in ["",".bak",".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)
	for bad in [null,[],{"placed":"8","positions":[]}]:
		m.setup("")
		m._restore({"version":Model.SAVE_VERSION,"playground_owned":true,"ui":{"playground_layout":bad}})
		check(m.data.ui.playground_layout==empty,"invalid playground layout defaults to an empty room")
	m.setup("")
	m._restore({"version":Model.SAVE_VERSION,"playground_owned":true,"owned":[7,8],"ui":{"space":1,
		"playground_layout":{"placed":[0,"7",7,7,8,null,8,8.5,8,8,8,8,7],
			"positions":{"7":[1.3,-.2],"7:1":[.15,.82],"8":[null,.2],"8:1":[true],"8:8":[.3,.5],"0":[.5,.5]}}}})
	check(m.data.ui.playground_layout.placed==[7,7,8,8,8,8,8,8],"only eight owned playground props, including copies")
	check(m.data.ui.playground_layout.positions=={"7":[1.,0.],"7:1":[.15,.82]},"validate playground coordinates independently of strip space")

func _test_spaces() -> void:
	var m:=Model.new()
	var ui:Dictionary=m.data.ui
	check(ui.space==1 and ui.limit==5 and ui.limits=={"0":5,"1":5,"3":10},"new game uses corner and separate limits")
	check(not ui.hide_ui and not ui.has("icon_bounce"),"new game has no desktop icon preference")
	for space in [0,1,2]:
		m.setup("")
		m._restore({"version":4,"ui":{"space":space,"limit":7}})
		ui=m.data.ui
		check(ui.space==mini(1,space) and ui.limit==7 and ui.limits=={"0":7,"1":7,"3":10},"old limits retained for both strip layouts")
	m.setup("")
	m._restore({"version":5,"ui":{"space":9,"limit":4,"limits":{"0":0,"1":30,"2":4,"3":"5"},"hide_ui":1,"icon_bounce":"false"}})
	ui=m.data.ui
	check(ui.space==1 and ui.limit==10 and ui.limits=={"0":1,"1":10,"3":10},"sanitize invalid modes and limits")
	check(not ui.hide_ui and not ui.has("icon_bounce"),"ignore invalid toggle types and discard retired preference")
	m.setup("")
	var oversized:Array=[]
	oversized.resize(34)
	oversized.fill(0)
	m._restore({"version":6,"counts":[40],"ui":{"space":3,"limit":27,"limits":{"0":25,"1":25,"3":101},
		"cast":oversized,"behind":true,"icon_bounce":true}})
	ui=m.data.ui
	check(ui.space==3 and ui.behind and not ui.has("icon_bounce"),"remove legacy icon preference without switching layers")
	check(ui.limit==30 and ui.limits=={"0":10,"1":10,"3":30},"only roaming allows up to thirty")
	check(ui.cast.size()==30 and ui.cast_traits.size()==30,"bound oversized roaming roster and align traits")
	var path:=ProjectSettings.globalize_path("res://tests/space-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		check(false,"temporary v4 migration file creation")
		return
	file.store_string(JSON.stringify({"version":4,"counts":[12],"traits":{"0/1":true},"progress":17.5,"auto_print":false,
		"ui":{"space":2,"limit":1,"cast":[0,0,0,0,0,0,0,0,0,0,0],"cast_traits":[1,0,1,0,1,0,1,0,1,1,0]}}))
	file.close()
	m.setup(path)
	var on_disk:=m._read(path)
	check(on_disk.version==Model.SAVE_VERSION and on_disk.ui.space==1 and on_disk.ui.limits=={"0":1.,"1":1.,"3":10.},"v4 migration saved immediately")
	check(on_disk.progress==30. and on_disk.ui.cast.size()==10 and on_disk.ui.cast_traits[9]==1,"migration keeps progress and reserve pets")
	m.switch_space(3)
	m.data.ui.limits={"0":3,"1":1,"3":8}
	m.data.ui.hide_ui=true
	# Recreate a previous v6 profile with the old option disabled.
	m.data.ui.icon_bounce=false
	check(m.save(),"save independent limits")
	m.setup(path)
	ui=m.data.ui
	check(ui.space==3 and ui.limit==8 and ui.limits=={"0":3,"1":1,"3":8},"desktop mode restores own limit from JSON")
	check(ui.hide_ui and not ui.has("icon_bounce"),"restore pets-only and drop the retired option on relaunch")
	check(ui.cast.size()==10 and ui.cast_traits==[1,0,1,0,1,0,1,0,1,1],"visible limit does not trim reserve or equipped traits")
	check(m.data.progress==30.,"v5 progress not converted twice")
	m.data.counts[0]=30
	ui.limits["3"]=30
	ui.limit=30
	ui.cast.resize(30)
	ui.cast.fill(0)
	ui.cast_traits.resize(30)
	ui.cast_traits.fill(0)
	ui.cast_traits[29]=1
	check(m.switch_space(1) and m.save(),"save all thirty while showing only one")
	check(not m._read(path).ui.has("icon_bounce"),"do not write the retired option back to disk")
	m.setup(path)
	ui=m.data.ui
	check(ui.limit==1 and ui.cast.size()==30 and ui.cast_traits[29]==1,"hidden slots and last personality survive restart")
	check(m.switch_space(3) and ui.limit==30 and ui.cast.size()==30,"switching back restores all thirty")
	for suffix in ["", ".bak", ".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)

func _test_traits() -> void:
	var m:=Model.new()
	check(m.trait_name(0)=="普通" and m.trait_name(1)=="笑点低" and m.trait_name(2)=="暴脾气" and m.trait_name(3)=="瞌睡虫","trait names")
	m.data.lang="en"
	check(m.trait_name(1)=="Giggly" and m.trait_name(3)=="Sleepy","English trait names")
	check(m.has_trait(0,0) and not m.has_trait(5,0) and not m.buy_trait(0,1),"locked species and insufficient balance")
	m.data.coins=240
	for bad in [[0,0],[0,-1],[0,4],[5,1],[4,1],[-1,1],[200,1]]:
		check(not m.buy_trait(bad[0],bad[1]) and m.data.coins==240,"invalid purchase %s"%str(bad))
	check(m.buy_trait(0,1) and m.has_trait(0,1) and not m.has_trait(9,1),"unlock only that species")
	check(not m.buy_trait(0,1) and m.data.coins==180,"duplicate trait purchase blocked")
	check(m.buy_trait(9,2) and m.buy_trait(0,3) and m.data.coins==60,"traits bought independently")
	m.data.traits.merge({"0/2":false,"5/2":true,"0/5":true,"0/0":true,"9/1":"yes","bad":1})
	m.data.counts[0]=6
	m.data.counts[9]=3
	m.data.ui={"cast":[0,4,9,-1,0,5,9,0,0,9,0,0],
		"cast_traits":[1,1,2,0,3,2,3,0,1,1.5,"3"],
		"stories":[5,0,5,19,0,2.5,"1",20,-1,null,3,3]}
	m.data.focus_owned=true
	m.data.album_owned=true
	m.data.auto_print=false
	var path:=ProjectSettings.globalize_path("res://tests/traits-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	m._path=path
	check(m.save(),"persist mixed traits")
	m.setup(path)
	var d:=m.data
	check(d.version==Model.SAVE_VERSION and not m.migrated and m.refunded==0 and d.coins==60 and d.focus_owned and d.album_owned,"balances and tools unchanged")
	check(d.traits.size()==3 and m.has_trait(0,1) and m.has_trait(0,3) and m.has_trait(9,2),"valid permanent unlocks restored")
	check(d.ui.cast==[0,9,0,9,0,0,9,0,0] and d.ui.cast_traits==[1,2,3,0,0,1,0,0,0],"cast alignment, missing and invalid personality fallback")
	check(d.ui.stories==[5,0,19,3] and d.ui.stories[0] is int,"unique integer story ids in first-seen order")
	check(m.buy_trait(9,3) and d.coins==0 and m.price(0)==20,"exact trait cost independent of furniture")
	for suffix in ["", ".bak", ".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)
	var old:=Model.new()
	old._restore({"version":4,"ui":{"cast":[0,9,0],"stories":range(116)}})
	check(old.data.ui.cast==[0,9] and old.data.ui.cast_traits==[0,0] and old.data.ui.stories==range(20),"pre-trait save, capped duplicates and oversized story list")

func _test_migration() -> void:
	var v4:=Model.new()
	v4._restore({"version":4,"total":8,"coins":95,"level":2,"focus_owned":true,"album_owned":true,
		"counts":[2,0,1,0,0,0,0,0,0,1],"auto_print":false,"mode":0,"progress":675.,
		"traits":{"0/3":true,"0/1":true,"9/2":true},"ui":{"cast":[0,0,0,9,9,2],"cast_traits":[0,3,1,2,0,0]}})
	check(not v4.migrated and v4.refunded==0 and v4.data.version==Model.SAVE_VERSION and v4.data.coins==95,"v4 does not repeat the pre-shop refund")
	check(v4.data.focus_owned and v4.data.album_owned and v4.data.progress==2700. and not v4.data.auto_print,"v4 tools and 75 percent job retained")
	check(v4.data.ui.cast==[0,0,9,2] and v4.data.ui.cast_traits==[0,3,2,0] and v4.has_trait(0,1),"discard excess instances, keep all trait purchases")
	for version in [1,2,3]:
		for tier in 3:
			var m:=Model.new()
			m._restore({"version":version,"coins":11,"level":tier,"auto_print":false,
				"total":7,"progress":[600.,540.,450.][tier]})
			check(m.migrated and m.refunded==[0,75,265][tier] and m.data.coins==11+m.refunded,"tier refund")
			check(m.data.progress==m.duration()*.5 and not m.data.auto_print,"paused progress fraction")
			check(not m.data.focus_owned and not m.data.album_owned and not m.data.has("level"),"legacy idle features locked")
	for phase in ["focus","short","long","extra"]:
		for paused in [false,true]:
			var m:=Model.new()
			m._restore({"version":3,"phase":phase,"remaining":17.,"paused":paused,"progress":14.,"level":1})
			check(m.data.focus_owned and m.data.phase==phase and m.data.paused==paused,"existing session kept")
			m.tick(5.)
			check(m.data.remaining==(17. if paused else (22. if phase=="extra" else 12.)),"restored session timing")
			check(m.data.progress==29.,"legacy first job retains fractional progress")
	var locked:=Model.new()
	locked._restore({"version":4,"phase":"focus","remaining":1.,"focus_owned":false,"level":2})
	locked.tick(2.)
	check(locked.data.phase=="idle" and locked.data.rounds==0 and locked.data.coins==35,"locked save cannot redeem rewards or refunds")
	var path:=ProjectSettings.globalize_path("res://tests/shop-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		check(false,"temporary migration file creation")
		return
	var today:=locked._day(Time.get_unix_time_from_system())
	file.store_string(JSON.stringify({"version":3,"level":1,"total":4,"counts":[1,1],"coins":2,
		"rounds":6,"days":{today:90.},"owned":range(12),"placed":[8,0,1],"auto_print":false,
		"ui":{"album":[{"file":"1798333000001.png"}],"stories":[8],"cast":[0,1,1]}}))
	file.close()
	var restored:=Model.new()
	restored.setup(path)
	check(restored.migrated and restored.data.coins==77,"first migration")
	restored.setup(path)
	var d:=restored.data
	check(not restored.migrated and restored.refunded==0 and d.coins==77,"migration saved once without user action")
	check(d.rounds==6 and d.days[today]==90.,"clock history preserved")
	check(d.ui.album[0].file=="1798333000001.png" and d.ui.stories.size()==1 and d.ui.stories[0]==8,"gallery history preserved")
	check(d.owned.size()==12 and d.placed==[8,0,1] and d.ui.cast==[0,1],"ownership and available cast preserved")
	check(restored.unlock("focus") and restored.unlock("album"),"use refund for shop")
	d.placed=[8,0,1,0,999,2,3,4,5,6,7]
	check(restored.save(),"save both feature purchases")
	restored.setup(path)
	check(restored.data.focus_owned and restored.data.album_owned and restored.data.coins==12,"both purchases survive relaunch")
	check(restored.data.placed==[8,0,1,0,2,3,4,5],"eight occupied furniture slots in insertion order including duplicates")
	for suffix in ["", ".bak", ".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)

func _test_encounters():
	var m:=Model.new()
	m._restore({"version":6,"coins":35,"ui":{"stories":[1],"album":[]}})
	check(m.data.encounters.is_empty() and m.data.ui.stories==[1],"previous version keeps its premiere history")
	check(m.discover_encounter("snack") and m.data.coins==45,"first meeting awards ten without owning album")
	check(not m.discover_encounter("snack") and not m.data.encounters.snack,"repeat is free and waiting for a photo")
	check(m.unlock("album") and m.data.coins==5,"can spend first meeting reward on album")
	check(not m.discover_encounter("snack") and m.data.coins==5,"unlocking album does not refresh rewards")
	m.data.encounters.snack=true
	check(m.discover_encounter("gold") and m.data.coins==15,"different event has its own reward")
	var restored:=Model.new()
	restored._restore(JSON.parse_string(JSON.stringify(m.data)))
	check(restored.data.encounters=={"snack":true,"gold":false},"photographed and waiting events survive load")
	check(not restored.discover_encounter("gold") and not restored.discover_encounter("snack") and restored.data.coins==15,"reward cannot repeat after loading")
	restored._restore({"version":6,"encounters":{"":true,"gold":"yes","snack":false}})
	check(restored.data.encounters=={"snack":false},"ignore malformed encounter records")

func _test_reset():
	var dir:=ProjectSettings.globalize_path("res://tests/reset-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	var album:=dir.path_join("album")
	var path:=dir.path_join("milkyfrog.json")
	check(DirAccess.make_dir_recursive_absolute(album)==OK,"private reset fixture")
	var m:=Model.new()
	m.setup(path)
	m.tick(290.)
	m.data.ui={"scale":225,"space":0,"limit":1,"limits":{"0":1,"1":6,"3":8},"hide_ui":true,"icon_bounce":false,
		"mute":true,"album":[{"file":"1798333000000.png"}],"stories":[1,2],"cast":[15,15],"furniture_positions":{"8":.5},
		"furniture_layouts":{"1":{"placed":[],"positions":{"8":.1}},"3":{"placed":[8,8],"positions":{"8":[.1,.2]}}}}
	m.data.lang="en"
	m.data.focus_min=42
	m.data.rounds=8
	m.data.coins=160
	check(m.unlock("focus") and m.unlock("album"),"reset starts with both features")
	m.discover_encounter("snack")
	check(m.buy_trait(15,2),"reset starts with an owned trait")
	m.data.ui.cast_traits=[2,0]
	m.start_focus()
	m.tick(15.)
	m.buy(0)
	check(m.save(),"fixture backup")
	var made:=["1798333000000.png","1798333000001.png","1798333000002.png","keep.png"]
	for leaf in made:
		var file:=FileAccess.open(album.path_join(leaf),FileAccess.WRITE)
		file.store_string("sample")
		file.close()
	m.data.ui.album=[{"file":"1798333000001.png"},{"file":"keep.png"},{"file":"../outside.png"}]
	check(m.save(),"fixture current")
	check(m.reset_progress()==m.ResetResult.REFUSED and m.data.total>0,"debug required")
	m.debug_enabled=true
	m.debug_rate=600
	check(m.reset_progress()==m.ResetResult.DONE,"reset success")
	check(m.debug_enabled and m.debug_rate==600 and not m.data.auto_print,"stay paused at 600x")
	check(not FileAccess.file_exists(path+".bak") and not FileAccess.file_exists(path+".new"),"no stale recovery data")
	for i in made.size():check(FileAccess.file_exists(album.path_join(made[i]))==(i>=2),"only referenced photos removed")
	var next:=Model.new()
	check(next.setup(path)==0 and next.data.total==0 and next.data.coins==35,"relaunch starts clean")
	var d:=next.data
	check(d.counts.count(1)==2 and d.counts.count(0)==m.FROGS.size()-2 and d.partner==9 and d.source==0 and d.tried.is_empty(),"starter family")
	check(d.owned==[8] and d.placed==[8] and d.ui.cast==[0,9] and d.ui.album.is_empty() and d.ui.stories.is_empty() and d.ui.furniture_positions.is_empty(),"reset desk")
	check(d.days.is_empty() and d.rounds==0 and d.phase=="idle" and not d.auto_print,"reset clocks")
	check(d.ui.scale==225 and d.ui.space==0 and d.ui.limit==1 and d.lang=="en" and d.focus_min==42,"preserve preferences")
	check(d.ui.limits=={"0":1,"1":6,"3":8} and d.ui.hide_ui and not d.ui.has("icon_bounce"),"keep only supported layout settings after reset")
	for space in [1,3,0]:
		check(next.switch_space(space) and d.placed==[8] and d.ui.furniture_positions.is_empty(),"clear all layouts on reset")
	check(not d.focus_owned and not d.album_owned,"debug reset locks both features")
	check(d.encounters.is_empty(),"debug reset clears encounters and photo flags")
	check(d.traits.is_empty() and d.ui.cast_traits==[0,0],"debug reset clears purchases and equipped traits")
	for leaf in made.slice(2):DirAccess.remove_absolute(album.path_join(leaf))
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(album)
	DirAccess.remove_absolute(dir)

func _test_debug_speed() -> void:
	var m := Model.new()
	m.setup("")
	var d := m.data
	check(not m.debug_enabled and m.copy_speed() == 1.0, "debug speed defaults off")
	d.total = 3
	m.set_job(0,9,0)
	d.focus_min = 2
	m.unlock("focus")
	m.start_focus()
	m.debug_enabled = true
	m.debug_rate = 30
	check(m.copy_seconds_left() == 120.0, "30x copier ETA")
	m.tick(10)
	check(d.progress == 300 and d.remaining == 110 and d.passive == 10, "only job progress is multiplied")
	d.auto_print = false
	m.tick(10)
	check(d.progress == 300 and d.remaining == 100, "paused jobs stay paused")
	d.auto_print = true
	m.debug_enabled = false
	m.tick(5)
	check(d.progress == 305 and m.copy_seconds_left() == 3295, "preserve work on toggle")
	m.debug_enabled = true
	m.debug_rate = 120
	m.tick(30)
	check(d.total == 4 and is_equal_approx(d.progress,305), "120x boundary carries remainder")
	m.debug_rate = 600
	m.tick(18)
	check(d.total == 7 and is_equal_approx(d.progress,305), "600x multiple jobs")
	m.tick(20, false)
	check(d.total == 7 and is_equal_approx(d.progress,325), "no multiplied suspend catch-up")
	m._advance(1, true, Time.get_unix_time_from_system())
	check(d.total == 7 and is_equal_approx(d.progress,326), "offline always at real speed")
	check(is_equal_approx(d.remaining,26) and d.coins == 35-25+4*32+1, "focus and passive income at real speed")
	m.setup("")
	check(not m.debug_enabled and not m.data.has("debug_rate"), "restart clears speed switch")
	m.debug_enabled = true
	m.debug_rate = 600
	m.data.overtime=false
	m.data.focus_min = 1
	m.unlock("focus")
	m.start_focus()
	m.tick(60)
	check(m.data.rounds == 1 and m.data.phase == "idle" and m.data.total == 10 and is_equal_approx(m.data.progress,3540.), "one accelerated discovery then hourly copies")

func _test_focus_history():
	var m:=Model.new()
	var d:=m.data
	d.focus_owned=true
	d.auto_print=false
	d.days={"2021-03-15":3630.}
	d.focus_min=1
	d.overtime=true
	var midnight:=Time.get_unix_time_from_datetime_string("2024-03-01T00:00:00")-m._tz_seconds
	m.start_focus()
	m._advance(40.,false,midnight+10.)
	d.paused=true
	m._advance(120.,false,midnight+130.)
	d.paused=false
	m._advance(50.,false,midnight+180.)
	check(d.days["2024-02-29"]==30. and d.days["2024-03-01"]==60.,"split at local midnight without paused time")
	check(d.phase=="extra" and d.focus_sessions["2024-03-01"]==[[0,60.]],"overtime continues the same row")
	check(d.study.total==90. and d.study.parts.size()==1 and d.study.parts[0].pause==120.,"midnight stays one interval")
	m.start_break()
	m._advance(10.,false,midnight+190.)
	m.start_focus()
	m._advance(10.,false,midnight+200.)
	var copy:=Model.new()
	copy._restore(JSON.parse_string(JSON.stringify(d)))
	copy._advance(100.,true,midnight+300.)
	var stored:Dictionary=copy.data
	check(stored.focus_sessions["2024-03-01"]==[[0,60.],[190,60.]],"offline completion resumes the recorded session once")
	check(stored.study.total==150. and stored.study.parts.size()==2 and stored.study.parts[0].rest==10.,"restored session respects earlier breaks")
	check(stored.phase=="extra" and stored.remaining==0.,"no offline overtime")
	check(stored.days["2024-03-01"]==120. and stored.days["2021-03-15"]==3630.,"legacy days coexist with new details")
	var h:=preload("res://scripts/focus_history.gd").new()
	h.handle(copy,"history_open")
	h.handle(copy,"history_prev")
	check(h.date=="2024-02-29" and h.last_day==29,"leap year calendar")
	h.handle(copy,"history_prev")
	check(h.date=="2021-03-15" and h.last_day==31,"skip years without focus records")
	h.handle(copy,"history_today")
	check(h.date==h.today,"back to current date")
	var path:=ProjectSettings.globalize_path("res://tests/milkyfrog-days-%s.tmp"%OS.get_process_id())
	copy.stop_timer()
	copy._path=path
	check(stored.studies.size()==1 and stored.studies.front().total==150.,"archive one session across dates")
	check(copy.save(),"save long focus archive")
	var loaded:=Model.new()
	loaded.setup(path)
	check(loaded.data.days==stored.days and loaded.data.focus_sessions==stored.focus_sessions,"save no longer prunes older dates")
	loaded.debug_enabled=true
	loaded._path=""
	loaded.reset_progress()
	check(loaded.data.days.is_empty() and loaded.data.focus_sessions.is_empty() and loaded.data.studies.is_empty() and loaded.data.study.is_empty(),"reset clears aggregates and sessions")
	DirAccess.remove_absolute(path)

func _test_save() -> void:
	var path := ProjectSettings.globalize_path("res://tests/milkyfrog-%s.tmp" % OS.get_process_id())
	var a := Model.new()
	a.setup(path)
	a.data.ui = {"test": "kept", "album": [1, 2, 3]}
	a.data.auto_next = true
	a.unlock("focus")
	a.start_focus()
	a.tick(15.0)
	a.debug_enabled = true
	a.debug_rate = 600
	check(a.save(), "initial save")
	a.data.saved_at = Time.get_unix_time_from_system() - 24 * 3600.0
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "temporary file creation failed")
		return
	file.store_string(JSON.stringify(a.data))
	file.close()
	var b := Model.new()
	var copies := b.setup(path)
	check(not b.debug_enabled and b.copy_speed() == 1.0, "no acceleration restored from disk")
	check(copies==9 and b.data.rounds == 1 and is_equal_approx(b.data.progress,255.), "8h offline cap and one real focus round")
	check(b.data.source==0 and b.data.partner==9 and b.data.tried.has("0/9") and b.data.recipes[15]==[0,9],"pair and journal persist")
	check(b.data.ui.test == "kept" and b.data.ui.album.size() == 3, "custom settings")
	check(b.data.counts[0] is int and b.data.placed[0] is int, "numeric type recovery")
	check(b.save() and b.save(), "rotating backup")
	var c := Model.new()
	check(c.setup(path) == 0, "cannot redeem offline time twice")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("invalid json")
	file.close()
	c.setup(path)
	check(c.data.total == b.data.total, "backup recovery")
	for suffix in ["", ".bak", ".new"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
