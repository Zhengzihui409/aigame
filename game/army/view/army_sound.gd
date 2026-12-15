extends Node
## Small monophonic voices, synthesized once at startup. Rate in Hz, duration in seconds.
const RATE := 22050
const NOTES := {
	"relic": [659.26, 0.84], "enrage": [85.0, 1.65],
	"build": [164.81, 0.36], "boss": [61.74, 1.1],
	"click": [650.0, 0.075], "forge": [440.0, 0.58], "start": [196.0, 0.42],
	"hit": [96.0, 0.10], "summon": [784.0, 0.30], "gate": [73.0, 0.36],
	"win": [523.25, 0.95], "lose": [130.81, 0.85]
}
var muted := false
var voices := {}


func _ready() -> void:
	for key in NOTES:
		var note: Array = NOTES[key]
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = RATE
		var pcm := PackedByteArray()
		var frames := roundi(RATE * note[1])
		pcm.resize(frames * 2)
		for i in frames:
			var t := i / float(RATE)
			var phase: float = t * TAU * note[0]
			if key=="enrage":
				phase = TAU*(46*t+9*(1-exp(-4*t)))+0.42*sin(37*t)
			var chord := sin(phase) + 0.44 * sin(phase * 1.5) + 0.21 * sin(phase * 2.01)
			var envelope := minf(t * 220, 1) * pow(1.0 - i / float(frames), 3)
			pcm.encode_s16(i * 2, roundi(chord * envelope * 5500))
		clip.data = pcm
		var player := AudioStreamPlayer.new()
		player.stream = clip
		add_child(player)
		voices[key] = player


func toggle() -> void:
	muted = not muted
	if muted:
		for voice in voices.values():
			voice.stop()


func play(key: String) -> void:
	if not muted and not voices[key].playing:
		voices[key].play()


func consume(events: Array) -> void:
	for event in events:
		match event.type:
			"gate_hit", "camp_hit": play("gate")
			"hit", "post_hit": play("hit")
			"summon_land", "web_root": play("summon")
			"boss_warning": play("boss")
			"boss_enrage": play("enrage")
