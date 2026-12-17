extends Node
## Mono PCM is shared by all game scenes. Only envelopes change per frame.
const RATE := 16000
const LOOP_RATE := 12000
const LOOP_SECONDS := 6
const NOTES := {
	"relic":[659.26,0.84], "enrage":[85.0,1.65], "build":[164.81,0.36],
	"boss":[61.74,1.1], "click":[630.0,0.075], "forge":[440.0,0.58],
	"start":[196.0,0.42], "hit":[96.0,0.11], "summon":[784.0,0.30],
	"gate":[73.0,0.36], "win":[523.25,1.26], "lose":[98.0,1.34],
	"arrow":[1100.0,0.19], "bone":[305.0,0.22], "slam":[53.0,0.68],
	"raid":[110.0,1.45], "wood":[230.0,0.14], "danger":[293.66,0.55]
}
const TRACKS := ["hearth","valley","drums","brass"]
const CRITICAL := ["danger","gate","boss","slam","enrage"]
static var _clips := {}
var muted := false:
	set(value):
		muted = value
		if muted:
			for player in voices.values():
				player.stop()
			for id in loops:
				loops[id].stop()
				loops[id].volume_db = -80
				gains[id] = 0.0
var voices := {}
var loops := {}
var gains := {}
var _duck := 1.0
var _hold := 0.0
var _pause_gain := 1.0
var _archers := {}


