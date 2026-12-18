extends Node
## Capturas para revisar el aspecto sin visor.
## godot --xr-mode off --path . res://tests/screenshot.tscn -- <ruta_salida_sin_extension>

var main: Node
var frame := 0
var cam: Camera3D
var out := OS.get_environment("TEMP") + "/shot"
var enemies: Array[Enemy] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("Player/XRCamera3D/Vignette").free()
	main.get_node("WaveManager").set_script(null)
	cam = Camera3D.new()
	cam.fov = 80
	add_child(cam)
	cam.current = true
	var scene: PackedScene = load("res://scenes/enemy/enemy.tscn")
	for s in [[Vector3(-1.0, 0.1, -3.6), 0], [Vector3(1.2, 0.1, -4.0), 1], [Vector3(2.8, 0.1, -6.5), 0],
			[Vector3(-2.8, 0.1, -6.0), 0]]:
		var e: Enemy = scene.instantiate()
		e.kind = s[1]
		main.add_child(e)
		e.global_position = s[0]
		e.rotation.y = PI + randf_range(-0.3, 0.3)  # mirando al jugador (+Z)
		e.set_physics_process(false)
		enemies.append(e)


func _process(_delta: float) -> void:
	frame += 1
	if frame == 3:
		var sword: MeleeWeapon = main.get_node("Sword")
		var mace: MeleeWeapon = main.get_node("Mace")
		_hit(sword, enemies[2], "arm_l", 7.0)
		_hit(mace, enemies[3], "head", 7.0)  # muere y cae como ragdoll
		_hit(sword, enemies[0], "torso", 3.0)
		enemies[1]._set_state("windup")
		enemies[1]._state_t = 0.3
		enemies[1]._animate(0.016, 0.0)
	if frame == 50:
		cam.global_position = Vector3(0.2, 1.65, 0.3)
		cam.look_at(Vector3(0, 1.1, -5))
	if frame == 60:
		_save(out + "_1.png")
		cam.global_position = Vector3(0.0, 1.4, -0.2)
		cam.look_at(Vector3(0.0, 0.9, -1.1))
	if frame == 72:
		_save(out + "_2.png")
		cam.global_position = Vector3(0, 1.7, 8)
		cam.look_at(Vector3(0, 3.5, -12))
	if frame == 84:
		_save(out + "_3.png")
		# primer plano de los dos gladiadores de delante
		cam.global_position = Vector3(0.1, 1.55, -1.6)
		cam.look_at(Vector3(0.1, 1.2, -3.8))
	if frame == 96:
		_save(out + "_4.png")
		get_tree().quit()


func _hit(w: MeleeWeapon, e: Enemy, part: String, speed: float) -> void:
	w._vel = Vector3(0.5, 0, -speed)
	w._cooldowns.clear()
	w._on_area(e.parts[part].hitbox)


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("guardado ", path)
