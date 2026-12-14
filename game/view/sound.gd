extends Node
## Small, self-contained sound bank. Synthesis and pitch variation never use the
## simulation's random stream. Playback has no effect on the combat clock.

const SAMPLE_RATE := 22050
const VOICES := 5
const GAP_MS := {"tap": 45, "hit": 95, "kill": 125, "breach": 180, "summon": 90}
const HIT_PITCHES := [1.0, 0.94, 1.06, 0.98, 1.03]

var _bank: Dictionary[String, AudioStreamWAV] = {}
var _voices: Array[AudioStreamPlayer] = []
var _last_ms: Dictionary = {}
var _music := AudioStreamPlayer.new()
var _music_level := 0.0
var _muted := false
var _paused := false
var _hit_index := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)
	_build_bank()


func _exit_tree() -> void:
	_music.stop()
	_music.stream = null
	for player in _voices:
		player.stream_paused = false
		player.stop()
		player.stream = null


func start_music() -> void:
	# A quiet eight-bar loop of low fifths and distant chimes.
	var layers := []
	var notes := [220.0,329.63,440.0,392.0,293.66,246.94,329.63,220.0]
	for i in notes.size():
		var at := i*3.0
		var root: float = notes[i]/2
		layers.append([at,3.0,root,root,.044])
		layers.append([at,3.0,root*1.5,root*1.5,.025])
		layers.append([at+.75,2.25,root*4,root*4,.034])
		if i%2 == 0:
			layers.append([at+1.5,1.5,root*6,root*6,.018])
	var track := _render(layers)
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_end = track.data.size()/2
	_music.stream = track
	_music.volume_linear = 0
	_music.play()


func set_levels(music: int, effects: int) -> void:
	_music_level = music/100.0
	_music.volume_linear = 0.0 if _muted else _music_level
	for voice in _voices:
		voice.volume_linear = effects/100.0


func set_muted(value: bool) -> void:
	_muted = value
	_music.volume_linear = 0.0 if value else _music_level
	if value:
		for player in _voices:
			player.stop()


func set_paused(value: bool) -> void:
	_paused = value
	# The first voice belongs to the UI, which stays usable during tactical pause.
	for i in range(1, _voices.size()):
		_voices[i].stream_paused = value


func play_cue(id: String) -> void:
	if _muted or not _bank.has(id) or (_paused and id != "tap"):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(id, -1000)) < int(GAP_MS.get(id, 0)):
		return
	# Reserve one voice for important feedback, even in a crowd.
	var slot := 0
	if id == "hit" or id == "kill":
		slot = 2
		while slot < VOICES and _voices[slot].playing:
			slot += 1
		if slot == VOICES:
			return
	elif id != "tap":
		slot = 1
		if id in ["start", "win", "lose"]:
			for i in range(2, VOICES):
				_voices[i].stop()
			_last_ms.clear()
	_last_ms[id] = now
	var player := _voices[slot]
	player.stream = _bank[id]
	if id == "hit" or id == "kill":
		player.pitch_scale = HIT_PITCHES[_hit_index]
		_hit_index = (_hit_index + 1) % HIT_PITCHES.size()
	player.play()


func _build_bank() -> void:
	# Each layer is [onset seconds, length seconds, start Hz, end Hz, gain].
	# A zero start frequency makes a short filtered breath instead of a tone.
	_bank["tap"] = _render([[0, 0.085, 910, 790, 0.10], [0, 0.05, 1530, 1470, 0.04]])
	_bank["summon"] = _render([
		[0, 0.26, 185, 310, 0.13], [0.035, 0.3, 370, 370, 0.11],
		[0.105, 0.39, 554, 554, 0.12], [0.115, 0.2, 1136, 1136, 0.032]])
	_bank["hit"] = _render([
		[0, 0.105, 240, 85, 0.11], [0, 0.055, 0, 0, 0.085], [0.008, 0.075, 625, 480, 0.043]])
	_bank["kill"] = _render([
		[0, 0.15, 455, 189, 0.087], [0.04, 0.205, 256, 90, 0.105], [0, 0.22, 0, 0, 0.08]])
	_bank["breach"] = _render([
		[0, 0.52, 152, 75, 0.14], [0, 0.28, 0, 0, 0.12],
		[0.06, 0.56, 228, 164, 0.10], [0.06, 0.53, 236, 172, 0.082]])
	_bank["burst"] = _render([
		[0, 0.18, 120, 540, 0.095], [0.11, 0.53, 182, 56, 0.16],
		[0.04, 0.74, 0, 0, 0.20], [0.12, 0.46, 380, 142, 0.065]])
	_bank["start"] = _render([
		[0, 1.15, 220, 220, 0.115], [0, 0.86, 442, 442, 0.077],
		[0, 0.5, 593, 593, 0.048], [0, 0.36, 928, 928, 0.042],
		[0.24, 0.92, 330, 330, 0.086]])
	_bank["win"] = _render([
		[0, 0.52, 294, 294, 0.14], [0.115, 0.58, 370, 370, 0.13],
		[0.23, 0.68, 440, 440, 0.13], [0.4, 0.88, 587, 587, 0.15],
		[0.4, 0.86, 294, 294, 0.085], [0.41, 0.42, 1178, 1178, 0.032]])
	_bank["lose"] = _render([
		[0, 0.65, 330, 330, 0.11], [0.18, 0.72, 277, 276, 0.107],
		[0.42, 0.91, 220, 219, 0.128], [0.42, 0.85, 110, 106, 0.112]])


func _render(layers: Array) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1809
	for layer: Array in layers:
		var offset := roundi(float(layer[0]) * SAMPLE_RATE)
		var count := roundi(float(layer[1]) * SAMPLE_RATE)
		if offset + count > mix.size():
			mix.resize(offset + count)
		var start_hz := float(layer[2])
		var end_hz := float(layer[3])
		var gain := float(layer[4])
		var phase := 0.0
		var noise := 0.0
		for i in count:
			var progress := float(i) / (count - 1)
			var tail := 1.0 - progress
			var envelope := minf(1.0, float(i) / 80.0) * tail * tail * tail
			if start_hz == 0.0:
				noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.34)
				mix[offset + i] += noise * envelope * gain
			else:
				phase += TAU * lerpf(start_hz, end_hz, progress) / SAMPLE_RATE
				mix[offset + i] += sin(phase) * envelope * gain

	# Worst-case peak is below full scale even if all five voices coincide.
	var pcm := PackedByteArray()
	pcm.resize(mix.size() * 2)
	for i in mix.size():
		pcm.encode_s16(i * 2, roundi(32767.0 * clampf(mix[i], -0.18, 0.18)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