static func _synth(key: String, loop: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var hz := LOOP_RATE if loop else RATE
	clip.mix_rate = hz
	var frames := hz*LOOP_SECONDS if loop else roundi(hz*NOTES[key][1])
	var frequency: float = 0.0 if loop else NOTES[key][0]
	var pcm := PackedByteArray()
	pcm.resize(frames*2)
	var random := RandomNumberGenerator.new()
	random.seed = key.hash()
	var low := 0.0
	var body := 0.0
	for i in frames:
		var t := i/float(hz)
		var white := random.randf_range(-1,1)
		low += (white-low)*0.055
		body += (low-body)*0.14
		var phase := t*TAU*frequency
		var value := 0.0
		var beat := fmod(t,0.75)
		match key:
			"hearth":
				var wheel := fmod(t+0.52,3.0)
				value = body*(1.35+0.4*sin(t*TAU/3))+low*0.27
				value += white*0.13*exp(-110*fmod(t+0.11,0.43))
				value += sin(740*wheel+4*sin(63*wheel))*exp(-13*wheel)*0.047
			"valley":
				value = body*(1.3+0.63*sin(t*TAU/3))+low*0.2
				value += sin(beat*TAU*80+2*sin(beat*23))*exp(-11*beat)*0.19
			"drums":
				var kick := fmod(t,0.5)
				value = sin(TAU*(52*kick+1.5*(1-exp(-30*kick))))*exp(-9*kick)*0.57
				value += (body+0.24*white)*exp(-26*beat)
			"raid":
				var note := phase + maxf(0,t-.37)*frequency*TAU*.5
				value = (.41*sin(note)+.25*sin(note*2)+.14*sin(note*3))*minf(1,absf(t-.37)*30)
			"brass":
				var horn := t*TAU*73.5+0.16*sin(TAU*t*2)
				value = (sin(horn)+0.3*sin(2*horn)+0.15*sin(3*horn))*0.14*(1-cos(t*TAU/3))
				value += sin(t*TAU*46)*exp(-12*beat)*0.44
			"arrow":
				value = (white-low)*0.3*sin(t*19)+0.11*sin(phase-t*t*12500)
			"slam","boss","gate","hit","enrage":
				value = 0.64*sin(phase+6*(1-exp(-25*t)))+0.31*low+0.16*white*exp(-40*t)
			"click","wood","bone","build":
				value = 0.31*sin(phase)+0.26*sin(phase*1.64)+white*0.21*exp(-39*t)
				if key in ["build","bone"]:
					value += sin(phase*5.7)*0.19+white*0.18*exp(-45*absf(t-0.056))
			"forge":
				value = sin(phase*2.1)*0.3+sin(phase*3.05)*0.09+white*0.19*exp(-40*fmod(t,0.13))
			"lose":
				value = 0.45*sin(phase+sin(11*t))+0.17*sin(phase*2)+0.18*sin(phase*1.5)
			_:
				value = 0.44*sin(phase)+0.21*sin(phase*1.5)+0.16*sin(phase*2.01)
				if key == "win":
					value += 0.19*sin(phase*1.25)
		var env := minf(t*220,1)*pow(1-i/float(frames),2.3)
		if loop:
			env = minf(1,minf(i,frames-i)/(hz*0.014))
		pcm.encode_s16(i*2,clampi(roundi(value*env*15400),-32767,32767))
	if loop:
		# The native WAV interpolator can read the next sample at the wrap.
		# Keep a full interpolation window past the audible six-second loop.
		pcm.append_array(pcm.slice(0,32))
	clip.data = pcm
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = frames
	return clip


func _ready() -> void:
	for id in NOTES.keys()+TRACKS:
		var loop: bool = id in TRACKS
		if not _clips.has(id):
			_clips[id] = _synth(id,loop)
		var player := AudioStreamPlayer.new()
		player.stream = _clips[id]
		add_child(player)
		if loop:
			loops[id] = player
			player.volume_db = -80
			gains[id] = 0.0
		else:
			voices[id] = player
			player.volume_db = -1.5 if id in CRITICAL else -5.0


func _exit_tree() -> void:
	for player in voices.values()+loops.values():
		player.stop()
		player.stream = null
	voices.clear()
	loops.clear()
	gains.clear()
	_archers.clear()


func toggle() -> void:
	muted = not muted


func play(key: String) -> void:
	if muted or not voices.has(key):
		return
	if key in CRITICAL:
		_hold = 0.48
	if not voices[key].playing:
		voices[key].play()


func consume(events: Array) -> void:
	for event in events:
		var id: int = event.get("uid",-1)
		match event.type:
			"spawn":
				if event.get("is_boss",false):
					play("boss")
				if event.kind == "archer":
					_archers[id] = true
				else:
					_archers.erase(id)
			"gate_hit","camp_hit": play("gate")
			"hit","post_hit": play("arrow" if _archers.has(id) else "hit")
			"summon_land","web_root": play("summon")
			"raid_warning": play("raid")
			"wolf_ready": play("danger")
			"lord_skill": play("raid" if event.lord=="harbinger" else "relic")
			"boss_warning": play("boss")
			"boss_enrage": play("enrage")
			"volatile_blast","boss_slam": play("slam")
			"city_build","city_upgrade","city_repair": play("build")
			"barrack_assign","barrack_switch": play("wood")
			"kill","despawn","recycle":
				_archers.erase(id)
				if event.type == "kill":
					play("bone")
			"wave_end": _archers.clear()


func update_ambience(delta: float, context: Dictionary) -> void:
	if muted or loops.is_empty():
		return
	var dt := maxf(delta,0)
	var phase := str(context.get("phase","BATTLE")).to_upper()
	var battle := phase == "BATTLE"
	var city := clampf(context.get("city_ratio",0.0 if battle else 1.0),0,1)
	if phase == "HUB" or context.get("in_workshop",false):
		city = 1
	var force := clampf(context.get("intensity",0.0),0,1)
	var boss := float(context.get("boss_active",false) and battle)
	var target := [0.43*city,(1-city)*(0.18+0.33*force if battle else 0.16),
		boss*0.45,boss*0.54 if context.get("boss_enraged",false) else 0.0]
	var danger: bool = bool(context.get("danger",false)) or _hold > 0
	_hold = maxf(0,_hold-dt)
	_duck = lerpf(_duck,0.65 if danger else 1.0,1-exp(-dt*(22 if danger else 3.4)))
	_pause_gain = lerpf(_pause_gain,0.26 if context.get("paused",false) else 1.0,1-exp(-dt*6))
	for i in TRACKS.size():
		var id: String = TRACKS[i]
		var player: AudioStreamPlayer = loops[id]
		var gain: float = lerpf(gains[id],target[i],1-exp(-dt*3.1))
		gains[id] = gain
		var level := gain*_duck*_pause_gain
		player.volume_db = linear_to_db(maxf(level,0.0001))
		if level > 0.0001 and not player.playing:
			player.play()
		elif level <= 0.0001 and player.playing:
			player.stop()
