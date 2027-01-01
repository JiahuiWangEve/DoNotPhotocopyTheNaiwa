extends SceneTree

var stage
var touched := 0
var selected := -1
var stories := []
func _init() -> void:
	_run.call_deferred()

func _button(p:Vector2, down:bool):
	var mouse = InputEventMouseButton.new()
	mouse.position = p + stage.position
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = down
	stage._input(mouse)

func _motion(p:Vector2):
	var mouse = InputEventMouseMotion.new()
	mouse.position = p + stage.position
	stage._input(mouse)

func _sim(n:int) -> void:
	for k in n:
		stage._process(0.048)

func _run() -> void:
	root.visible = true
	print("window visible ",root.visible)
	stage = load("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.position = Vector2(0,510)
	stage.set_process(false)
	var atlas = load("res://scripts/atlas.gd").new()
	atlas.setup()
	assert(atlas.pets.size() == 20)
	stage.expressions=atlas.expressions
	stage._rng.seed=182
	for id in atlas.pets.size():
		print("Actor ", id, " dimensions ", atlas.pets[id].get_size())
	stage.setup(atlas.pets, atlas.props, atlas.printer, ThemeDB.fallback_font)
	stage.story.connect(func(title,cast_ids): stories.append([title,cast_ids]))
	stage.choose_source.connect(func(id): selected = id)
	stage.nursery_box=Rect2(775,99,64,64)
	stage.touched.connect(func(_id): touched += 1)
	stage.configure(860,200,"zh",false,false,0,0.2)
	stage.sync_cast([0],[8])
	await process_frame
	assert(stage.hit_rects().size() == 2)
	var first = stage._buddies[0]
	_button(first.center,true)
	_button(first.center,false)
	assert(touched == 1 and first.vy>0.)
	stage.set_mood(0,"happy")
	_sim(4)
	assert(first.joy_laugh)
	var copier = stage.nursery_box.get_center()
	# The laugh animation is anchored at the feet. Its centre coordinate
	# lies in the transparent gap between the toes, not on the body.
	var belly:Vector2=first.center-Vector2(0,first.size.y*0.46)
	assert(stage._actor_at(belly)==first)
	_button(belly,true)
	_motion(copier)
	assert(stage.hit_rects().size() == 1)
	assert(stage._dragging and stage._held==first)
	_button(copier,false)
	assert(selected == 0)
	_sim(53)
	print("Touch, drag to nursery avatar and transformed coordinates OK")
	for id in atlas.pets.size():
		stage.sync_cast([id],[id % 12])
		stage.celebrate(id)
		_sim(34)
		var b = stage._buddies[0]
		_button(b.center,true)
		_button(b.center,false)
		if id==18:
			assert(b.message=="服务器繁忙" and b.message_time>0.)
			stage.set_mood(0,"happy")
			_button(b.center,true)
			_button(b.center,false)
			assert(b.message=="我会稳稳地接住你~")
		_sim(10)
		await process_frame
		stage._visit_prop(0)
		_sim(45)
		await process_frame
		_sim(90)
		assert(not b.box.has_area() == false)
	print("20 tap responses and 12 prop interactions OK")
	stage.sync_cast([0,2,7,17,5,12,10,9],[0,2,6,7])
	for k in 20:
		stage.replay(k)
		_sim(62)
		await process_frame
		_sim(60)
		assert(stage.last_story == k)
		print(k, " ", stories.back())
	stage.configure(1440,900,"en",true,false,7,0.75,true)
	_sim(400)
	await process_frame
	assert(stage.hit_rects().size() == 12)
	assert(stage._buddies[0].floor_y != stage._buddies[1].floor_y)
	for width in [320,480,1000,2500]:
		stage.configure(width,200,"en",false,false,7,0.75)
		for i in 80:
			_sim(90)
			for b in stage._buddies:
				assert(b.x >= 0 and b.x <= stage._right and b.box.size.x > 0)
	print("Window resize, simulation and replay pass. ",stories.size(), " stories.")
	stage.free()
	quit(0)
