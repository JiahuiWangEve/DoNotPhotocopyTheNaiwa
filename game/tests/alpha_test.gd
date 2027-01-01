extends SceneTree
# A visual optimisation may never invent a contact, change its depth or
# select a different hit pixel. Exercise all live species in both directions.
const Stage=preload("res://scripts/stage.gd")
const Oracle=preload("res://tests/reference_contact.gd")
const Model=preload("res://scripts/model.gd")
func _init():
	run.call_deferred()
func run():
	var stage:=Stage.new()
	root.add_child(stage)
	stage.set_process(false)
	var bank=load("res://scripts/atlas.gd").new()
	bank.setup()
	stage.expressions=bank.expressions
	stage.setup(bank.pets,[],bank.printer,ThemeDB.fallback_font)
	stage.configure(1920,1080,"zh",false,false,0,0.,true)
	stage.sync_cast(Model.ACTIVE,[])
	var rng:=RandomNumberGenerator.new()
	rng.seed=7411
	var hits:=0
	var misses:=0
	for i in 480:
		var a=stage._buddies[i%16]
		var b=stage._buddies[(i+1+rng.randi_range(0,14))%16]
		for pet in [a,b]:
			pet.lean=rng.randf_range(-PI,PI)
			pet.zoom=rng.randf_range(.4,1.2)
			pet.flip=bool(i%2)
			pet.center=Vector2(200,200)
			if pet==b:pet.center+=Vector2(rng.randf_range(-96,96),rng.randf_range(-68,68))
			stage._alpha_pose(pet)
		for vertical in [false,true]:
			for cutoff in [1.,INF]:
				var expected:=Oracle._alpha_contact(a,b,cutoff,vertical)
				var actual:=stage._alpha_contact(a,b,cutoff,vertical)
				if actual!=expected:
					printerr("FAIL ",i," ",actual," vs ",expected)
					quit(1)
					return
				if actual.x>0:hits+=1
				else:misses+=1
	print("Exact samples ",hits," hits and ",misses," misses")
	stage.free()
	quit(0 if hits>0 and misses>0 else 1)
