extends Node3D
## Construye el modelo del arma al iniciar. Piezas agrupadas por material
## (una malla por material) para ahorrar llamadas de dibujo.

enum Type { RIFLE, KNIFE, SWORD, MACE, AXE, SPEAR, SHIELD, HAMMER }

@export var type: Type = Type.RIFLE


func _ready() -> void:
	var groups: Array
	match type:
		Type.RIFLE: groups = _rifle()
		Type.KNIFE: groups = _knife()
		Type.SWORD: groups = _sword()
		Type.MACE: groups = _mace()
		Type.AXE: groups = _axe()
		Type.SPEAR: groups = _spear()
		Type.SHIELD: groups = _shield()
		Type.HAMMER: groups = _hammer()
	for g in groups:
		var mi := MeshInstance3D.new()
		mi.mesh = BodyBuilder.merge(g[1])
		mi.material_override = g[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Devuelve [[material, piezas], ...]. Empuñadura en el origen, cañón hacia -Z.
func _rifle() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	var metal := [
		[B.box(Vector3(0.05, 0.075, 0.3)), B.at(Vector3(0, 0.045, -0.1)), W],  # cajón de mecanismos
		[B.box(Vector3(0.026, 0.012, 0.28)), B.at(Vector3(0, 0.089, -0.12)), W],  # raíl
		[B.cylinder(0.011, 0.24, 8), B.at(Vector3(0, 0.045, -0.6), X90), W],  # cañón
		[B.cylinder(0.017, 0.06, 8), B.at(Vector3(0, 0.045, -0.74), X90), W],  # bocacha
		[B.box(Vector3(0.008, 0.05, 0.012)), B.at(Vector3(0, 0.083, -0.52)), W],  # punto de mira
		[B.box(Vector3(0.026, 0.03, 0.03)), B.at(Vector3(0, 0.06, -0.52)), W],
		[B.box(Vector3(0.02, 0.015, 0.03)), B.at(Vector3(0.03, 0.06, 0.02)), W],  # palanca de carga
		[B.box(Vector3(0.006, 0.022, 0.008)), B.at(Vector3(0, -0.004, -0.035), Vector3(0.3, 0, 0)), W],
		[B.box(Vector3(0.01, 0.008, 0.075)), B.at(Vector3(0, -0.026, -0.04)), W],  # guardamonte
		[B.box(Vector3(0.028, 0.1, 0.075)), B.at(Vector3(0, -0.035, -0.135), Vector3(-0.15, 0, 0)), W],
		[B.box(Vector3(0.028, 0.08, 0.07)), B.at(Vector3(0, -0.11, -0.12), Vector3(-0.38, 0, 0)), W],
		# mira de punto rojo abierta (marco)
		[B.box(Vector3(0.038, 0.01, 0.06)), B.at(Vector3(0, 0.1, -0.15)), W],
		[B.box(Vector3(0.004, 0.042, 0.06)), B.at(Vector3(-0.017, 0.122, -0.15)), W],
		[B.box(Vector3(0.004, 0.042, 0.06)), B.at(Vector3(0.017, 0.122, -0.15)), W],
		[B.box(Vector3(0.038, 0.004, 0.06)), B.at(Vector3(0, 0.145, -0.15)), W],
	]
	var polymer := [
		[B.box(Vector3(0.058, 0.065, 0.25)), B.at(Vector3(0, 0.045, -0.37)), W],  # guardamanos
		[B.box(Vector3(0.032, 0.11, 0.048)), B.at(Vector3(0, -0.045, 0.02), Vector3(0.3, 0, 0)), W],
		[B.box(Vector3(0.042, 0.07, 0.2)), B.at(Vector3(0, 0.035, 0.2)), W],  # culata
		[B.box(Vector3(0.03, 0.02, 0.12)), B.at(Vector3(0, 0.077, 0.2)), W],
		[B.box(Vector3(0.046, 0.12, 0.02)), B.at(Vector3(0, 0.02, 0.305)), W],
	]
	var dot := [[B.sphere(0.0025, 6), B.at(Vector3(0, 0.122, -0.17)), W]]
	return [
		[Mats.gun_metal(), metal],
		[Mats.polymer(), polymer],
		[Mats.plain(Color(1, 0.05, 0.05), 0.5, 0.0, 6.0), dot],
	]


## Prisma para puntas: vértice hacia -Z, ancho en Y, grosor en X.
func _tip(width: float, length: float, thick: float) -> Array:
	var m := PrismMesh.new()
	m.size = Vector3(width, length, thick)
	var b := Basis(Vector3(0, 0, 1), PI / 2) * Basis(Vector3(1, 0, 0), -PI / 2)
	return [m, b]


func _steel() -> StandardMaterial3D:
	return Mats.textured("metal032", Color(0.85, 0.87, 0.9), 10.0, 0.22, 0.95, false)


func _bronze() -> StandardMaterial3D:
	return Mats.textured("metal032", Color(0.85, 0.6, 0.3), 10.0, 0.35, 0.9, false)


func _handle_wood() -> StandardMaterial3D:
	return Mats.textured("wood049", Color(0.55, 0.38, 0.24), 6.0, 0.85, 0.0, false)


## Espada corta: empuñadura en el origen, hoja hacia -Z con el filo en vertical.
func _sword() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	var tip := _tip(0.055, 0.08, 0.008)
	return [
		[_steel(), [
			[B.box(Vector3(0.008, 0.055, 0.46)), B.at(Vector3(0, 0, -0.31)), W],
			[tip[0], Transform3D(tip[1], Vector3(0, 0, -0.58)), W],
		]],
		[_bronze(), [
			[B.box(Vector3(0.035, 0.11, 0.03)), B.at(Vector3(0, 0, -0.07)), W],  # guarda
			[B.sphere(0.03, 10), B.at(Vector3(0, 0, 0.075)), W],  # pomo
		]],
		[Mats.plain(Color(0.3, 0.18, 0.1), 0.9), [
			[B.cylinder(0.018, 0.12, 10), B.at(Vector3(0, 0, 0.0), X90), W],
		]],
	]


## Maza: mango de madera y cabeza de hierro con pinchos.
func _mace() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	var iron := [
		[B.sphere(0.075, 12), B.at(Vector3(0, 0, -0.52)), W],
		[B.cylinder(0.03, 0.05, 10), B.at(Vector3(0, 0, -0.44), X90), W],  # collar
	]
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = 0.022
	spike.height = 0.07
	spike.radial_segments = 6
	spike.rings = 1
	for i in 8:
		var a := TAU * i / 8.0
		var dir := Vector3(cos(a), sin(a), 0)
		var b := Basis(Vector3.UP.cross(dir).normalized(), Vector3.UP.angle_to(dir)) if not dir.is_equal_approx(Vector3.UP) else Basis()
		iron.append([spike, Transform3D(b, Vector3(0, 0, -0.52) + dir * 0.09), W])
	iron.append([spike, Transform3D(Basis(Vector3(1, 0, 0), -PI / 2), Vector3(0, 0, -0.61)), W])
	return [
		[Mats.textured("metal032", Color(0.3, 0.3, 0.32), 10.0, 0.45, 0.85, false), iron],
		[_handle_wood(), [
			[B.cylinder(0.019, 0.56, 10), B.at(Vector3(0, 0, -0.18), X90), W],
		]],
		[Mats.plain(Color(0.25, 0.15, 0.08), 0.95), [
			[B.cylinder(0.022, 0.14, 10), B.at(Vector3(0, 0, 0.0), X90), W],  # cuero de la empuñadura
		]],
	]


## Hacha de una mano: hoja hacia +Y.
func _axe() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	return [
		[_steel(), [
			[B.box(Vector3(0.012, 0.1, 0.1)), B.at(Vector3(0, 0.07, -0.5)), W],
			[B.box(Vector3(0.01, 0.06, 0.16)), B.at(Vector3(0, 0.13, -0.5)), W],  # filo ancho
			[B.box(Vector3(0.03, 0.05, 0.06)), B.at(Vector3(0, -0.005, -0.5)), W],  # ojo/talón
		]],
		[_handle_wood(), [
			[B.cylinder(0.02, 0.62, 10), B.at(Vector3(0, 0, -0.22), X90), W],
		]],
		[Mats.plain(Color(0.25, 0.15, 0.08), 0.95), [
			[B.cylinder(0.023, 0.13, 10), B.at(Vector3(0, 0, 0.0), X90), W],
		]],
	]


## Lanza: asta larga, punta de bronce en forma de hoja.
func _spear() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	var tip := _tip(0.05, 0.1, 0.008)
	return [
		[_bronze(), [
			[B.box(Vector3(0.008, 0.05, 0.16)), B.at(Vector3(0, 0, -1.17)), W],
			[tip[0], Transform3D(tip[1], Vector3(0, 0, -1.3)), W],
			[B.cylinder(0.022, 0.07, 10), B.at(Vector3(0, 0, -1.07), X90), W],  # casquillo
			[B.cylinder(0.02, 0.05, 10), B.at(Vector3(0, 0, 0.5), X90), W],  # regatón
		]],
		[_handle_wood(), [
			[B.cylinder(0.017, 1.55, 10), B.at(Vector3(0, 0, -0.29), X90), W],
		]],
	]


## Escudo redondo de madera con borde y umbo de bronce. Asa en el origen, cara hacia -Z.
func _shield() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	var bronze := [
		[B.sphere(0.07, 14, true), B.at(Vector3(0, 0, -0.065), Vector3(-PI / 2, 0, 0)), W],  # umbo
	]
	var rim := TorusMesh.new()
	rim.inner_radius = 0.3
	rim.outer_radius = 0.33
	rim.rings = 32
	rim.ring_segments = 6
	bronze.append([rim, B.at(Vector3(0, 0, -0.05), X90), W])
	for i in 8:
		var a := TAU * i / 8.0
		bronze.append([B.sphere(0.012, 6), B.at(Vector3(cos(a) * 0.25, sin(a) * 0.25, -0.068)), W])  # clavos
	return [
		[Mats.textured("wood049", Color(0.6, 0.22, 0.14), 4.0, 0.8, 0.0, false), [
			[B.cylinder(0.31, 0.03, 32), B.at(Vector3(0, 0, -0.05), X90), W],
		]],
		[_bronze(), bronze],
		[Mats.plain(Color(0.3, 0.18, 0.1), 0.9), [
			[B.box(Vector3(0.14, 0.03, 0.03)), B.at(Vector3(0, 0, 0.0)), W],  # asa
			[B.box(Vector3(0.025, 0.03, 0.04)), B.at(Vector3(-0.07, 0, -0.02)), W],
			[B.box(Vector3(0.025, 0.03, 0.04)), B.at(Vector3(0.07, 0, -0.02)), W],
		]],
	]


## Martillo de guerra a dos manos: mango largo y cabeza de hierro.
func _hammer() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	return [
		[Mats.textured("metal032", Color(0.35, 0.35, 0.37), 10.0, 0.45, 0.85, false), [
			[B.box(Vector3(0.13, 0.26, 0.14)), B.at(Vector3(0, 0, -0.86)), W],
			[B.box(Vector3(0.15, 0.04, 0.16)), B.at(Vector3(0, 0.13, -0.86)), W],
			[B.box(Vector3(0.15, 0.04, 0.16)), B.at(Vector3(0, -0.13, -0.86)), W],
			[B.cylinder(0.03, 0.06, 10), B.at(Vector3(0, 0, -0.74), X90), W],
		]],
		[_handle_wood(), [
			[B.cylinder(0.022, 1.05, 10), B.at(Vector3(0, 0, -0.32), X90), W],
		]],
		[Mats.plain(Color(0.25, 0.15, 0.08), 0.95), [
			[B.cylinder(0.026, 0.16, 10), B.at(Vector3(0, 0, 0.1), X90), W],
			[B.cylinder(0.026, 0.12, 10), B.at(Vector3(0, 0, -0.38), X90), W],  # segunda empuñadura
		]],
	]


func _knife() -> Array:
	var B := BodyBuilder
	var W := Color.WHITE
	var tip := PrismMesh.new()
	tip.size = Vector3(0.032, 0.05, 0.004)
	# Rx(-90) apunta el vértice hacia -Z; Rz(90) pone el ancho en Y y el grosor en X
	var tip_basis := Basis(Vector3(0, 0, 1), PI / 2) * Basis(Vector3(1, 0, 0), -PI / 2)
	var steel := [
		[B.box(Vector3(0.012, 0.075, 0.012)), B.at(Vector3(0, 0, -0.055)), W],  # guarda
		[B.box(Vector3(0.004, 0.032, 0.2)), B.at(Vector3(0, 0.002, -0.16)), W],  # hoja
		[tip, Transform3D(tip_basis, Vector3(0, 0.002, -0.285)), W],
	]
	var handle := [
		[B.cylinder(0.015, 0.11, 10), B.at(Vector3(0, 0, 0.0), Vector3(PI / 2, 0, 0)), W],
		[B.box(Vector3(0.034, 0.03, 0.02)), B.at(Vector3(0, 0, 0.065)), W],  # pomo
	]
	return [
		[Mats.textured("metal032", Color(0.85, 0.87, 0.9), 10.0, 0.2, 0.95, false), steel],
		[Mats.plain(Color(0.1, 0.1, 0.09), 0.9), handle],
	]
