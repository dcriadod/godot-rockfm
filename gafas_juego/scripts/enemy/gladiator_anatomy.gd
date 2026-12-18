class_name GladiatorAnatomy
extends RefCounted
## Anatomía de los gladiadores (diseño propio) y generador de mallas.
## La piel se define con funciones de distancia (SDF) unidas suavemente, como músculos que se funden,
## y se convierte en malla con "surface nets". La oclusión ambiental se hornea en el color de vértice.
## Las piezas rígidas (casco, cuero, metal, armas) se añaden como primitivas.
## No depende de autoloads: se puede ejecutar desde tools/bake_gladiators.gd.

const B := preload("res://scripts/enemy/body_builder.gd")
const MESH_DIR := "res://assets/meshes/"
const PARTS := ["head", "torso", "arm_l", "arm_r", "leg_l", "leg_r"]

enum { SPHERE, ELLIPSOID, CAPSULE, CONE, RBOX, RCYL }


static func palette(kind: int) -> Dictionary:
	if kind == 2:  # ARQUERO
		return {
			"skin": Color(0.74, 0.55, 0.42), "tunic": Color(0.2, 0.33, 0.14), "crest": Color(0.3, 0.2, 0.1),
			"metal": Color(0.7, 0.52, 0.3), "leather": Color(0.45, 0.3, 0.16), "eye": Color(0.95, 0.92, 0.85),
			"brow": Color(0.25, 0.16, 0.1),
		}
	if kind == 3:  # RECIARIO
		return {
			"skin": Color(0.62, 0.43, 0.31), "tunic": Color(0.14, 0.24, 0.5), "crest": Color(0.1, 0.1, 0.3),
			"metal": Color(0.62, 0.62, 0.65), "leather": Color(0.36, 0.23, 0.12), "eye": Color(0.95, 0.92, 0.85),
			"brow": Color(0.15, 0.1, 0.08),
		}
	if kind == 1 or kind == 4:  # BRUTE y JEFE
		return {
			"skin": Color(0.6, 0.41, 0.3), "tunic": Color(0.22, 0.2, 0.22), "crest": Color(0.1, 0.1, 0.1),
			"metal": Color(0.5, 0.5, 0.52), "leather": Color(0.3, 0.19, 0.11), "eye": Color(0.95, 0.92, 0.85),
			"brow": Color(0.15, 0.1, 0.08),
		}
	return {
		"skin": Color(0.68, 0.45, 0.32), "tunic": Color(0.6, 0.1, 0.08), "crest": Color(0.75, 0.1, 0.07),
		"metal": Color(0.75, 0.55, 0.28), "leather": Color(0.42, 0.26, 0.14), "eye": Color(0.95, 0.92, 0.85),
		"brow": Color(0.3, 0.18, 0.1),
	}


static func mesh_path(kind: int, part: String) -> String:
	return "%sgladiator_%d_%s.res" % [MESH_DIR, kind, part]


## Malla de una parte: la horneada si existe; si no, la genera (más tosca, para no tardar).
static func get_mesh(kind: int, part: String) -> ArrayMesh:
	var path := mesh_path(kind, part)
	if ResourceLoader.exists(path):
		return load(path)
	push_warning("Malla sin hornear: %s (ejecuta tools/bake_gladiators.gd)" % path)
	return build(kind, part, 0.04)


static func build(kind: int, part: String, voxel: float) -> ArrayMesh:
	var prims := organic(kind, part)
	var base := {}
	if not prims.is_empty():
		base = surface_nets(prims, voxel)
	return B.merge(hard(kind, part), base)


# ============================================================ forma orgánica

## Cada primitiva: [tipo, parámetros..., color, suavidad de unión k]
static func _e(c: Vector3, r: Vector3, col: Color, k := 0.05) -> Array:
	return [ELLIPSOID, c, r, col, k]

static func _s(c: Vector3, r: float, col: Color, k := 0.05) -> Array:
	return [SPHERE, c, r, col, k]

static func _cap(a: Vector3, b: Vector3, r: float, col: Color, k := 0.05) -> Array:
	return [CAPSULE, a, b, r, col, k]

