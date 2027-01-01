extends SceneTree
const Model=preload("res://scripts/model.gd")
class SampleStage:
	extends "res://scripts/stage.gd"
	var contacts:=0
	var steps:=0
	func _resolve_contacts(dt:float)->void:
		var now:=Time.get_ticks_usec()
		super._resolve_contacts(dt)
		contacts+=Time.get_ticks_usec()-now
		steps+=1
class SampleSocial:
	extends "res://scripts/social.gd"
	var usecs:=0
	func tick(s,dt:float)->void:
		var now:=Time.get_ticks_usec()
		super.tick(s,dt)
		usecs+=Time.get_ticks_usec()-now
func _init():
	run.call_deferred()
func run():
	var atlas=preload("res://scripts/atlas.gd").new()
	atlas.setup()
	var group:=[10,40,48,-48,100] if "--full" in OS.get_cmdline_user_args() else [40,48,-48]
	for scenario in group:
		var n:=absi(scenario)
		var st:=SampleStage.new()
		var social:=SampleSocial.new()
		st.social=social
		root.add_child(st)
		st.set_process(false)
		st.expressions=atlas.expressions
		st.setup(atlas.pets,atlas.props,atlas.printer,ThemeDB.fallback_font)
		st.silent=true
		st._rng.seed=182
		st.configure(1920,1080,"zh",false,false,0,0.,true)
		var ids:=[]
		for i in n:ids.append(Model.ACTIVE[i%Model.ACTIVE.size()])
		st.sync_cast(ids,[])
		social.enabled=true
		if scenario<0:
			for i in range(0,n,7):st.set_mood(i,"angry")
		var times:=[]
		var total:=0
		for i in 330:
			if i==30:
				st.contacts=0
				st.steps=0
				social.usecs=0
			var start:=Time.get_ticks_usec()
			st._process(1./30.)
			var t:=Time.get_ticks_usec()-start
			if i>=30:
				total+=t
				times.append(t)
		times.sort()
		print("SAMPLE ",n," angry" if scenario<0 else " normal"," mean/median/p95 ms, steps, contacts ms, social ms: ",[total/300000.,times[149]/1000.,times[284]/1000.,st.steps/300.,st.contacts/300000.,social.usecs/300000.])
		st.free()
	quit()
