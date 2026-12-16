extends SceneTree
## Convierte los sonidos CC0 descargados en clips cortos para el juego.
## Uso: godot --headless --path . --script tools/process_audio.gd -- <carpeta_assets>
## <carpeta_assets> contiene raw/ y x/ (descargas extraídas).

const OUT := "res://assets/audio/"
const RATE := 44100

var src := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	src = args[0] if args.size() > 0 else OS.get_environment("TEMP") + "/assets"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))

	_slices(src + "/x/sounds/sounds/sks.wav", "shot", 4, 0.55)
	_slices(src + "/x/sounds/sounds/cz.wav", "enemy_shot", 3, 0.5)
	_slices(src + "/raw/death pain grunts.wav", "hurt", 6, 0.7)
	for i in 6:
		_whole(src + "/x/wet_breaks/Wet Break %d.wav" % (i + 1), "gore_%d" % (i + 1), 1.2)
	_whole(src + "/x/melee sounds/melee sounds/melee sound.wav", "stab_4", 0.6)

	var copies := {
		"raw/squish_01_0.mp3": "hit_1.mp3", "raw/squish_02.mp3": "hit_2.mp3",
		"raw/squish_03.mp3": "hit_3.mp3", "raw/squishsplat_impact.mp3": "hit_4.mp3",
		"raw/squishpop.mp3": "hit_5.mp3",
		"x/80-CC0-RPG-SFX_0/blade_01.ogg": "stab_1.ogg", "x/80-CC0-RPG-SFX_0/blade_02.ogg": "stab_2.ogg",
		"x/80-CC0-RPG-SFX_0/blade_03.ogg": "stab_3.ogg",
		"x/80-CC0-RPG-SFX_0/lock_01.ogg": "click_1.ogg",
		"x/80-CC0-RPG-SFX_0/metal_01.ogg": "reload_1.ogg", "x/80-CC0-RPG-SFX_0/lock_02.ogg": "reload_2.ogg",
		"x/80-CC0-RPG-SFX_0/metal_03.ogg": "wave_1.ogg",
		"x/80-CC0-RPG-SFX_0/metal_02.ogg": "ricochet_1.ogg",
		"x/80-CC0-RPG-SFX_0/stones_01.ogg": "ricochet_2.ogg",
	}
	for i in 11:
		copies["x/exewinDeathSoundsPack/exewinDeathSoundsPack/%d.ogg" % (i + 1)] = "death_%d.ogg" % (i + 1)
	for k in copies:
		var from: String = src + "/" + k
		var to := ProjectSettings.globalize_path(OUT + copies[k])
		var err := DirAccess.copy_absolute(from, to)
		print(("OK   " if err == OK else "FAIL ") + copies[k])
	quit()


# ------------------------------------------------------------------ WAV

func _read_wav(path: String) -> PackedFloat32Array:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 44:
		push_error("No se pudo leer " + path)
		return PackedFloat32Array()
	var pos := 12
	var channels := 1
	var rate := 44100
	var bits := 16
	var is_float := false
	var data_start := -1
	var data_len := 0
	while pos + 8 <= b.size():
		var id := b.slice(pos, pos + 4).get_string_from_ascii()
		var size := b.decode_u32(pos + 4)
		if id == "fmt ":
			is_float = b.decode_u16(pos + 8) == 3
			channels = b.decode_u16(pos + 10)
			rate = b.decode_u32(pos + 12)
			bits = b.decode_u16(pos + 22)
		elif id == "data":
			data_start = pos + 8
			data_len = mini(size, b.size() - data_start)
			break
		pos += 8 + size + (size % 2)
	if data_start < 0 or not (bits == 16 or (bits == 32 and is_float)):
		push_error("Formato no soportado: " + path)
		return PackedFloat32Array()
	var bps := bits / 8
	var frames := data_len / (bps * channels)
	var mono := PackedFloat32Array()
	mono.resize(frames)
	for i in frames:
		var s := 0.0
		for c in channels:
			var o := data_start + (i * channels + c) * bps
			s += b.decode_float(o) if is_float else b.decode_s16(o) / 32768.0
		mono[i] = s / channels
	# remuestreo lineal a RATE
	if rate == RATE:
		return mono
	var ratio := float(rate) / RATE
	var n := int(frames / ratio)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var p := i * ratio
		var i0 := int(p)
		var i1 := mini(i0 + 1, frames - 1)
		out[i] = lerpf(mono[i0], mono[i1], p - i0)
	return out


func _save(samples: PackedFloat32Array, name: String) -> void:
	var peak := 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	var gain := 0.9 / maxf(peak, 0.0001)
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	var err := w.save_to_wav(OUT + name + ".wav")
	print(("OK   " if err == OK else "FAIL ") + name + ".wav  (%.2fs)" % (samples.size() / float(RATE)))


func _cut(s: PackedFloat32Array, start: int, length: int) -> PackedFloat32Array:
	start = clampi(start, 0, s.size())
	var end := mini(start + length, s.size())
	var out := s.slice(start, end)
	var fade := mini(int(0.08 * RATE), out.size())
	for i in fade:
		out[out.size() - 1 - i] *= float(i) / fade
	return out


func _whole(path: String, name: String, max_secs: float) -> void:
	var s := _read_wav(path)
	if s.is_empty():
		return
	# saltar silencio inicial
	var start := 0
	while start < s.size() and absf(s[start]) < 0.02:
		start += 1
	_save(_cut(s, maxi(start - 200, 0), int(max_secs * RATE)), name)


## Busca golpes (inicios de sonido) y guarda los primeros `count`.
func _slices(path: String, base: String, count: int, secs: float) -> void:
	var s := _read_wav(path)
	if s.is_empty():
		return
	var win := int(0.005 * RATE)
	var env := PackedFloat32Array()
	var peak := 0.0
	for i in range(0, s.size() - win, win):
		var m := 0.0
		for j in win:
			m = maxf(m, absf(s[i + j]))
		env.append(m)
		peak = maxf(peak, m)
	var thr := peak * 0.25
	var quiet_needed := int(0.06 / 0.005)
	var quiet := quiet_needed
	var found := 0
	var last := -100000
	for k in env.size():
		if env[k] < thr * 0.3:
			quiet += 1
		elif env[k] >= thr and quiet >= quiet_needed and k * win - last > int(secs * 0.8 * RATE):
			found += 1
			last = k * win
			_save(_cut(s, maxi(k * win - win * 2, 0), int(secs * RATE)), "%s_%d" % [base, found])
			quiet = 0
			if found >= count:
				return
		else:
			quiet = 0 if env[k] >= thr * 0.3 else quiet
	if found == 0:
		_save(_cut(s, 0, int(secs * RATE)), base + "_1")