static func _cone(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, k := 0.05) -> Array:
	return [CONE, a, b, ra, rb, col, k]

static func _box(c: Vector3, half: Vector3, round: float, col: Color, k := 0.03) -> Array:
	return [RBOX, c, half, round, col, k]

static func _cyl(c: Vector3, r: float, half_h: float, round: float, col: Color, k := 0.01) -> Array:
	return [RCYL, c, r, half_h, round, col, k]


static func organic(kind: int, part: String) -> Array:
	var c := palette(kind)
	var skin: Color = c.skin
	match part:
		"head":
			return [
				_cone(Vector3(0, -0.03, 0.01), Vector3(0, 0.1, 0.0), 0.088, 0.07, skin),  # cuello
				_e(Vector3(0, 0.155, 0.01), Vector3(0.1, 0.118, 0.112), skin),  # cráneo
				_e(Vector3(0, 0.08, -0.03), Vector3(0.088, 0.065, 0.085), skin, 0.05),  # mandíbula ancha
				_s(Vector3(0, 0.048, -0.088), 0.036, skin, 0.04),  # mentón
				_e(Vector3(0, 0.122, -0.072), Vector3(0.075, 0.045, 0.05), skin, 0.03),  # pómulos
				_cap(Vector3(0, 0.15, -0.104), Vector3(0, 0.118, -0.128), 0.018, skin, 0.02),  # nariz
				_s(Vector3(0, 0.112, -0.124), 0.021, skin, 0.015),  # punta nariz
				# cejas fruncidas (más bajas por dentro: gesto de enfado)
				_cap(Vector3(-0.062, 0.178, -0.088), Vector3(-0.014, 0.164, -0.104), 0.016, skin, 0.02),
				_cap(Vector3(0.062, 0.178, -0.088), Vector3(0.014, 0.164, -0.104), 0.016, skin, 0.02),
				_s(Vector3(-0.1, 0.14, 0.01), 0.026, skin, 0.02),  # orejas
				_s(Vector3(0.1, 0.14, 0.01), 0.026, skin, 0.02),
			]
		"torso":
			var shade: Color = skin.darkened(0.05)
			var prims := [
				_e(Vector3(0, 0.98, 0.0), Vector3(0.2, 0.13, 0.15), skin),  # pelvis
				_e(Vector3(-0.085, 0.95, 0.075), Vector3(0.1, 0.1, 0.08), skin),  # glúteos
				_e(Vector3(0.085, 0.95, 0.075), Vector3(0.1, 0.1, 0.08), skin),
				_e(Vector3(0, 1.15, 0.0), Vector3(0.17, 0.13, 0.13), skin, 0.08),  # cintura
				_e(Vector3(0, 1.36, 0.015), Vector3(0.265, 0.2, 0.165), skin, 0.08),  # tórax
				_e(Vector3(-0.2, 1.3, 0.035), Vector3(0.09, 0.15, 0.11), skin, 0.06),  # dorsales
				_e(Vector3(0.2, 1.3, 0.035), Vector3(0.09, 0.15, 0.11), skin, 0.06),
				_e(Vector3(0, 1.52, 0.045), Vector3(0.17, 0.075, 0.095), skin, 0.06),  # trapecios
				_e(Vector3(-0.1, 1.415, -0.105), Vector3(0.13, 0.085, 0.07), shade, 0.035),  # pectorales
				_e(Vector3(0.1, 1.415, -0.105), Vector3(0.13, 0.085, 0.07), shade, 0.035),
				_s(Vector3(-0.3, 1.47, 0.0), 0.085, skin, 0.06),  # arranque de los hombros
				_s(Vector3(0.3, 1.47, 0.0), 0.085, skin, 0.06),
				_e(Vector3(-0.13, 1.17, -0.075), Vector3(0.06, 0.1, 0.06), skin, 0.04),  # oblicuos
				_e(Vector3(0.13, 1.17, -0.075), Vector3(0.06, 0.1, 0.06), skin, 0.04),
			]
			for row in 3:  # abdominales
				for s in [-1, 1]:
					prims.append(_e(Vector3(s * 0.048, 1.285 - row * 0.068, -0.112), Vector3(0.042, 0.03, 0.026), shade, 0.018))
			prims.append(_cyl(Vector3(0, 0.93, 0), 0.218, 0.11, 0.025, c.tunic))  # faldón
			return prims
		"arm_l", "arm_r":
			var side := -1.0 if part == "arm_l" else 1.0
			return [
				_e(Vector3(0.01 * side, -0.02, 0), Vector3(0.105, 0.12, 0.11), skin),  # deltoides
				_cone(Vector3(0, -0.06, 0), Vector3(0, -0.3, 0), 0.07, 0.055, skin),
				_e(Vector3(0, -0.17, -0.035), Vector3(0.058, 0.1, 0.058), skin, 0.04),  # bíceps
				_e(Vector3(0, -0.15, 0.04), Vector3(0.058, 0.11, 0.052), skin, 0.04),  # tríceps
				_s(Vector3(0, -0.32, 0.012), 0.05, skin),  # codo
				_cone(Vector3(0, -0.33, 0), Vector3(0, -0.56, 0), 0.06, 0.04, skin),
				_e(Vector3(0, -0.38, -0.012), Vector3(0.064, 0.085, 0.058), skin, 0.04),  # antebrazo
				_box(Vector3(0, -0.62, -0.005), Vector3(0.045, 0.052, 0.05), 0.026, skin, 0.03),  # puño
				_cap(Vector3(-0.035 * side, -0.6, -0.035), Vector3(-0.025 * side, -0.64, -0.055), 0.016, skin, 0.015),
			]
		"leg_l", "leg_r":
			return [
				_cone(Vector3(0, -0.02, 0), Vector3(0, -0.42, 0), 0.11, 0.072, skin),  # muslo
				_e(Vector3(0, -0.2, -0.04), Vector3(0.085, 0.17, 0.08), skin, 0.05),  # cuádriceps
				_e(Vector3(0, -0.22, 0.04), Vector3(0.075, 0.15, 0.07), skin, 0.05),  # isquios
				_s(Vector3(0, -0.45, -0.012), 0.058, skin),  # rodilla
				_cone(Vector3(0, -0.46, 0), Vector3(0, -0.8, 0), 0.064, 0.044, skin),
				_e(Vector3(0, -0.56, 0.035), Vector3(0.06, 0.11, 0.06), skin, 0.04),  # gemelo
				_box(Vector3(0, -0.86, -0.045), Vector3(0.05, 0.035, 0.11), 0.02, skin, 0.03),  # pie
			]
	return []


