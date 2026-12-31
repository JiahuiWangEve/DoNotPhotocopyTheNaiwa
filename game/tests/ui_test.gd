extends SceneTree
# Run with --script res://tests/ui_test.gd -- --verify on a real graphics device.
var game
var errors := 0
var checks := 0
var save_to := ""
func _init():
	if "--verify" not in OS.get_cmdline_user_args():
		quit(2)
		return
	save_to = OS.get_environment("MILKYFROG_VERIFY")
	_run.call_deferred()

func check(ok:bool, key:String):
	checks += 1
	if not ok:
		errors += 1
		printerr("CHECK FAILED ",key)

func settle():
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func click(key:String,button:=MOUSE_BUTTON_LEFT,shift:=false):
	check(game.hits.has(key),key)
	if not game.hits.has(key):return
	var p:Vector2 = game.hits[key].get_center()
	check(game._hit(p)==key,key+" target")
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = button
		mouse.shift_pressed=shift
		mouse.pressed=down
		mouse.position = p
		root.push_input(mouse,true)
	await settle()

func snap(name:String):
	if save_to.is_empty(): return
	root.get_texture().get_image().save_png(save_to.path_join(name+".png"))

func furniture(i:int):
	await click("prop_view%d"%i)
	await click("furn%d"%i)

func open_scenes():
	if game.page!=3:await click("pg3")
	await click("shop_scenes")

func open_settings(advanced:=false):
	if game.page!=6:await click("pg6")
	if game.settings_more!=advanced:await click("settings_more")

func filled_slots() -> void:
	var frame:=root.get_texture().get_image()
	for x in [280,440,740]:
		var pixels:=0
		for j in range(122,205,3):
			for i in range(x-27,x+28,3):
				var pt:Vector2=game.body_origin+Vector2(i,j)*game.body_zoom
				var c:=frame.get_pixelv(Vector2i(pt*Vector2(frame.get_size())/Vector2(root.content_scale_size)))
				if c.b<0.635:pixels+=1
		if x==740 and game.d.counts[game.model.preview()]==0:
			check(pixels>12 and pixels<100,"unrevealed preview shows a small question mark")
		else:check(pixels>60,"visible preview at "+str(x))

