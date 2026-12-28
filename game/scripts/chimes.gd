extends AudioStreamPlayer
## Local foley. Bake a few small mono buffers once, without touching the game's RNG.

const RATE := 24000
var _buffers: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _next_tap := 0

func _ready() -> void:
	_rng.seed = 17107
	_buffers.done = _make("done", 0.94)
	_buffers["print"] = _make("print", 0.34)
	_buffers.tap = _make("tap", 0.145)
	_buffers.gold = _make("gold", 0.25)

func play_cue(kind: String) -> void:
	if not _buffers.has(kind):
		return
	# Don't let a print finishing at the same time cut off the timer bell.
	if playing and stream == _buffers.done and kind != "done":
		return
	if kind == "tap":
		var now := Time.get_ticks_msec()
		if now < _next_tap or (playing and stream in [_buffers["print"],_buffers.gold]):
			return
		_next_tap = now + 90
	stream = _buffers[kind]
	pitch_scale = _rng.randf_range(0.94, 1.06) if kind == "tap" else 1.0
	play()

func _make(kind: String, seconds: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	var frames := roundi(seconds * RATE)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	var low := 0.0
	var high := 0.0
	for i in frames:
		var t := float(i) / RATE
		var x := 0.0
		match kind:
			"done":
				# A felt mallet against a small ceramic desk bell.
				x = (0.25 * sin(TAU * 824.0 * t) + 0.085 * sin(TAU * 826.3 * t)) * exp(-4.9 * t)
				x += 0.073 * sin(TAU * 1912.0 * t) * exp(-10.2 * t)
				x += 0.032 * sin(TAU * 3147.0 * t) * exp(-21.0 * t)
				x += 0.064 * sin(TAU * 242.0 * t) * exp(-77.0 * t)
			"print":
				# The paper sliding between the rollers, then a soft tray clack.
				var white := _rng.randf_range(-1.0, 1.0)
				low += 0.48 * (white - low)
				high += 0.10 * (low - high)
				var roll := (1.0 - exp(-27.0 * t)) * (1.0 - smoothstep(0.15, 0.25, t))
				x = (0.115 * (low - high) + 0.036 * sin(TAU * (195.0 + 74.0 * t) * t)) * roll
				var s := maxf(t - 0.198, 0.0)
				x += (0.18 * sin(TAU * (216.0 - 370.0 * s) * s) + 0.105 * (low - high)) * exp(-40.0 * s) * smoothstep(0.0, 0.002, s)
			"gold":
				# Short, inharmonic metal impact with a muted click underneath.
				x = 0.16 * sin(TAU * 1368.0 * t) * exp(-19.0 * t)
				x += 0.10 * sin(TAU * 3023.0 * t) * exp(-24.0 * t)
				x += 0.052 * sin(TAU * 4930.0 * t) * exp(-40.0 * t)
				x += 0.17 * sin(TAU * 369.0 * t) * exp(-134.0 * t)
			"tap":
				# A soft rubbery pop with a smooth pitch bend.
				var phase := TAU * (370.0 * t + 6.7 * (1.0 - exp(-52.0 * t)))
				x = (0.19 * sin(phase) + 0.042 * sin(phase * 2.19)) * exp(-34.0 * t)
		x *= smoothstep(0.0, 0.003, t) * smoothstep(0.0, 0.015, seconds - t)
		pcm.encode_s16(i * 2, roundi(clampf(x, -1.0, 1.0) * 32767.0))
	wav.data = pcm
	return wav