# ============================================================ piezas rígidas

static func hard(kind: int, part: String) -> Array:
	var c := palette(kind)
	var dark := Color(0.05, 0.04, 0.035)
	match part:
		"head":
			var pieces := [
				[B.sphere(0.123, 18, true), B.at(Vector3(0, 0.17, 0.01)), c.metal],  # casco abierto
				[B.cylinder(0.132, 0.03, 18), B.at(Vector3(0, 0.17, 0.01)), c.metal.darkened(0.15)],  # aro
				[B.box(Vector3(0.025, 0.09, 0.06)), B.at(Vector3(-0.108, 0.12, -0.03), Vector3(0, 0, -0.12)), c.metal],  # carrilleras
				[B.box(Vector3(0.025, 0.09, 0.06)), B.at(Vector3(0.108, 0.12, -0.03), Vector3(0, 0, 0.12)), c.metal],
				[B.box(Vector3(0.24, 0.03, 0.05)), B.at(Vector3(0, 0.17, 0.12)), c.metal],  # cubrenuca
				# ojos y pupilas
				[B.sphere(0.017, 8), B.at(Vector3(-0.04, 0.15, -0.093)), c.eye],
				[B.sphere(0.017, 8), B.at(Vector3(0.04, 0.15, -0.093)), c.eye],
				[B.sphere(0.009, 6), B.at(Vector3(-0.039, 0.149, -0.108)), dark],
				[B.sphere(0.009, 6), B.at(Vector3(0.039, 0.149, -0.108)), dark],
				[B.box(Vector3(0.045, 0.007, 0.01)), B.at(Vector3(0, 0.072, -0.113)), dark.lightened(0.15)],  # boca
				[B.box(Vector3(0.045, 0.012, 0.012)), B.at(Vector3(-0.038, 0.172, -0.1), Vector3(0, 0, -0.3)), c.brow],
				[B.box(Vector3(0.045, 0.012, 0.012)), B.at(Vector3(0.038, 0.172, -0.1), Vector3(0, 0, 0.3)), c.brow],
			]
			if kind == 1:
				for s in [-1, 1]:  # cuernos
					pieces.append([B.capsule(0.022, 0.17, 8), B.at(Vector3(0.12 * s, 0.28, 0.0), Vector3(0, 0, -0.75 * s)), Color(0.88, 0.84, 0.74)])
			else:
				pieces.append([B.box(Vector3(0.03, 0.1, 0.3)), B.at(Vector3(0, 0.33, 0.02)), c.crest])  # cimera
				pieces.append([B.box(Vector3(0.02, 0.05, 0.26)), B.at(Vector3(0, 0.27, 0.02)), c.metal])
			return pieces
		"torso":
			return [
				[B.cylinder(0.205, 0.1, 18), B.at(Vector3(0, 1.075, 0)), c.leather],  # cinturón
				[B.box(Vector3(0.08, 0.08, 0.03)), B.at(Vector3(0, 1.075, -0.205)), c.metal],  # hebilla
				[B.box(Vector3(0.13, 0.26, 0.03)), B.at(Vector3(0, 0.86, -0.2)), c.tunic.darkened(0.25)],
				[B.box(Vector3(0.065, 0.6, 0.35)), B.at(Vector3(0, 1.33, 0.015), Vector3(0, 0, 0.6)), c.leather],  # correa
				[B.sphere(0.135, 16, true), B.at(Vector3(0.33, 1.51, 0), Vector3(0, 0, -0.5), Vector3(1.1, 1.0, 1.15)), c.metal],
			]
		"arm_l", "arm_r":
			var pieces := [
				[B.cylinder(0.068, 0.13, 14), B.at(Vector3(0, -0.47, -0.005)), c.leather],  # brazal
				[B.cylinder(0.071, 0.02, 14), B.at(Vector3(0, -0.41, -0.005)), c.metal],
			]
			if part == "arm_r":
				for y in [-0.09, -0.16, -0.23]:  # anillas de la manica
					pieces.append([B.cylinder(0.083, 0.045, 14), B.at(Vector3(0, y, 0)), c.metal])
				pieces.append_array(weapon(kind))
			return pieces
		"leg_l", "leg_r":
			var pieces := [
				[B.box(Vector3(0.12, 0.025, 0.25)), B.at(Vector3(0, -0.895, -0.045)), c.leather],  # suela
				[B.cylinder(0.052, 0.025, 12), B.at(Vector3(0, -0.76, 0)), c.leather],
				[B.cylinder(0.058, 0.02, 12), B.at(Vector3(0, -0.7, 0)), c.leather],
				[B.box(Vector3(0.11, 0.02, 0.03)), B.at(Vector3(0, -0.85, -0.1)), c.leather],
			]
			if part == "leg_l":
				pieces.append([B.cylinder(0.074, 0.28, 14), B.at(Vector3(0, -0.62, -0.012)), c.metal])  # greba
			return pieces
	return []


