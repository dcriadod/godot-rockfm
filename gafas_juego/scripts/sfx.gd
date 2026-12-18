extends Node
## Sonidos (autoload "Sfx"). Carga variantes de res://assets/audio/<nombre>_<n>.(wav|ogg|mp3).
## Las grabaciones son CC0 (ver assets/CREDITS.md).

const AUDIO := "res://assets/audio/"
const MAX_VOICES := 24
const NAMES := ["shot", "enemy_shot", "hit", "gore", "stab", "hurt", "death",
		"click", "reload", "wave", "ricochet", "clang", "thud", "cheer", "boo", "gasp", "bow"]

## Volumen base por sonido, en dB.
const VOLUME := {
	"shot": 0.0, "enemy_shot": -4.0, "hit": -2.0, "gore": 2.0, "stab": 0.0,
	"hurt": -3.0, "death": -2.0, "click": -6.0, "reload": -4.0, "wave": -2.0, "ricochet": -10.0,
	"clang": 2.0, "thud": 0.0, "cheer": -6.0, "boo": -6.0, "gasp": -7.0, "bow": -4.0,
}

var _streams := {}  # nombre -> Array[AudioStream]
var _voices := 0


func _ready() -> void:
	for n in NAMES:
		var list: Array[AudioStream] = []
		var i := 1
		while true:
			var s := _find(n, i)
			if s == null:
				break
			list.append(s)
			i += 1
		_streams[n] = list
		if list.is_empty():
			push_warning("Sin sonido para '%s'" % n)


func _find(name: String, i: int) -> AudioStream:
	for ext in ["wav", "ogg", "mp3"]:
		var p := "%s%s_%d.%s" % [AUDIO, name, i, ext]
		if ResourceLoader.exists(p):
			return load(p)
	return null


func has(sound: String) -> bool:
	return _streams.has(sound) and not _streams[sound].is_empty()


func play(sound: String, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	if not has(sound) or _voices >= MAX_VOICES:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _streams[sound].pick_random()
	p.volume_db = VOLUME.get(sound, 0.0) + volume_db
	p.pitch_scale = pitch * randf_range(0.93, 1.07)
	p.unit_size = 6.0
	p.max_distance = 60.0
	p.attenuation_filter_cutoff_hz = 12000.0
	add_child(p)
	p.global_position = pos
	_voices += 1
	p.finished.connect(func() -> void:
		_voices -= 1
		p.queue_free())
	p.play()


## Sonido sin posición (el público suena alrededor de todo el coliseo).
func play_2d(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not has(sound) or _voices >= MAX_VOICES:
		return
	var p := AudioStreamPlayer.new()
	p.stream = _streams[sound].pick_random()
	p.volume_db = VOLUME.get(sound, 0.0) + volume_db
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	add_child(p)
	_voices += 1
	p.finished.connect(func() -> void:
		_voices -= 1
		p.queue_free())
	p.play()