func _run():
	game=load("res://main.tscn").instantiate()
	game.set_meta("external_test",true)
	root.add_child(game)
	game.cfg.mute=true
	game.note_time=0
	await settle()
	print("Windows transparency supported ",DisplayServer.is_window_transparency_available()," window ",root.transparent, " framebuffer ",root.transparent_bg)
	check(root.transparent and root.transparent_bg,"alpha")
	await click("run")
	check(not game.d.auto_print,"pause")
	await click("run")
	check(game.cfg.cast==[0,9] and game.model.preview()==15,"start with the frog and rooster")
	snap("Milkyfrog-Nursery")
	filled_slots()
	check(game.hits.has_all(["pg0","pg2","pg3","pg6"]),"four starter pages")
	for key in ["pg1","pg4","pg5","watch","shot","upgrade"]:
		check(not game.hits.has(key),"locked or retired: "+key)
	game.stage.last_story=2
	game._story("test",[0,9])
	check(game.cfg.stories.is_empty() and not game.taking_shot,"no auto recording before purchasing")
	game._activate("start")
	check(game.page==3 and game.shop_tab==game.Shop.TOOLS and game.d.phase=="idle","focus shortcut cannot bypass purchase")
	game._activate("shot")
	await settle()
	check(not game.taking_shot and game.cfg.album.is_empty(),"locked photo shortcut")
	game.note_time=0
	snap("Milkyfrog-Shop")
	await click("lang")
	snap("Shop-EN")
	await click("lang")
	await click("tool_album")
	check(game.d.coins==35 and not game.d.album_owned,"an unaffordable tool cannot be bought")
	await click("tool_focus")
	check(game.d.focus_owned and game.d.coins==10 and game.page==1,"buy and open focus")
	check(game.hits.has("nursery") and not game.hits.has("watch") and not game.hits.has("shot"),"idle dock stays compact")
	await click("pg3")
	await click("shop_tools")
	await click("tool_focus")
	check(game.d.coins==10 and game.page==1,"reopen without paying twice")
	await click("pg0")
	await click("parent0")
	await click("choose9")
	check(game.model.preview()==2,"rooster x rooster")
	check(game.model.copy_seconds_left()==60. and game.hits.has("rush") and game.model.rush_price()==2,"first egg can be rushed")
	var starting_balance:int=game.d.coins
	await click("rush")
	check(game.d.coins==starting_balance-2+game.model.FRESH_COINS,"quick discovery charged once")
	check(game.d.total==1 and game.d.counts[2]==1,"egg")
	await click("turn00")
	await click("parent1")
	await click("choose2")
	check(game.d.source==2 or game.d.source==0,"cycle A")
	await click("parent0")
	await click("choose0")
	check(game.model.preview()==7,"frog x egg")
	game.model.tick(game.model.copy_seconds_left())
	check(game.d.counts[7]==1,"poo")
	await click("pg3")
	await click("shop_tools")
	var coins_before:int=game.d.coins
	await click("tool_album")
	check(game.d.coins==coins_before-game.model.ALBUM_COST and game.d.album_owned and game.page==4,"album purchase")
	check(game.hits.has_all(["pg1","pg4","shot"]) and not game.hits.has("watch"),"tools in sidebar, idle watch hidden")
	game.note_time=0
	await settle()
	snap("Milkyfrog-Album")
	game.stage.last_story=2
	game._story("test",[0,9])
	game._story("test",[0,9])
	check(game.cfg.stories==[2],"record premiere once after unlock")
	await click("pg2")
	await click("pet0")
	await click("pet0")
	check(game.cfg.cast.count(0)==1 and game.d.counts[0]==1,"cannot place an unprinted twin")
	await click("pg0")
	await click("md0")
	game.cfg.newpet=false
	var wallet:int=game.d.coins
	check(game.model.copy_seconds_left()==3600. and game.hits.has("rush"),"clone has regular timer and rush")
	await click("rush")
	check(game.d.coins==wallet and game.d.rush_count==0,"unaffordable rush does not advance job")
	game.d.coins+=30
	await click("rush")
	check(game.d.coins==wallet and game.model.copy_seconds_left()==2700. and game.hits.has("rush") and game.model.rush_price()==60,"buy one rush")
	game.d.coins+=60
	await click("rush")
	check(game.d.coins==wallet and game.model.copy_seconds_left()==1800. and game.hits.has("rush") and game.model.rush_price()==120,"can rush again at twice the price")
	game.model.tick(game.model.copy_seconds_left())
	check(game.model.rush_price()==30,"new copy restores base cost")
	check(game.d.counts[0]==2 and game.cfg.cast.count(0)==1,"new copy available in family")
	game.cfg.newpet=true
	await click("md1")
	await click("pg2")
	var count:int=game.cfg.cast.count(0)
	var start_roster:Array=game.cfg.cast.duplicate()
	game.note_time=0
	await click("pet0")
	check(game.cfg.cast==start_roster and game.selected==0,"first click only previews current portrait")
	await click("pet9")
	check(game.cfg.cast==start_roster and game.selected==9,"switch portrait without adding")
	await click("pet0")
	check(game.cfg.cast==start_roster and game.selected==0,"returning to previous portrait selects only")
	await click("pg0")
	await click("pg2")
	await click("pet0")
	check(game.cfg.cast==start_roster,"reopening Family requires a fresh selection")
	snap("Milkyfrog-Family")
	await click("pet0")
	check(game.cfg.cast.count(0)==count+1 and game.selected==0,"second click on the same portrait adds one")
	await click("pet0")
	check(game.cfg.cast.size()==game.cfg.limit,"full desk stays within limit")
	await click("pet0",MOUSE_BUTTON_RIGHT)
	check(game.cfg.cast.count(0)==count and game.show_panel and game.page==2,"right click removes one and stays open")
	var roster:Array=game.cfg.cast.duplicate()
	await click("pet11")
	await click("pet11")
	await click("pet11",MOUSE_BUTTON_RIGHT)
	check(game.selected==11 and game.cfg.cast==roster and game.show_panel,"locked clue only")
	await click("pet18")
	check(game.selected==18 and not game.hits.has("try_clue") and not game.hits.has("cast_add") and not game.hits.has("clone_reward"),"locked reward has no clone or placement action")
	for id in [4,8,10,12]:check(not game.hits.has("pet%d"%id),"no retired gallery slot")
	await click("pet0",MOUSE_BUTTON_LEFT,true)
	check(game.selected==0 and game.cfg.cast==roster,"select only")
	await click("cast_add")
	check(game.cfg.cast.count(0)==count+1,"Twin")
	await click("cast_remove")
	check(game.cfg.cast.count(0)==count,"Remove one only")
	await click("pet2",MOUSE_BUTTON_LEFT,true)
	await click("use")
	check(game.d.source==2 and game.page==0,"switch")
	await click("parent1")
	await click("choose2")
	check(game.model.preview()==6,"egg x egg")
	await click("book")
	game.note_time=0
	await settle()
	snap("Milkyfrog-Recipes")
	await click("book_next")
	check(game.recipe_page==1,"journal page")
	await click("book_prev")
	await click("route6")
	check(game.d.source==7 and game.d.partner==7 and game.model.preview()==5,"two poos attract puppy")
	game.model.tick(game.model.copy_seconds_left())
	check(game.d.counts[5]==1 and game.d.tried.size()==3,"registered dog recipe")
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Dog")
	filled_slots()
	await click("md0")
	check(game.model.preview()==7,"one-parent clone")
	await click("md1")
	await click("new_pair")
	check(game.model.preview()>=0 and game.d.counts[game.model.preview()]==0,"new combination")
	await click("pg2")
	await click("pet15")
	await click("try_clue")
	check(game.model.preview()==15 and game.page==0,"load angel clue")
	game.model.tick(game.model.copy_seconds_left())
	check(game.d.counts[15]==1,"angel")
	check(not game.hits.has("pg5") and game.PAGES.size()==6,"no badges or mood selector")
	await click("parent0")
	for id in [4,8,10,12]:check(not game.hits.has("choose%d"%id),"no retired parent slot")
	await click("back")
	await click("pg3")
	await click("shop_tools")
	snap("Milkyfrog-Owned")
	await click("shop_props")
	for i in [3,4,9]:check(not game.hits.has("prop_view%d"%i),"retired item hidden")
	check(not game.hits.has("legacy_props"),"legacy drawer is conditional")
	game.d.coins=720
	await furniture(6)
	check(6 in game.d.placed,"furniture")
	check(game.d.coins==700 and game.model.price(2)==40,"first item 20, second 40")
	await click("prop_view8")
	check(game.d.placed==[8,6] and game.prop_selected==8,"select owned furniture without adding")
	await click("prop_view8")
	await click("furn8")
	check(game.d.placed.count(8)==3 and game.stage._prop_boxes.size()==4,"same furniture can have multiple instances")
	await click("store_prop8")
	await click("prop_view8",MOUSE_BUTTON_RIGHT)
	check(game.d.placed==[8,6] and game.d.coins==700 and game.page==3 and game.show_panel,"remove one at a time at no charge")
	await click("prop_view8")
	check(game.d.placed==[8,6],"right-click resets tile selection")
	await click("prop_view2")
	game.note_time=0
	await settle()
	snap("Milkyfrog-Furniture")
	await click("lang")
	snap("Furniture-EN")
	await click("lang")
	for i in [0,1,2,5,7,10]: await furniture(i)
	check(game.d.placed.size()==8 and game.stage._prop_boxes.size()==8,"eight visible furniture items")
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Eight")
	await furniture(11)
	check(game.d.coins==0,"total cost of all eight paid pieces")
	check(game.d.placed.size()==8 and 8 not in game.d.placed and 8 in game.d.owned,"ninth stores oldest item")
	for i in [0,1,2,5,7,10,11]: await click("prop_view%d"%i,MOUSE_BUTTON_RIGHT)
	await furniture(8)
	check(game.d.placed==[6,8],"restore plant and box only")
	game.d.owned.append(9)
	game.queue_redraw()
	await settle()
	await click("legacy_props")
	check(game.hits.has("prop_view9") and not game.hits.has("prop_view3"),"only purchased legacy items")
	await furniture(9)
	check(9 in game.d.placed and game.d.coins==0,"retired item placeable at no charge")
	await click("store_prop9")
	await click("legacy_props")
	await click("pg2")
	await click("pet0",MOUSE_BUTTON_LEFT,true)
	await click("family_traits")
	await click("unlock_trait1")
	check(game.d.coins==0 and not game.model.has_trait(0,1),"no purchase without coins")
	game.d.coins=185
	game.cfg.limit=10
	await click("unlock_trait1")
	check(game.d.coins==125 and game.model.has_trait(0,1),"paid unlock")
	await click("variant1")
	check(game.cfg.cast_traits.back()==1 and game._variant_count(1)==1,"giggly frog added")
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Traits")
	await click("lang")
	snap("Traits-EN")
	await click("lang")
	await click("species_next")
	check(game.selected==9 and game.hits.has("unlock_trait1"),"per species purchase")
	await click("species_prev")
	for t in [2,3]:await click("unlock_trait%d"%t)
	await click("pg2")
	await click("variant3")
	check(game.hits.has("swap_from0") and game.hits.has("swap_from1") and not game.hits.has("swap_from2"),"only present source traits are offered")
	snap("Milkyfrog-Swap")
	await click("swap_cancel")
	check(game._variant_count(0)==1 and game._variant_count(3)==0,"cancel conversion")
	await click("variant3")
	await click("swap_from0")
	check(game._variant_count(3)==1 and game._variant_count(1)==1 and game._variant_count(0)==0 and game.cfg.cast.count(0)==game.d.counts[0] and game.d.coins==5,"gallery swaps an existing copy when inventory is exhausted")
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Variants")
	await click("family_traits")
	check(not game.hits.has("variant0") and game.hits.has("trade0") and not game.hits.has("recall0"),"full roster offers conversion, not a spare normal")
	await click("trade0")
	await click("swap_from3")
	check(game._variant_count(0)==1 and game._variant_count(1)==1 and game._variant_count(3)==0,"swap into normal")
	await click("recall0")
	check(game._variant_count(0)==0 and game._variant_count(1)==1,"remove a normal without removing other traits")
	await click("variant0")
	await click("recall0")
	await click("variant3")
	check(game._variant_count(3)==1 and game._variant_count(1)==1 and game.d.coins==5,"add named trait after recall for free")
	game.note_time=0
	game.queue_redraw()
	await settle()
	game.d.counts[0]+=4
	game.queue_redraw()
	await settle()
	await click("variant0")
	await click("variant1")
	await click("variant2")
	check(game._variant_count(0)==1 and game._variant_count(1)==2 and game._variant_count(2)==1 and game._variant_count(3)==1,"all four types counted separately")
	snap("Milkyfrog-Counts")
	for t in [2,1,0]:await click("recall%d"%t)
	game.d.counts[0]-=4
	await click("pg2")
	await click("variant1",MOUSE_BUTTON_RIGHT)
	check(game._variant_count(1)==0 and game._variant_count(3)==1,"only the named variant removed")
	await click("variant3",MOUSE_BUTTON_RIGHT)
	game.cfg.limit=5
	game._sync_cast()
	await click("pg4")
	await click("shoot")
	await settle()
	check(not game.taking_shot,"photo")
	await click("pg1")
	await click("focus_min-")
	check(game.d.focus_min==24,"minutes")
	await click("focus_min+")
	await click("start")
	game.model.tick(378)
	check(game.d.phase=="focus" and game.d.remaining==1122,"focus")
	game.note_time=0
	game._stats()
	game.queue_redraw()
	for b in game.stage._buddies:
		b.x=b.home
		b.vx=0
		b.vy=0
		b.y=0
		b.motion=0
	for frame in 28:await process_frame
	await settle()
	snap("Milkyfrog-Focus")
	check(game.stage._quiet,"quiet focus")
	await click("pause")
	check(game.hits.has("watch") and game.d.paused,"pause keeps timer")
	await click("pause")
	game.model.tick(1122)
	check(game.d.phase=="extra" and game.d.rounds==1,"flexible overtime")
	game._activate("stop")
	game._activate("quick_close")
	await settle()
	check(not game.hits.has("watch"),"finishing hides clock")
	await click("pg0")
	game.model.set_pair(7,7)
	game.cfg.cast=[7,0,2,5,9]
	game.stage.sync_cast([],[])
	game._sync_cast()
	for b in game.stage._buddies:
		b.x=b.home
		b.target=b.home
		b.wait=8
		b.celebrating=0
		b.activity=0
		b.message_time=0
		b.vx=0
		b.vy=0
		b.y=0
		b.motion=0
		b.prop=-1
		b.use_time=0
		if b.id==0:
			b.reaction=1.6
			b.message="哈哈哈"
			b.message_time=1.5
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Preview")
	await click("collapse")
	check(not game.show_panel,"fold")
	await click("nursery")
	check(game.page==0 and game.show_panel,"open from dock")
	await click("pg6")
	check(game.hits.has_all(["settings_more","scale-","scale+","screen-","screen+","behind","fullscreen","startup","hide_ui"]) and not game.hits.has("limit+"),"everyday settings")
	check(not game.hits.has("debug") and not game.hits.has("space3"),"advanced options and scene changes leave basic settings")
	snap("Milkyfrog-Settings")
	var before_screen:int=game.cfg.screen
	await click("screen+")
	await click("screen-")
	check(game.cfg.screen==before_screen,"monitor selection round trip")
	await click("settings_more")
	check(game.hits.has_all(["restore_windows","debug","newpet","mute","quiet"]) and not game.hits.has("screen+"),"advanced settings")
	check(not game.hits.has("debug_reset"),"reset hidden when disabled")
	await click("settings_more")
	check(game.startup_state==game.Startup.UNAVAILABLE,"no login integration in test profile")
	check(not game.hits.startup.intersects(game.hits.behind),"independent desktop and login toggles")
	await click("startup")
	check(game.startup_state==game.Startup.UNAVAILABLE and not game.cfg.has("startup"),"test click does not modify login items or save")
	game.startup_state=game.Startup.MOVED
	game.queue_redraw()
	await settle()
	check(game.hits.has("startup_update") and not game.hits.startup.intersects(game.hits.startup_update),"moved app offers separate path update")
	await click("startup_update")
	check(game.startup_state==game.Startup.UNAVAILABLE and not game.hits.has("startup_update"),"test update stays isolated")
	game.note_time=0
	await click("behind")
	check(game.cfg.behind,"desktop layer on")
	await click("behind")
	check(not game.cfg.behind,"desktop layer off")
	game._activate("debug_reset")
	check(not game.reset_pending,"cannot enter reset without debug")
	await open_scenes()
	check(game.hits.has("cap1+") and not game.hits.has("cap3+"),"only owned scenes show capacity controls")
	for i in 6:await click("cap1+")
	check(game.cfg.limit==10,"limit capped at 10")
	await click("pg2")
	for id in game.model.BREEDABLE:
		game.d.counts[id]=1
		game.d.seen[id]=Time.get_date_string_from_system()
	game.d.counts[11]=0
	game.inbox.activate("mail_all")
	check(game.model.set_pair(3,3),"last missing species is cat")
	game.model._copy(false,Time.get_unix_time_from_system())
	check(game.d.counts[18]==1 and game.cfg.cast.front()==18 and game.stage._buddies[0].id==18,"collection reward arrives on the desk")
	game.note_time=0
	await settle()
	check(game.inbox._current().get("kind")=="gift" and not game.reward_notice,"persistent deepmilk card takes priority over discovery")
	await click("pet18")
	check(game.hits.has_all(["family_traits","clone_reward"]) and not game.hits.has("use") and not game.hits.has("use_b"),"reward offers cloning but no parent actions")
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Deepmilk")
	await click("pet18")
	check(game.cfg.cast.count(18)==1,"one unprinted gift on the desk")
	await click("pet18",MOUSE_BUTTON_RIGHT)
	check(18 not in game.cfg.cast,"return reward to collection")
	await click("pet18")
	await click("pet18")
	check(game.cfg.cast.count(18)==1,"bring back the same reward")
	await click("pet18",MOUSE_BUTTON_RIGHT)
	await click("pet11",MOUSE_BUTTON_RIGHT)
	await click("pet18")
	await click("clone_reward")
	check(game.page==0 and game.d.mode==0 and game.model.preview()==18 and game.hits.has("rush"),"gallery switches to a deepmilk clone")
	await click("parent0")
	check(game.hits.has("choose18"),"clone picker includes the gift")
	snap("Milkyfrog-Clone-Picker")
	await click("choose11")
	await click("turn01")
	check(game.d.source==18,"clone arrow includes the gift")
	await click("turn01")
	check(game.d.source==0,"clone arrow wraps after deepmilk")
	await click("parent0")
	await click("choose18")
	game.model.tick(game.model.copy_seconds_left())
	await settle()
	check(game.d.counts[18]==2 and not game.reward_notice,"second whale is a normal print")
	await click("pg2")
	await click("pet18")
	if game.cfg.cast.count(18)==0:await click("pet18")
	await click("pet18")
	await click("pet18")
	check(game.cfg.cast.count(18)==2,"place both copies but no more")
	await click("pet18",MOUSE_BUTTON_RIGHT)
	await click("pet18",MOUSE_BUTTON_RIGHT)
	await click("pg0")
	await click("md1")
	check(game.d.mode==1 and game.model.can_pair(game.d.source,game.d.partner),"switching out of whale clone returns to valid parents")
	await click("parent0")
	check(not game.hits.has("choose18"),"reward excluded from picker")
	await click("choose11")
	await click("turn01")
	check(game.d.source==0,"arrow skips the reward and wraps to the first parent")
	game._use(18)
	await settle()
	check(game.d.source==18 and game.d.mode==0 and game.page==0,"drop whale into nursery selects exact-copy mode")
	await click("pg2")
	for id in [1,6,15,11,13]:
		var before:int=game.cfg.cast.size()
		await click("pet%d"%id)
		check(game.cfg.cast.size()==before and game.selected==id,"read details before adding %d"%id)
		await click("pet%d"%id)
	check(game.cfg.cast.size()==10 and game.stage._buddies.size()==10,"full desk of ten")
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Ten")
	await open_settings(true)
	await click("boost1")
	check(game.model.copy_speed()==120.0,"debug rate")
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Debug-settings")
	await click("update")
	check(game.updater._state.is_empty() and game.updater._request==null and not game.shutting_down,"update stays offline during tests")
	check(game.update_status=="unsupported" and game._update_failed(),"test profile cannot install")
	var initial_lang:String=game.d.lang
	for status in ["network","slow","disk","invalid","save","restored","latest","updated"]:
		game.update_status=status
		check(game._update_failed()==(status not in ["latest","updated"]),"update status "+status)
		game.d.lang="zh"
		var zh:String=game._update_hint()
		game.d.lang="en"
		check(not zh.is_empty() and zh!=game._update_hint(),"localized update status "+status)
	game.d.lang=initial_lang
	game.update_status="network"
	game.note_time=0
	game.queue_redraw()
	await settle()
	snap("Milkyfrog-Update-Failed")
	await click("pg0")
	await click("pg6")
	check(game.update_status=="network" and not game.hits.update.intersects(game.hits.hidetray),"retry remains available after changing tabs")
	await click("update")
	check(game.update_status=="unsupported" and game.updater._request==null,"retry replaces the result without network access")
	game.update_status=""
	game.note_time=0
	await open_settings(true)
	await click("debug_reset")
	check(game.reset_pending and game.hits.size()==2 and not game.stage.is_processing_input(),"modal blocks other inputs")
	snap("Milkyfrog-Reset")
	var esc:=InputEventKey.new()
	esc.pressed=true
	esc.keycode=KEY_ESCAPE
	root.push_input(esc,true)
	await settle()
	check(not game.reset_pending and game.show_panel and game.d.total>0 and game.stage.is_processing_input(),"escape cancels reset")
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=KEY_F7
	root.push_input(event,true)
	await settle()
	check(game.stage._scene==0 and game.stage._actors.size()==game.cfg.cast.size(),"debug all jump")
	game.stage._end_scene()
	await click("debug")
	check(game.model.copy_speed()==1.0,"debug disabled")
	await open_scenes()
	check(game.hits.has_all(["space0","space3","tool_playground"]) and not game.hits.has("space2"),"three desktop scenes and playground, no mini")
	game.d.coins=game.model.space_price(3)-1
	await click("space3")
	check(game.cfg.space==1 and not game.model.has_space(3) and game.d.coins==game.model.space_price(3)-1,"cannot buy a scene without enough coins")
	game.d.coins=game.model.space_price(0)+game.model.space_price(3)
	await click("space3")
	check(game.cfg.space==3 and game.model.has_space(3) and game.d.coins==game.model.space_price(0),"buy and enter roam")
	await click("cap1-")
	check(game.cfg.limits["1"]==9 and game.cfg.limit==10 and game.cfg.space==3,"adjust an inactive scene in place")
	await click("cap1+")
	await click("cap3+",MOUSE_BUTTON_LEFT,true)
	check(game.cfg.limit==15,"shift adds five in roam")
	for i in 18:await click("cap3+",MOUSE_BUTTON_LEFT,true)
	check(game.cfg.limit==100 and game.stage._buddies.size()==10,"raising to the roaming cap does not grant pets")
	for i in 18:await click("cap3-",MOUSE_BUTTON_LEFT,true)
	check(game.cfg.limit==10,"shift removes five in roam")
	await click("cap3-")
	check(game.cfg.limit==9 and game.stage._buddies.size()==9,"roam has its own pet limit")
	await click("collapse")
	var expected_size:Vector2i=game.work_area.size
	if OS.get_name()=="Windows":expected_size.y-=1
	check(game.stage._roam and root.position==game.work_area.position and root.size==expected_size,"roam covers the workspace without triggering maximization")
	await click("toggle")
	await open_scenes()
	await click("space1")
	check(game.cfg.limit==10 and game.stage._buddies.size()==10,"corner pet limit restored")
	await open_scenes()
	await click("space0")
	check(game.cfg.space==0 and game.model.has_space(0) and game.d.coins==0,"buy and enter strip")
	var initial_walk:int=game.cfg.limit
	await open_scenes()
	for i in 5:await click("cap0+",MOUSE_BUTTON_LEFT,true)
	check(game.cfg.limit==20,"walk cap")
	for i in range(game.cfg.limit-initial_walk):await click("cap0-")
	await open_scenes()
	await click("space3")
	await open_scenes()
	await click("space0")
	check(game.cfg.space==0 and game.d.coins==0,"revisit scenes at no charge")
	await open_settings()
	var strip_limit:int=game.cfg.limit
	await click("scale-")
	check(game.cfg.scale==90 and game.cfg.space==0,"monitor")
	await click("lang")
	check(game.d.lang=="en","english")
	await click("pg0")
	await click("book")
	snap("Recipes-EN")
	await click("back")
	await open_settings(true)
	await click("boost2")
	await click("debug_reset")
	snap("Reset-EN")
	await click("reset_cancel")
	await click("pg4")
	await settle()
	check(not game.hits.has("story"),"album has no random skit button")
	game.stage._next_story=0.
	game.stage._advance_scene(.05)
	check(game.stage._scene>=0,"automatic skits still play")
	await open_settings(true)
	await click("debug_reset")
	await click("reset_confirm")
	check(not game.reset_pending and game.page==0 and game.cfg.cast==[0,9],"reset switches to fresh nursery")
	check(game.stage._buddies.size()==2 and game.stage._scene==-1 and game.stage._puffs.is_empty(),"reset clears performance")
	check(game.d.total==0 and game.d.tried.is_empty() and game.cfg.stories.is_empty() and game.d.rounds==0,"no old progress")
	check(not game.d.focus_owned and not game.d.album_owned and not game.hits.has("watch") and not game.hits.has("shot"),"tools locked on reset")
	check(game.cfg.limit==strip_limit and game.cfg.limits["1"]==10 and game.cfg.limits["3"]==9 and not game.d.auto_print and game.model.copy_speed()==600.,"keep settings, no surprise copies")
	game.model.tick(5.)
	check(game.d.total==0,"600x still paused")
	await click("run")
	game.model.tick(game.model.copy_seconds_left())
	check(game.d.counts[15]==1 and game.d.total==1,"clean first breeding")
	print("UI actions ",checks," checks, ",errors," failures")
	quit(errors)