static func weapon(kind: int) -> Array:
	if kind == 2:
		# arco: las palas van a lo largo de Z (vertical cuando el brazo apunta al frente)
		# y se curvan hacia el arquero (+Y); la cuerda une las puntas
		var wood := Color(0.42, 0.26, 0.12)
		var pieces := []
		var n := 10
		for i in n:
			var z0 := lerpf(-0.55, 0.55, float(i) / n)
			var z1 := lerpf(-0.55, 0.55, float(i + 1) / n)
			var y0 := -0.66 + 0.15 * pow(z0 / 0.55, 2)
			var y1 := -0.66 + 0.15 * pow(z1 / 0.55, 2)
			var mid := Vector3(0, (y0 + y1) / 2, (z0 + z1) / 2)
			var ang := atan2(y1 - y0, z1 - z0)
			pieces.append([B.box(Vector3(0.025, 0.03, Vector2(z1 - z0, y1 - y0).length() + 0.01)), B.at(mid, Vector3(-ang, 0, 0)), wood])
		pieces.append([B.box(Vector3(0.004, 0.004, 1.1)), B.at(Vector3(0, -0.51, 0)), Color(0.85, 0.82, 0.72)])
		pieces.append([B.box(Vector3(0.035, 0.08, 0.04)), B.at(Vector3(0, -0.66, 0)), Color(0.3, 0.18, 0.1)])
		return pieces
	if kind == 3:
		# tridente: asta larga hacia delante y tres puntas de hierro
		var wood := Color(0.38, 0.25, 0.13)
		var iron := Color(0.5, 0.5, 0.5)
		var pieces := [
			[B.cylinder(0.018, 1.6, 8), B.at(Vector3(0, -0.86, 0)), wood],
			[B.box(Vector3(0.16, 0.02, 0.02)), B.at(Vector3(0, -1.66, 0)), iron],
		]
		for x in [-0.07, 0.0, 0.07]:
			pieces.append([B.box(Vector3(0.012, 0.2, 0.012)), B.at(Vector3(x, -1.77, 0)), iron])
			var tip := CylinderMesh.new()
			tip.top_radius = 0.016
			tip.bottom_radius = 0.0
			tip.height = 0.06
			tip.radial_segments = 4
			tip.rings = 1
			pieces.append([tip, B.at(Vector3(x, -1.9, 0)), iron])
		return pieces
	if kind == 1:
		var wood := Color(0.35, 0.22, 0.12)
		var pieces := [
			[B.cylinder(0.028, 0.3, 10), B.at(Vector3(0, -0.72, 0)), wood],
			[B.cylinder(0.075, 0.32, 12), B.at(Vector3(0, -1.0, 0)), wood.darkened(0.2)],
		]
		for i in 6:
			var a := TAU * i / 6.0
			pieces.append([B.box(Vector3(0.03, 0.03, 0.03)), B.at(Vector3(cos(a) * 0.08, -1.0 - (i % 2) * 0.08, sin(a) * 0.08)), Color(0.5, 0.5, 0.5)])
		return pieces
	return [
		[B.box(Vector3(0.03, 0.1, 0.03)), B.at(Vector3(0, -0.66, 0)), Color(0.3, 0.18, 0.1)],
		[B.box(Vector3(0.035, 0.025, 0.11)), B.at(Vector3(0, -0.72, 0)), palette(kind).metal],
		[B.box(Vector3(0.008, 0.46, 0.055)), B.at(Vector3(0, -0.96, 0)), Color(0.8, 0.82, 0.85)],
	]


