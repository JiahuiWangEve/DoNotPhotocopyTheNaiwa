extends RefCounted
## One small transient state per live pet, never shared by species or save.
const MODES := ["calm", "happy", "angry", "lazy"]
const DURATION := {"calm":0., "happy":18., "angry":11., "lazy":23.}
enum Trait { NORMAL, CHEERFUL, HOTHEADED, SLEEPY }

var mode := "calm"
var shown := "calm"
var intensity := 0.0
var remaining := 0.0
var elapsed := 0.0
var quiet_time := 0.0
var toss_window := 0.0
var can_share := false
var cheer_attempts := {}
var laugh_chain:Array=[]
var skip_time := 0.0
var skip_twice := false

func set_mode(next:String, duration:float=-1., first_hand:=true) -> void:
	laugh_chain=[]
	if next!="happy":cheer_attempts.clear()
	mode = next
	remaining = float(DURATION[mode]) if duration < 0. else duration
	elapsed = 0.
	can_share = first_hand and mode in ["happy","angry"]
	quiet_time = 8.
	toss_window = 0.
	skip_time = .8
	skip_twice = false

func tick(dt:float, quiet:bool) -> void:
	toss_window = maxf(0.,toss_window-dt)
	if not quiet:
		quiet_time = maxf(0.,quiet_time-dt)
		elapsed += dt
		if mode!="calm":
			remaining -= dt
			if remaining <= 0.: set_mode("calm")
	var goal := "calm" if quiet else mode
	# Always pass through the natural colour, without a jump between two hues.
	if shown != goal:
		intensity = move_toward(intensity,0.,dt*3.3)
		if intensity <= 0.: shown = goal
	elif shown != "calm":
		intensity = move_toward(intensity,1.,dt*2.2)

static func ink(which:String,amount:=1.) -> Color:
	var band:=MODES.find(which)
	if band<=0 or amount<=0.: return Color.WHITE
	return Color(0.,band/8.,smoothstep(0.,1.,amount),1.)
