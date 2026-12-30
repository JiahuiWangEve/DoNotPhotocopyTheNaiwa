extends SceneTree
## godot --headless --path . --script res://tests/inbox_test.gd
const Model = preload("res://scripts/model.gd")
const Inbox = preload("res://scripts/inbox.gd")
var checks:=0
var failures:=0

func check(ok:bool, why:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func _init() -> void:
	_scenes()
	_arrivals()
	_quiet_time()
	_returning()
	_window_migration()
	_sanitize()
	print("Milkyfrog inbox checks: %d, failures: %d"%[checks,failures])
	quit(1 if failures else 0)

func _scenes() -> void:
	var m:=Model.new()
	check(m.has_space(1) and not m.has_space(0) and not m.has_space(3),"corner is free")
	check(not m.unlock_space(2) and not m.unlock_space(1) and m.data.coins==35,"invalid or already owned modes never charge")
	check(m.space_price(0)==10 and m.unlock_space(0) and m.data.coins==25,"buy horizontal once")
	check(not m.unlock_space(0) and not m.unlock_space(3) and m.data.coins==25,"duplicates and insufficient funds")
	var restored:=Model.new()
	restored._restore(JSON.parse_string(JSON.stringify(m.data)))
	check(restored.has_space(0) and not restored.has_space(3),"purchase persists independently of selection")
	restored.data.coins=55
	check(restored.space_price(3)==30 and restored.unlock_space(3) and restored.data.coins==25,"buy roaming")
	check(not restored.data.playground_owned and restored.unlock("playground") and restored.data.coins==0,"playground remains separate")
	check(restored.data.inbox.size()==3,"only successful purchases logged")
	var legacy:=Model.new()
	legacy._restore({"version":6,"ui":{"space":3},"coins":42})
	check(legacy.has_space(0) and legacy.has_space(1) and legacy.has_space(3) and not legacy.data.playground_owned,"older saves keep all desktop scenes")
	check(legacy.data.ui.space==3 and legacy.data.coins==42 and legacy.data.inbox.is_empty(),"migration doesn't charge or announce prior ownership")
	legacy.setup("")
	legacy._restore({"version":Model.SAVE_VERSION,"spaces":[0.,0.,2,"3",{},9]})
	check(legacy.has_space(1) and legacy.data.spaces.size()==2 and not legacy.has_space(3),"malformed scene ids dropped")

func _arrivals() -> void:
	var m:=Model.new()
	var box:=Inbox.new()
	box.bind(m)
	check(not box.visible() and box.pending()==0,"empty inbox")
	var id:=m.preview()
	m.tick(m.duration())
	var first:Dictionary=m.data.inbox.front()
	check(first.kind=="fresh" and first.id==id and first.amount==20 and box.visible(),"first meeting pinned")
	var suffix:=str(first.uid)
	check(box.activate("mail_visit_"+suffix)=={"page":2,"id":id} and box.visible(),"opening a card leaves it pinned")
	check(box.activate("mail_close")=={"close":true} and box.visible(),"closing the inbox leaves the card pinned")
	for i in 3:m.tick(m.duration())
	check(m.data.inbox.size()==2 and box.repeat_count(id)==3 and m.data.inbox[0].amount==96,"rapid copies share a single receipt")
	check(box.pending()==1 and box._current()==first,"copies don't steal the card")
	check(m.discover_encounter("fetch") and not m.discover_encounter("fetch"),"first encounter uniqueness")
	check(m.data.inbox.size()==3 and box.pending()==1 and m.data.inbox[0].amount==10,"encounter logged once without interrupting")
	var open_album:="mail_visit_"+str(m.data.inbox[0].uid)
	check(box.activate(open_album).page==3,"locked album links to shop")
	m.unlock("album")
	check(box.activate(open_album).page==4,"unlocked album opens from the same history")
	box.activate("mail_dismiss_"+suffix)
	check(not box.visible() and m.data.inbox.size()==4,"dismissed cards stay in history")
	for i in 11:
		m.next_pair()
		m.tick(m.duration())
	check(box.pending()==12 and box._current().kind=="gift" and box._current().id==Model.REWARD,"collection gift takes priority without losing final discovery")
	for i in Inbox.HISTORY+5:Inbox.post(m.data,"encounter",-1,"test",10)
	check(m.data.inbox.size()==Inbox.HISTORY and box.pending()==12,"old pins survive the history cap")
	box.activate("mail_next")
	check(box.page==1,"history pages forward")
	box.activate("mail_prev")
	check(box.page==0,"history pages backward")
	box.activate("mail_all")
	check(box.pending()==0 and m.data.inbox.size()==Inbox.HISTORY,"bulk close retains history")
	m.debug_enabled=true
	check(m.reset_progress()==m.ResetResult.DONE and m.data.inbox.is_empty() and not box.visible(),"reset clears receipts and cards")

func _quiet_time() -> void:
	var m:=Model.new()
	var box:=Inbox.new()
	box.bind(m)
	m.unlock("focus")
	m.data.focus_min=2
	m.start_focus()
	m.tick(60.)
	check(box.pending()==1 and not box.visible(),"focus postpones the first meeting")
	m.tick(60.)
	check(box.pending()==2 and box.visible() and box._current().kind=="focus","natural completion and discovery retained")
	var uid:=str(box._current().uid)
	check(box.activate("mail_visit_"+uid).page==1,"timer link")
	m.start_break()
	m.tick(300.)
	check(box._current().kind=="break" and box.pending()==3,"break over")
	m.start_break()
	m.tick(300.)
	check(box._current().count==2 and box.pending()==3,"unacknowledged break alarms coalesce")
	box.activate("mail_all")
	m.start_focus()
	m.skip_timer()
	check(not box.visible(),"manually skipped phases do not announce completion")

func _returning() -> void:
	var m:=Model.new()
	var box:=Inbox.new()
	box.bind(m)
	var path:=ProjectSettings.globalize_path("res://tests/inbox-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	m.data.saved_at=Time.get_unix_time_from_system()-7270.
	var out:=FileAccess.open(path,FileAccess.WRITE)
	if out==null:
		check(false,"create isolated fixture")
		return
	out.store_string(JSON.stringify(m.data))
	out.close()
	check(m.setup(path)==3 and box.pending()==2,"one offline receipt plus one rare first meeting")
	var receipt:=box._current()
	check(receipt.kind=="away" and receipt.count==3 and receipt.amount==m.data.coins-35,"offline totals include printing and idle earnings")
	check(m.setup(path)==0 and box.pending()==2 and box._current()==receipt,"offline receipt durable and idempotent")
	box.activate("mail_dismiss_"+str(receipt.uid))
	check(m.save() and m.setup(path)==0 and box.pending()==1 and box._current().kind=="fresh","individual dismissal persists")
	for suffix in ["",".bak",".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)

func _window_migration() -> void:
	var path:=ProjectSettings.globalize_path("res://tests/legacy-windows-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	var m:=Model.new()
	var box:=Inbox.new()
	box.bind(m)
	var old:=m.data.duplicate(true)
	old.version=6
	old.erase("inbox")
	old.erase("spaces")
	old.auto_print=false
	old.mode=0
	old.progress=412.5
	old.traits={"9/1":true}
	old.ui.merge({"cast":[9,0],"cast_traits":[1,0],"space":3,"screen":1,"x":.23,"y":.78,
		"scale":175,"furniture_positions":{"8":[.21,.83]}},true)
	var out:=FileAccess.open(path,FileAccess.WRITE)
	if out==null:
		check(false,"create migration fixture")
		return
	out.store_string(JSON.stringify(old))
	out.close()
	m.setup(path)
	var ui:Dictionary=m.data.ui
	check(ui.space==3 and m.has_space(3) and ui.screen==1 and ui.scale==175 and ui.x==.23 and ui.y==.78,"v6 migration preserves active scene, monitor and stage position")
	check(ui.cast==[9,0] and ui.cast_traits==[1,0] and m.has_trait(9,1) and ui.furniture_positions=={"8":[.21,.83]},"v6 migration preserves equipped personalities and furniture")
	check(m.data.progress==412.5 and box.pending()==0,"v6 progress preserved, no backfilled cards")
	var windows:={"maximized":true,"size":[1210.,780.],"panel":[.17,.55],"dock":[.82,.07],"zoom":1.75}
	ui.windows=windows.duplicate(true)
	m.set_pair(0,9)
	m.rush()
	check(box.pending()==1 and m.save(),"save panel preferences with a pending card")
	m.setup(path)
	check(m.data.ui.windows==windows and box.pending()==1 and box._current().kind=="fresh","window size, dock position and pin restored together")
	m.debug_enabled=true
	check(m.reset_progress()==m.ResetResult.DONE and box.pending()==0 and m.data.ui.windows==windows,"debug reset clears pins but keeps window preferences")
	for suffix in ["",".bak",".new"]:
		if FileAccess.file_exists(path+suffix):DirAccess.remove_absolute(path+suffix)

func _sanitize() -> void:
	var m:=Model.new()
	Inbox.post(m.data,"repeat",0)
	var one:Dictionary=m.data.inbox.front()
	Inbox.post(m.data,"fresh",255)
	Inbox.post(m.data,"tool",-1,"invalid")
	m.data.inbox.append_array([null,{},42,one.duplicate(),{"kind":"encounter","uid":1}])
	var restored:=Model.new()
	restored._restore(JSON.parse_string(JSON.stringify(m.data)))
	check(restored.data.inbox.size()==1 and restored.data.inbox[0].id==0,"invalid and duplicated messages ignored")
