extends SceneTree

# No game window, user save, audio or helper process is needed for these checks.
const Game = preload("res://scripts/main.gd")
var checks := 0
var failures := 0
var game

func _init() -> void:
	_run.call_deferred()

func check(ok:bool, reason:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("Cast test failed: ",reason)

func expected(roster:Array, reason:String) -> void:
	check(game.cfg.cast==roster,reason+" full roster")
	check(game.cfg.cast_traits.size()==roster.size(),reason+" saved trait slots")
	check(game.cfg.limit==game.cfg.limits[str(game.cfg.space)],reason+" active layout limit")
	var active:=roster.slice(0,game.cfg.limit)
	check(game.active_cast()==active,reason+" family page uses visible members")
	var ids: Array=[]
	var traits: Array=[]
	var unique: Dictionary={}
	for buddy in game.stage._buddies:
		unique[buddy]=true
		ids.append(buddy.id)
		traits.append(buddy.trait_id)
	check(ids==active,reason+" stage order")
	check(traits==game.cfg.cast_traits.slice(0,game.cfg.limit),reason+" traits follow visible slots")
	check(unique.size()==active.size(),reason+" individual actors")
	for id in roster:
		check(roster.count(id)<=game.d.counts[id],reason+" species cap including reserves")

func _layout_limit(space:int,limit:int) -> void:
	game.cfg.space=space
	game.cfg.limits[str(space)]=limit
	game.cfg.limit=limit
	game._sync_cast()

func _load_roster(ids:Array,offline:=0) -> void:
	game.cfg.cast=ids
	game.cfg.cast_traits=[]
	game._restore_cast(offline)
	game._sync_cast()

func _run() -> void:
	game=Game.new()
	game.testing=true
	game.model.setup("")
	game.inbox.bind(game.model)
	game.d=game.model.data
	game.cfg=game.d.ui
	game.cfg.merge({"cast":[0],"mute":true,"newpet":true})
	game.stage=Game.Stage.new()
	game.add_child(game.stage)
	game.add_child(game.chimes)
	game.atlas.setup()
	game.stage.setup(game.atlas.pets,game.atlas.props,game.atlas.printer,ThemeDB.fallback_font)
	game.stage.configure(864,200,"zh",false,false,0,0.0)
	game.model.printed.connect(game._printed)
	_layout_limit(1,4)
	var original=game.stage._buddies[0]
	game._activate("cast_remove")
	expected([0],"last member stays")
	game._activate("pet2")
	game._activate("cast_add")
	expected([0],"locked species cannot be placed")
	game._activate("pet0")
	game._activate("cast_add")
	expected([0],"starter only has one copy")
	check(game.model.set_job(0,9,0),"start exact copies")
	game.model.tick(game.model.duration()*2)
	expected([0,0,0],"two printed copies join the original")
	game._activate("cast_add")
	expected([0,0,0],"cannot exceed number produced")
	check(game.d.counts[0]==3 and game.d.total==2,"placing is not printing")
	game._activate("cast_remove")
	expected([0,0],"remove one matching copy")
	check(game.stage._buddies[0]==original,"original actor retained")
	game.model.tick(game.model.duration())
	expected([0,0,0],"exact copy joins")
	game.model.set_pair(9,9)
	game.model.tick(game.model.duration())
	expected([2,0,0,0],"first discovery joins first")
	game._activate("pet2")
	game._activate("cast_add")
	expected([2,0,0,0],"manual placement at limit")
	game._activate("md0")
	game.model.tick(game.model.duration())
	expected([2,0,0,0],"exact print at limit")
	game.model.set_pair(0,2)
	game.model.tick(game.model.duration())
	expected([7,2,0,0,0],"discovery pushes previous last member into reserve")
	game._activate("cast_remove")
	expected([7,0,0,0],"removing a visible member promotes a reserve")
	game._activate("pet0")
	game._activate("cast_remove")
	expected([7,0,0],"remove one of several copies")
	game._activate("pet2")
	game._activate("cast_add")
	expected([7,0,0,2],"return a species from the collection")
	game._activate("pet0")
	game._activate("cast_remove")
	expected([7,0,2],"remove just one in the middle")
	game.cfg.newpet=false
	game._activate("md0")
	game.model.tick(game.model.duration())
	expected([7,0,2],"automatic placement off")
	game._activate("cast_add")
	expected([7,0,2,0],"manual placement independent of auto setting")
	_round_trip([7,0,2,0])
	game.cfg.newpet=true
	_layout_limit(Game.ROAM,10)
	game.model._advance(6*game.model.duration(),true,Time.get_unix_time_from_system())
	_load_roster([0,0,2,7],6)
	expected([0,0,2,7,0,0,0,0,0,0],"offline exact copies fit free slots")
	game._restore_cast(3)
	game._sync_cast()
	expected([0,0,2,7,0,0,0,0,0,0],"offline repeats never replace members")
	_load_roster([-1,null,7.0,"1",8,2.1,7.0,999,0,0])
	expected([7,0,0],"sanitize invalid slots and excess copies but preserve legal duplicates")
	_layout_limit(1,1)
	_load_roster([])
	expected([0,9],"empty roster keeps both starters even with one visible")
	game._activate("pet9")
	game._activate("pin")
	expected([9,0],"single slot can bring a reserve forward")
	game._activate("pet0")
	game._activate("pin")
	expected([0,9],"single slot swaps back")
	_layout_limit(Game.ROAM,10)
	game._activate("pet9")
	game._activate("cast_remove")
	game.selected=0
	for _i in 11: game._activate("cast_add")
	var ten := [0,0,0,0,0,0,0,0,0,0]
	expected(ten,"ten independent members from one species, excess placement blocked")
	_round_trip(ten)
	check(game.cfg.limit == 10,"personal limit retained on relaunch")
	_layout_limit(0,10)
	game.stage.sync_cast(ten,game.d.placed)
	expected(ten,"walk stage accepts ten entries")
	_layout_limit(0,3)
	expected(ten,"lowering the limit hides the last seven slots")
	_round_trip(ten)
	check(game.cfg.limits=={"0":3,"1":1,"3":10},"independent layout limits survive relaunch")
	_layout_limit(Game.ROAM,10)
	expected(ten,"switching back restores all ten")
	game.model.set_pair(0,9)
	game.model.tick(game.model.duration())
	expected([15]+ten,"discovery at personal limit keeps all ten in roster")
	_layout_limit(1,5)
	_load_roster([0,0,0])
	game.model.set_pair(9,9)
	game.model.tick(2*game.model.duration())
	expected([0,0,0,2],"regular repeat returns absent pet but does not clone")
	game._pin(0)
	expected([0,0,0,2],"pin preserves existing copies")
	_test_traits()
	_test_roaming_limit()
	game.free()
	print("Milkyfrog cast checks: %d, failures: %d"%[checks,failures])
	quit(1 if failures else 0)

func _test_roaming_limit() -> void:
	game.stage.configure(1920,200,"zh",false,false,0,0.)
	_layout_limit(0,20)
	game.d.counts[0]=100
	var walking:Array=[]
	walking.resize(20)
	walking.fill(0)
	_load_roster(walking)
	expected(walking,"twenty across the desktop")
	game.stage.configure(1600,900,"zh",false,false,0,0.,true)
	_layout_limit(Game.ROAM,100)
	game.d.counts[0]=99
	game.d.counts[9]=2
	game.d.traits["0/1"]=true
	var copies:Array=[]
	copies.resize(99)
	copies.fill(0)
	_load_roster(copies.duplicate())
	game._change_cast(0,true)
	expected(copies,"no unowned copy")
	game._change_cast(9,true)
	game._change_cast(9,true)
	var full:=copies+[9]
	expected(full,"roaming cap at 100")
	game.stage.sync_cast(full+[9],game.d.placed)
	expected(full,"stage enforces roaming cap")
	game.cfg.cast_traits[98]=1
	game.stage.configure(864,200,"zh",false,false,0,0.)
	_layout_limit(1,5)
	_round_trip(full)
	game.stage.configure(1600,900,"zh",false,false,0,0.,true)
	_layout_limit(Game.ROAM,100)
	expected(full,"full roster restored after switching scenes")
	check(game.stage._buddies[98].trait_id==1,"reserve personality preserved")
	game._print_cast(2,true)
	game._sync_cast()
	expected([2]+copies,"discovery at the hard limit replaces only the very last member")

func _test_traits() -> void:
	_layout_limit(1,8)
	_load_roster([7,2])
	game.selected=7
	game.d.coins=180
	game._change_cast(7,true,1)
	expected([7,2],"cannot add a locked trait")
	for t in [1,2,3]: check(game.model.buy_trait(7,t),"permanent variant")
	game._change_cast(7,true,1)
	expected([7,2],"unlocking a trait does not grant another copy")
	check(game.cfg.cast_traits==[1,0],"switch trait at species cap")
	game.model.set_job(7,2,0)
	game.model.tick(3*game.model.duration())
	expected([7,2,7,7,7],"exact copies use normal personality")
	var convert=game.stage._buddies[2]
	game._change_cast(7,true,2)
	check(game.trait_target==2 and game.cfg.cast_traits==[1,0,0,0,0],"pick the source before changing a mixed roster")
	game._activate("swap_cancel")
	check(game.trait_target<0 and game.cfg.cast_traits==[1,0,0,0,0],"cancel preserves every trait")
	game._change_cast(7,true,2)
	game._activate("swap_from0")
	check(game.stage._buddies[2]==convert and convert.trait_id==2,"conversion keeps the same pet in place")
	game._change_cast(7,true,3)
	game._activate("swap_from0")
	check(game.cfg.cast_traits==[1,0,2,3,0],"remove just one from the requested source")
	game._activate("trade2")
	game._activate("swap_from1")
	check(game.cfg.cast_traits==[2,0,2,3,0],"switch between two special traits even when normal is present")
	game._activate("trade1")
	game._activate("swap_from2")
	check(game.cfg.cast_traits==[1,0,2,3,0],"one of two matching copies switches")
	check(game._variant_count(0)==1 and game._variant_count(1)==1 and game._variant_count(2)==1 and game._variant_count(3)==1,"four independent counts")
	var sunny=game.stage._buddies[0]
	game._change_cast(7,false,2)
	check(game.stage._buddies[0]==sunny,"removing another trait keeps actor")
	game._change_cast(7,true,2)
	expected([7,2,7,7,7],"re-add after recall")
	_layout_limit(0,2)
	game.selected=7
	check(game._variant_count(1)==1 and game._variant_count(2)==0,"family totals exclude reserve traits")
	game._change_cast(7,false,2)
	expected([7,2,7,7,7],"recall only affects visible variants")
	_round_trip([7,2,7,7,7])
	check(game.cfg.cast_traits==[1,0,3,0,2],"reserve traits survive restart")
	_layout_limit(Game.ROAM,10)
	expected([7,2,7,7,7],"hidden variants return with their traits")
	_layout_limit(1,1)
	game._change_cast(7,true,2)
	expected([7,2,7,7,7],"single seat switches personality without dropping reserves")
	check(game.cfg.cast_traits==[2,0,3,0,2],"only active slot swaps personality")
	game._change_cast(2,true,0)
	expected([2,7,7,7,7],"single seat can select a reserve with an explicit trait")
	check(game.cfg.cast_traits==[0,2,3,0,2],"traits move with reserved members")

func _round_trip(roster:Array) -> void:
	var path:=ProjectSettings.globalize_path("res://tests/cast-%d.tmp"%OS.get_process_id())
	game.model._path=path
	check(game.model.save(),"temporary save")
	game.model.setup(path)
	game.d=game.model.data
	game.cfg=game.d.ui
	game._restore_cast(0)
	game._sync_cast()
	expected(roster,"saved order and copies after relaunch")
	for id in game.cfg.cast: check(typeof(id)==TYPE_INT,"restore numeric IDs")
	for suffix in ["",".new",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