# ===================================================================== SDF

static func _prim_dist(pr: Array, p: Vector3) -> float:
	match pr[0]:
		SPHERE:
			return p.distance_to(pr[1]) - pr[2]
		ELLIPSOID:
			var q: Vector3 = p - pr[1]
			var r: Vector3 = pr[2]
			var k0 := (q / r).length()
			var k1 := (q / (r * r)).length()
			return k0 * (k0 - 1.0) / maxf(k1, 1e-6)
		CAPSULE:
			var a: Vector3 = pr[1]
			var ba: Vector3 = pr[2] - a
			var pa := p - a
			var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
			return (pa - ba * h).length() - pr[3]
		CONE:
			return _round_cone(p, pr[1], pr[2], pr[3], pr[4])
		RBOX:
			var q: Vector3 = (p - pr[1]).abs() - (pr[2] - Vector3.ONE * pr[3])
			return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - pr[3]
		RCYL:
			var q: Vector3 = p - pr[1]
			var rr: float = pr[4]
			var dx: float = Vector2(q.x, q.z).length() - pr[2] + rr
			var dy: float = absf(q.y) - pr[3] + rr
			return minf(maxf(dx, dy), 0.0) + Vector2(maxf(dx, 0.0), maxf(dy, 0.0)).length() - rr
	return 1e9


