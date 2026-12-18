extends SceneTree
## Genera todos los sonidos del juego por síntesis (sin licencias de terceros):
##   godot --headless --xr-mode off --path . --script tools/bake_tennis_sfx.gd
## - Golpe de raqueta: chasquido de ruido + resonancia de las cuerdas (~ 600-900 Hz) muy corta.
## - Bote: golpe grave y amortiguado. Red: roce de ruido filtrado.
## - Público: aplausos (ráfagas de ruido), ovación y "oooh" (voces con formantes).
## - Campanilla del juez, "whoosh" de la raqueta al volver y clic de menú.

const RATE := 22050
const OUT := "res://assets/audio/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 3:
		_save("hit_%d" % (i + 1), _pock(rng, 0.16, rng.randf_range(620, 900), 1.0))
	for i in 2:
		_save("bounce_%d" % (i + 1), _pock(rng, 0.12, rng.randf_range(180, 260), 0.35))
	_save("net_1", _rustle(rng, 0.35))
	_save("applause_1", _crowd(rng, 3.0, 0, Vector2(150, 300), 0.0, Vector2(700, 1200), Vector2(700, 1200), 1.0))
	_save("applause_2", _crowd(rng, 4.5, 0, Vector2(150, 300), 0.0, Vector2(700, 1200), Vector2(700, 1200), 1.6))
	_save("cheer_1", _crowd(rng, 3.2, 30, Vector2(160, 380), 0.3, Vector2(750, 1250), Vector2(560, 1800), 1.2))
	_save("gasp_1", _crowd(rng, 1.7, 26, Vector2(140, 300), 0.18, Vector2(460, 880), Vector2(420, 820), 0.0))
	_save("chime_1", _chime())
	_save("whoosh_1", _whoosh(rng))
	_save("click_1", _pock(rng, 0.05, 1500.0, 0.6))
	quit()


## Golpe seco: ruido muy corto + seno amortiguado (la resonancia de las cuerdas o del suelo).
func _pock(rng: RandomNumberGenerator, dur: float, freq: float, noise: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * 55.0)
		lp += (rng.randf_range(-1, 1) - lp) * 0.5
		var click := lp * exp(-t * 400.0) * noise
		var tone := sin(TAU * freq * t * (1.0 - t * 2.0)) * env
		var body := sin(TAU * freq * 0.5 * t) * exp(-t * 35.0) * 0.5
		out[i] = click * 1.5 + tone + body
	return out


func _rustle(rng: RandomNumberGenerator, dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (rng.randf_range(-1, 1) - y) * 0.35
		out[i] = y * exp(-t * 9.0) * (0.6 + 0.4 * sin(t * 90.0))
	return out


func _chime() -> PackedFloat32Array:
	var n := int(0.9 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var a := sin(TAU * 880.0 * t) * exp(-t * 5.0) * (1.0 if t < 0.45 else 0.0)
		var t2 := t - 0.22
		var b := sin(TAU * 660.0 * t2) * exp(-t2 * 4.0) if t2 > 0.0 else 0.0
		out[i] = a * 0.7 + b * 0.7
	return out


func _whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(0.35 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var cut := 0.05 + 0.35 * sin(t * PI)
		lp += (rng.randf_range(-1, 1) - lp) * cut
		out[i] = lp * sin(t * PI)
	return out


## Multitud: voces (sierra por dos formantes) más murmullo y aplausos.
func _crowd(rng: RandomNumberGenerator, dur: float, voices: int, f0: Vector2, rise: float,
		form_a: Vector2, form_b: Vector2, claps: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for v in voices:
		var base := rng.randf_range(f0.x, f0.y)
		var start := rng.randf_range(0.0, dur * 0.25)
		var length := rng.randf_range(dur * 0.45, dur * 0.85 - start * 0.5)
		var attack := rng.randf_range(0.06, 0.25)
		var amp := rng.randf_range(0.5, 1.0)
		var vib_rate := rng.randf_range(4.0, 7.0)
		var vib_phase := rng.randf() * TAU
		var phase := rng.randf()
		var lp1 := 0.0
		var bp1 := 0.0
		var lp2 := 0.0
		var bp2 := 0.0
		var i0 := int(start * RATE)
		var i1 := mini(int((start + length + 0.4) * RATE), n)
		for i in range(i0, i1):
			var t := float(i - i0) / RATE
			var k := clampf(t / length, 0.0, 1.0)
			var env := minf(t / attack, 1.0) * (1.0 if t < length else maxf(0.0, 1.0 - (t - length) / 0.4))
			var f := base * (1.0 + rise * sin(k * PI * 0.8)) * (1.0 + 0.02 * sin(t * TAU * vib_rate + vib_phase))
			phase = fmod(phase + f / RATE, 1.0)
			var src := 2.0 * phase - 1.0 + rng.randf_range(-0.15, 0.15)
			var fm := form_a.lerp(form_b, k)
			var g1 := 2.0 * sin(PI * fm.x / RATE)
			var g2 := 2.0 * sin(PI * fm.y / RATE)
			var hp1 := src - lp1 - 0.25 * bp1
			bp1 += g1 * hp1
			lp1 += g1 * bp1
			var hp2 := src - lp2 - 0.3 * bp2
			bp2 += g2 * hp2
			lp2 += g2 * bp2
			out[i] += (bp1 + 0.6 * bp2) * env * amp
	var y := 0.0
	var clap_env := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var swell := sin(clampf(t / dur, 0.0, 1.0) * PI)
		y += (rng.randf_range(-1, 1) - y) * 0.25
		out[i] += y * (0.6 if voices > 0 else 0.1) * swell
		if claps > 0.0:
			# cada aplauso: ráfaga de ruido agudo que se apaga en ~15 ms
			if rng.randf() < claps * 90.0 / RATE * swell:
				clap_env = rng.randf_range(0.4, 1.0)
			clap_env *= 0.9935
			var noise := rng.randf_range(-1, 1)
			hp = noise - hp * 0.3
			out[i] += hp * clap_env * 0.8 * minf(claps, 1.0)
	return out


func _save(name: String, samples: PackedFloat32Array) -> void:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	var fade := mini(int(0.01 * RATE), n / 4)
	for i in n:
		var g := minf(1.0, float(n - 1 - i) / maxf(fade, 1))
		data.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.9 * g, -1.0, 1.0) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	var err := w.save_to_wav(OUT + name + ".wav")
	print("%s %s.wav (%.2f s)" % ["OK  " if err == OK else "FAIL", name, float(n) / RATE])
