extends Node
## Captura de pantalla para revisar el aspecto sin visor.
## godot --path . res://tests/screenshot.tscn -- <ruta_salida_sin_extension>

var main: Node
var frame := 0
var cam: Camera3D
var out := OS.get_environment("TEMP") + "/shot"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	# El viñeteado es para la cámara del visor; se oculta en la cámara de captura.
	main.get_node("Player/XRCamera3D/Vignette").visible = false
	cam = Camera3D.new()
	cam.fov = 80
	add_child(cam)
	cam.current = true
	var scene: PackedScene = load("res://scenes/enemy/enemy.tscn")
	var spots := [[Vector3(-1.2, 0.1, -5), 0], [Vector3(1.0, 0.1, -4.2), 1], [Vector3(2.6, 0.1, -7), 0],
			[Vector3(-3, 0.1, -8), 1]]
	for s in spots:
		var e: Enemy = scene.instantiate()
		e.kind = s[1]
		main.add_child(e)
		e.global_position = s[0]
		e.set_physics_process(false)


func _process(_delta: float) -> void:
	frame += 1
	if frame == 3:
		# un poco de gore para la foto
		var enemies := get_tree().get_nodes_in_group("enemies")
		var e2: Enemy = enemies[2]
		e2.parts["arm_l"].hitbox.hit(100.0, e2.global_position + Vector3.UP * 1.3, Vector3.BACK)
		var e0: Enemy = enemies[0]
		e0.parts["torso"].hitbox.hit(30.0, e0.global_position + Vector3.UP * 1.2, Vector3.BACK)
	if frame == 20:
		cam.global_position = Vector3(0.2, 1.65, 0.4)
		cam.look_at(Vector3(0, 1.0, -5))
		var gun: Node3D = main.get_node("Gun")
		gun.freeze = true
	if frame == 40:
		_save(out + "_1.png")
		# primer plano de la mesa de armas
		cam.global_position = Vector3(0.1, 1.35, -0.9)
		cam.look_at(Vector3(0.1, 0.95, -1.5))
	if frame == 55:
		_save(out + "_2.png")
		cam.global_position = Vector3(0, 1.7, 6)
		cam.look_at(Vector3(-6, 0.5, -6))
	if frame == 70:
		_save(out + "_3.png")
		get_tree().quit()


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("guardado ", path)
