extends Node3D
## Construye el modelo del arma al iniciar. Piezas agrupadas por material
## (una malla por material) para ahorrar llamadas de dibujo.

enum Type { RIFLE, KNIFE }

@export var type: Type = Type.RIFLE


func _ready() -> void:
	var groups := _rifle() if type == Type.RIFLE else _knife()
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
