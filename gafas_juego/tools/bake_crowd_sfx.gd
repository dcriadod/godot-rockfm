extends SceneTree
## Genera los sonidos del público y del arco (síntesis propia, sin licencias de terceros):
##   godot --headless --xr-mode off --path . --script tools/bake_crowd_sfx.gd
## Cada voz del público es una onda de sierra (las cuerdas vocales) que pasa por dos filtros
## resonantes (los formantes de la vocal). Muchas voces desfasadas suenan como una multitud.
## Salida: assets/audio/cheer_N.wav, boo_1.wav, gasp_1.wav, bow_1.wav

const RATE := 22050
const OUT := "res://assets/audio/"


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	_save("cheer_1", _crowd(rng, 3.2, 36, Vector2(160, 380), 0.3, Vector2(750, 1250), Vector2(560, 1800), 1.0))
	_save("cheer_2", _crowd(rng, 2.6, 30, Vector2(170, 400), 0.35, Vector2(700, 1150), Vector2(600, 1900), 0.7))
	_save("boo_1", _crowd(rng, 3.0, 30, Vector2(95, 190), -0.08, Vector2(330, 780), Vector2(300, 700), 0.0))
	_save("gasp_1", _crowd(rng, 1.7, 26, Vector2(140, 300), 0.18, Vector2(460, 880), Vector2(420, 820), 0.0))
	_save("bow_1", _bow(rng))
	quit()


## Multitud: dur (s), voces, rango de tono, cuánto sube el tono, formantes al principio y al final
## de cada voz (F1, F2) y cantidad de aplausos (0-1).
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
			var src := 2.0 * phase - 1.0 + rng.randf_range(-0.15, 0.15)  # sierra + aire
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
	# murmullo de fondo (ruido filtrado) y aplausos (ráfagas cortas de ruido)
	var y := 0.0
	var clap_env := 0.0
	for i in n:
		var t := float(i) / RATE
		var swell := sin(clampf(t / dur, 0.0, 1.0) * PI)
		y += (rng.randf_range(-1, 1) - y) * 0.25
		out[i] += y * 0.6 * swell
		if claps > 0.0:
			if rng.randf() < claps * 70.0 / RATE * swell:
				clap_env = rng.randf_range(0.5, 1.0)
			clap_env *= 0.992
			out[i] += rng.randf_range(-1, 1) * clap_env * 0.8 * claps
	return out


## Cuerda de arco: Karplus-Strong (ruido que se repite y se suaviza) más un golpe seco.
func _bow(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(0.7 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var period := int(RATE / 120.0)
	var buf := PackedFloat32Array()
	buf.resize(period)
	for i in period:
		buf[i] = rng.randf_range(-1, 1)
	var idx := 0
	for i in n:
		var a := buf[idx]
		var b := buf[(idx + 1) % period]
		buf[idx] = (a + b) * 0.5 * 0.994
		out[i] = a * 0.7
		if i < 600:
			out[i] += rng.randf_range(-1, 1) * (1.0 - i / 600.0) * 0.6
		idx = (idx + 1) % period
	return out


func _save(name: String, samples: PackedFloat32Array) -> void:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	var fade := int(0.05 * RATE)
	for i in n:
		var g := minf(1.0, minf(float(i) / fade, float(n - 1 - i) / fade))
		data.encode_s16(i * 2, int(clampf(samples[i] / peak * 0.9 * g, -1.0, 1.0) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	var err := w.save_to_wav(OUT + name + ".wav")
	print("%s %s.wav (%.1f s)" % ["OK  " if err == OK else "FAIL", name, float(n) / RATE])
