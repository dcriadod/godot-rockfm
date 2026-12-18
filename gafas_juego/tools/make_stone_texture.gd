extends SceneTree
## Genera una textura estilizada de muro de bloques de piedra (color + normal), 512x512, repetible.
## Uso: godot --headless --xr-mode off --path . --script tools/make_stone_texture.gd

const S := 512
const ROWS := 6
const MORTAR := 5.0
const BEVEL := 14.0


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var fine := FastNoiseLite.new()
	fine.seed = 3
	fine.frequency = 0.15

	# Cada píxel guarda: distancia al borde de su bloque y tono del bloque.
	var dist := PackedFloat32Array()
	dist.resize(S * S)
	var tone := PackedFloat32Array()
	tone.resize(S * S)
	var row_h := float(S) / ROWS
	for r in ROWS:
		var y0 := int(r * row_h)
		var y1 := int((r + 1) * row_h)
		# bloques de anchura irregular que repiten en horizontal
		var edges: Array[float] = []
		var x := rng.randf_range(0.0, 60.0)
		while x < S + x * 0.0 and edges.size() < 20:
			edges.append(x)
			x += rng.randf_range(70.0, 150.0)
			if x > S - 40.0 + edges[0]:
				break
		var tones: Array[float] = []
		for e in edges:
			tones.append(rng.randf_range(-0.12, 0.12))
		for py in range(y0, y1):
			for px in S:
				var k := edges.size() - 1
				for i in edges.size():
					if fposmod(px - edges[0], S) < fposmod(edges[i] - edges[0], S):
						k = i - 1
						break
				var left := edges[k]
				var right := edges[0] + S if k == edges.size() - 1 else edges[k + 1]
				var lx := fposmod(px - left, S)
				var w := fposmod(right - left, S)
				var d := minf(minf(lx, w - lx), minf(py - y0, y1 - py))
				# bordes algo irregulares
				d += noise.get_noise_2d(px * 3.0, py * 3.0) * 3.0
				dist[py * S + px] = d
				tone[py * S + px] = tones[k]

	var color := Image.create(S, S, false, Image.FORMAT_RGB8)
	var height := PackedFloat32Array()
	height.resize(S * S)
	var base := Color(0.46, 0.45, 0.47)
	for py in S:
		for px in S:
			var i := py * S + px
			var d := dist[i]
			var h: float
			var c: Color
			if d < MORTAR:
				h = 0.0
				c = Color(0.16, 0.15, 0.15)
			else:
				var bevel := clampf((d - MORTAR) / BEVEL, 0.0, 1.0)
				h = sqrt(bevel) + noise.get_noise_2d(px, py) * 0.15
				var n := noise.get_noise_2d(px, py) * 0.18 + fine.get_noise_2d(px, py) * 0.05
				var v := tone[i] + n
				c = Color(base.r + v, base.g + v, base.b + v * 0.8)
				c = c.darkened((1.0 - bevel) * 0.35)  # bordes más oscuros, look pintado
			height[i] = h
			color.set_pixel(px, py, c)

	var normal := Image.create(S, S, false, Image.FORMAT_RGB8)
	for py in S:
		for px in S:
			var hl := height[py * S + posmod(px - 1, S)]
			var hr := height[py * S + posmod(px + 1, S)]
			var hu := height[posmod(py - 1, S) * S + px]
			var hd := height[posmod(py + 1, S) * S + px]
			var n := Vector3((hl - hr) * 2.5, (hd - hu) * 2.5, 1.0).normalized()
			normal.set_pixel(px, py, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))

	var dir := "res://assets/textures/"
	color.save_png(ProjectSettings.globalize_path(dir + "stoneblocks_albedo.png"))
	normal.save_png(ProjectSettings.globalize_path(dir + "stoneblocks_normal.png"))
	print("textura de piedra guardada")
	quit()
