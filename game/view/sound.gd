extends Node
## Small, self-contained sound bank. Synthesis and pitch variation never use the
## simulation's random stream. Playback has no effect on the combat clock.

const SAMPLE_RATE := 22050
const VOICES := 6
const SEAL := VOICES - 1
const BED_RATE := 11025
const BED_SECONDS := 6
const CROSSFADE := 0.38
const UI_CUES := ["tap","page","stitch","bell","stamp","defeat"]
const GAP_MS := {"tap": 45, "hit": 95, "kill": 125, "breach": 180, "summon": 90}
const HIT_PITCHES := [1.0, 0.94, 1.06, 0.98, 1.03]

var _bank: Dictionary[String, AudioStreamWAV] = {}
var _voices: Array[AudioStreamPlayer] = []
var _last_ms: Dictionary = {}
var _muted := false
var _paused := false
var _hit_index := 0
var _suspended := false
var _unfocused := false
var _bgm_volume := 0.8
var _sfx_volume := 0.85
var _beds: Dictionary[String,AudioStreamPlayer] = {}
var _levels: Dictionary[String,float] = {}
var _scene := ""
static var _loops: Dictionary[String,AudioStreamWAV] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)
	_build_bank()
	for key: String in ["camp","battle","boss"]:
		if not _loops.has(key):
			_loops[key] = _render_bed(key)
		var bed := AudioStreamPlayer.new()
		bed.stream = _loops[key]
		bed.volume_linear = 0
		add_child(bed)
		_beds[key] = bed
		_levels[key] = 0.0
	_apply_gain()


func _exit_tree() -> void:
	for player in _voices + _beds.values():
		player.stream_paused = false
		player.stop()
		player.stream = null


func set_bgm_volume(v: float) -> void:
	_bgm_volume = clampf(v,0,1)
	_apply_gain()

func set_sfx_volume(v: float) -> void:
	_sfx_volume = clampf(v,0,1)
	_apply_gain()

func set_muted(flag: bool) -> void:
	_muted = flag
	_apply_gain()

func _silent() -> bool:
	return _muted or _suspended or _unfocused

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED: _suspended = true
		NOTIFICATION_APPLICATION_RESUMED: _suspended = false
		NOTIFICATION_APPLICATION_FOCUS_OUT: _unfocused = true
		NOTIFICATION_APPLICATION_FOCUS_IN: _unfocused = false
		_: return
	_apply_gain()

func _apply_gain() -> void:
	# Player gains are interpolated by the mixer. Keep both groups local
	# so switching scenes never touches Master or a sibling game instance.
	var silent := _silent()
	for player in _voices:
		player.volume_linear = 0.0 if silent else _sfx_volume
		if silent:
			player.stop()
	for key in _beds:
		if silent:
			_levels[key] = 0.0
			_beds[key].stop()
		_beds[key].volume_linear = _levels[key] * _bgm_volume * (.32 if _paused else 1.0)
	set_process(not silent)

func ambience(key: String) -> void:
	assert(key in _beds)
	_scene = key

func _process(delta: float) -> void:
	if _silent():
		return
	var changing := false
	for key in _beds:
		var bed := _beds[key]
		var target := 1.0 if key == _scene else 0.0
		if _levels[key] == target:
			continue
		changing = true
		if target and not bed.playing:
			bed.play()
		_levels[key] = move_toward(_levels[key],target,minf(delta,.05)/CROSSFADE)
		if _levels[key] == 0:
			bed.stop()
	if changing:
		_apply_gain()


func set_paused(value: bool) -> void:
	_paused = value
	_apply_gain()
	# The first voice belongs to the UI, which stays usable during tactical pause.
	for i in range(1, SEAL):
		_voices[i].stream_paused = value


func play_cue(id: String) -> void:
	if _silent() or not _bank.has(id) or (_paused and id not in UI_CUES):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(id, -1000)) < int(GAP_MS.get(id, 0)):
		return
	# Reserve one voice for important feedback, even in a crowd.
	var slot := 0
	if id == "stamp":
		# A medal can arrive together with a stitch or the defeat cue.
		slot = SEAL
	elif id == "hit" or id == "kill":
		slot = 2
		while slot < SEAL and _voices[slot].playing:
			slot += 1
		if slot == SEAL:
			return
	elif id not in UI_CUES:
		slot = 1
	if id in ["start", "stamp", "defeat", "bell"]:
		for i in range(1, SEAL):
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
	_bank["page"] = _render([[0,.22,0,0,.095],[.05,.19,0,0,.07]])
	_bank["stitch"] = _render([[0,.15,0,0,.09],[0,.28,950,740,.07],
		[.085,.56,554,554,.085],[.17,.68,831,834,.075]])
	_bank["bell"] = _render([[0,2.4,98,98,.115],[0,1.8,197,197,.065],
		[0,1.1,266,266,.056],[0,.52,603,603,.032],[0,.06,0,0,.09]])
	_bank["stamp"] = _render([[0,.31,168,52,.165],[0,.15,0,0,.17],
		[.12,.9,294,294,.1],[.12,.86,440,440,.085],[.18,.88,587,587,.065]])
	_bank["defeat"] = _render([[0,.74,0,0,.17],[0,1.84,130,42,.14],[.14,1.66,196,55,.09]])


# Render integral cycles into mono PCM once. The noise tapers to silence
# at the seam, and each drum has its own attack and decay inside a beat.
static func _render_bed(key: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4951
	var count := BED_RATE * BED_SECONDS
	var pcm := PackedByteArray()
	pcm.resize(count*2)
	var wind := 0.0
	var crackle := 0.0
	var boss := key=="boss"
	var beats := 12 if boss else 8
	for i in count:
		var t := float(i)/BED_RATE
		var phase := TAU*t/BED_SECONDS
		var noise := rng.randf_range(-1,1)
		wind = lerpf(wind,noise,.042)
		var seam := minf(1,minf(t,BED_SECONDS-t)*10)
		var sample := sin(TAU*55*t)*.031 + sin(TAU*82*t)*.016
		if key=="camp":
			crackle *= .965
			if rng.randf()<.0015:
				crackle = rng.randf_range(.012,.042)
			sample *= .7+.28*cos(phase)
			sample += (wind*(.088+.041*sin(phase*2)) + noise*crackle)*seam
		else:
			var beat := t*beats/BED_SECONDS
			var age := fposmod(beat,1)
			var envelope := minf(1,age*100)*exp(-age*7)*(1-age)
			var accent := 1.0 if int(beat)%4==0 else .56
			var drum := sin(TAU*(age*(26 if boss else 44)+.74*(1-exp(-age*22))))
			sample += (drum + wind*1.3)*envelope*accent*(.135 if boss else .084)
		pcm.encode_s16(i*2,roundi(32767*clampf(sample,-.19,.19)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BED_RATE
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav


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

	# Leave headroom for the ambience even at both sliders' maximum.
	var pcm := PackedByteArray()
	pcm.resize(mix.size() * 2)
	for i in mix.size():
		pcm.encode_s16(i * 2, roundi(32767.0 * clampf(mix[i], -0.16, 0.16)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