static func _round_cone(p: Vector3, a: Vector3, b: Vector3, r1: float, r2: float) -> float:
	var ba := b - a
	var l2 := ba.dot(ba)
	var rr := r1 - r2
	var a2 := l2 - rr * rr
	var il2 := 1.0 / l2
	var pa := p - a
	var y := pa.dot(ba)
	var z := y - l2
	var xv := pa * l2 - ba * y
	var x2 := xv.dot(xv)
	var y2 := y * y * l2
	var z2 := z * z * l2
	var k := signf(rr) * rr * rr * x2
	if signf(z) * a2 * z2 > k:
		return sqrt(x2 + z2) * il2 - r2
	if signf(y) * a2 * y2 < k:
		return sqrt(x2 + y2) * il2 - r1
	return (sqrt(x2 * a2 * il2) + y * rr) * il2 - r1


static func _smin(a: float, b: float, k: float) -> float:
	if k <= 0.0:
		return minf(a, b)
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


static func sdf(prims: Array, p: Vector3) -> float:
	var d := 1e9
	for pr in prims:
		d = _smin(d, _prim_dist(pr, p), pr[pr.size() - 1])
	return d


static func _color_at(prims: Array, p: Vector3) -> Color:
	var dists := []
	var dmin := 1e9
	for pr in prims:
		var d := _prim_dist(pr, p)
		dists.append(d)
		dmin = minf(dmin, d)
	var acc := Color(0, 0, 0, 0)
	var wsum := 0.0
	for i in prims.size():
		var w := exp(-(float(dists[i]) - dmin) * 160.0)
		var col: Color = prims[i][prims[i].size() - 2]
		acc += col * w
		wsum += w
	return acc / wsum


# ============================================================ surface nets

static func _bounds(prims: Array) -> AABB:
	var box := AABB()
	var first := true
	for pr in prims:
		var c: Vector3
		var r: float
		match pr[0]:
			SPHERE: c = pr[1]; r = pr[2]
			ELLIPSOID: c = pr[1]; r = (pr[2] as Vector3)[(pr[2] as Vector3).max_axis_index()]
			CAPSULE: c = (pr[1] + pr[2]) * 0.5; r = (pr[1] as Vector3).distance_to(pr[2]) * 0.5 + pr[3]
			CONE: c = (pr[1] + pr[2]) * 0.5; r = (pr[1] as Vector3).distance_to(pr[2]) * 0.5 + maxf(pr[3], pr[4])
			RBOX: c = pr[1]; r = (pr[2] as Vector3).length()
			RCYL: c = pr[1]; r = Vector2(pr[2], pr[3]).length()
		var b := AABB(c - Vector3.ONE * r, Vector3.ONE * r * 2.0)
		box = b if first else box.merge(b)
		first = false
	return box.grow(0.04)


## Convierte el campo de distancia en una malla cerrada y suave.
static func surface_nets(prims: Array, voxel: float) -> Dictionary:
	var box := _bounds(prims)
	var nx := int(ceil(box.size.x / voxel)) + 1
	var ny := int(ceil(box.size.y / voxel)) + 1
	var nz := int(ceil(box.size.z / voxel)) + 1
	var o := box.position
	var f := PackedFloat32Array()
	f.resize(nx * ny * nz)
	for z in nz:
		for y in ny:
			for x in nx:
				f[x + nx * (y + ny * z)] = sdf(prims, o + Vector3(x, y, z) * voxel)

	var corners: Array[Vector3i] = []
	for i in 8:
		corners.append(Vector3i(i & 1, (i >> 1) & 1, (i >> 2) & 1))
	var edges: Array[Vector2i] = []
	for i in 8:
		for bit in [1, 2, 4]:
			if (i & bit) == 0:
				edges.append(Vector2i(i, i | bit))

	var cx := nx - 1
	var cy := ny - 1
	var cell_vert := PackedInt32Array()
	cell_vert.resize(cx * cy * (nz - 1))
	cell_vert.fill(-1)
	var verts := PackedVector3Array()
	var vals := PackedFloat32Array()
	vals.resize(8)
	for z in nz - 1:
		for y in ny - 1:
			for x in nx - 1:
				var mask := 0
				for i in 8:
					var cc := corners[i]
					var v := f[(x + cc.x) + nx * ((y + cc.y) + ny * (z + cc.z))]
					vals[i] = v
					if v < 0.0:
						mask |= 1 << i
				if mask == 0 or mask == 255:
					continue
				var sum := Vector3.ZERO
				var n := 0
				for e in edges:
					var va := vals[e.x]
					var vb := vals[e.y]
					if (va < 0.0) != (vb < 0.0):
						var t := va / (va - vb)
						sum += Vector3(corners[e.x]).lerp(Vector3(corners[e.y]), t)
						n += 1
				cell_vert[x + cx * (y + cy * z)] = verts.size()
				verts.append(o + (Vector3(x, y, z) + sum / n) * voxel)

	var indices := PackedInt32Array()
	for z in nz:
		for y in ny:
			for x in nx:
				var v0 := f[x + nx * (y + ny * z)]
				for axis in 3:
					var q := Vector3i(x, y, z)
					q[axis] += 1
					if q.x >= nx or q.y >= ny or q.z >= nz:
						continue
					var v1 := f[q.x + nx * (q.y + ny * q.z)]
					if (v0 < 0.0) == (v1 < 0.0):
						continue
					var quad: Array[Vector3i] = []
					match axis:
						0: quad = [Vector3i(x, y - 1, z - 1), Vector3i(x, y, z - 1), Vector3i(x, y, z), Vector3i(x, y - 1, z)]
						1: quad = [Vector3i(x - 1, y, z - 1), Vector3i(x - 1, y, z), Vector3i(x, y, z), Vector3i(x, y, z - 1)]
						2: quad = [Vector3i(x - 1, y - 1, z), Vector3i(x, y - 1, z), Vector3i(x, y, z), Vector3i(x - 1, y, z)]
					var ids := PackedInt32Array()
					var ok := true
					for cq in quad:
						if cq.x < 0 or cq.y < 0 or cq.z < 0 or cq.x >= cx or cq.y >= cy or cq.z >= nz - 1:
							ok = false
							break
						var id := cell_vert[cq.x + cx * (cq.y + cy * cq.z)]
						if id < 0:
							ok = false
							break
						ids.append(id)
					if not ok:
						continue
					# orientación: la cara mira hacia fuera (de dentro a fuera del sólido)
					if v0 < 0.0:
						indices.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])
					else:
						indices.append_array([ids[0], ids[2], ids[1], ids[0], ids[3], ids[2]])

	# normales por gradiente, color por primitiva más cercana y oclusión ambiental horneada
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var eps := voxel * 0.25
	for p in verts:
		var g := Vector3(
			sdf(prims, p + Vector3(eps, 0, 0)) - sdf(prims, p - Vector3(eps, 0, 0)),
			sdf(prims, p + Vector3(0, eps, 0)) - sdf(prims, p - Vector3(0, eps, 0)),
			sdf(prims, p + Vector3(0, 0, eps)) - sdf(prims, p - Vector3(0, 0, eps)))
		var nrm := g.normalized() if g.length() > 1e-8 else Vector3.UP
		normals.append(nrm)
		var occ := 0.0
		var w := 1.0
		for i in range(1, 6):
			var h := 0.012 * i
			occ += (h - sdf(prims, p + nrm * h)) * w
			w *= 0.7
		var ao := clampf(1.0 - occ * 9.0, 0.45, 1.0)
		var col := _color_at(prims, p)
		colors.append(Color(col.r * ao, col.g * ao, col.b * ao, 1.0))

	# Godot toma como cara frontal el orden horario: cada triángulo se orienta con la normal real
	for i in range(0, indices.size(), 3):
		var a := verts[indices[i]]
		var b := verts[indices[i + 1]]
		var cc := verts[indices[i + 2]]
		var avg := normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]]
		if (b - a).cross(cc - a).dot(avg) > 0.0:
			var t := indices[i + 1]
			indices[i + 1] = indices[i + 2]
			indices[i + 2] = t
	return {"v": verts, "n": normals, "c": colors, "i": indices}
