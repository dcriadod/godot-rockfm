extends Node
## Vista previa en PC, sin gafas.
## Controles: clic derecho + ratón = mirar | WASD = moverse | Q/E = bajar/subir | Shift = rápido
##            clic izquierdo = golpe de espada | clic central = golpe de maza | R = reiniciar | Esc = salir

var main: Node
var cam: Camera3D
var yaw := 0.0
var pitch := -0.1
var help: Label


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	# El viñeteado se dibuja en espacio de pantalla para la cámara del visor y se reactiva
	# solo al detectar movimiento: en una cámara de PC tapa toda la imagen. Se elimina aquí.
	main.get_node("Player/XRCamera3D/Vignette").free()
	main.get_node("Player/XRCamera3D/DamageFlash").free()
	var player := main.get_node("Player")
	player.max_health = 1e9  # invulnerable en la vista previa
	player.health = 1e9
	cam = Camera3D.new()
	cam.fov = 75
	cam.position = Vector3(0, 1.7, 1.5)
	add_child(cam)
	cam.current = true
	help = Label.new()
	help.text = "Clic dcho + ratón: mirar   WASD: mover   Q/E: bajar/subir   Shift: rápido\n" + \
			"Clic izq: espada   Clic central: maza   R: reiniciar   Esc: salir"
	help.position = Vector2(12, 10)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 6)
	add_child(help)
	var cross := Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 28)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	add_child(cross)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= e.relative.x * 0.004
		pitch = clampf(pitch - e.relative.y * 0.004, -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_strike("Sword", 7.0)
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			_strike("Mace", 7.0)
	elif e is InputEventKey and e.pressed:
		if e.keycode == KEY_ESCAPE:
			get_tree().quit()
		elif e.keycode == KEY_R:
			get_tree().reload_current_scene()


func _process(delta: float) -> void:
	cam.rotation = Vector3(pitch, yaw, 0)
	var v := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): v.z -= 1
	if Input.is_key_pressed(KEY_S): v.z += 1
	if Input.is_key_pressed(KEY_A): v.x -= 1
	if Input.is_key_pressed(KEY_D): v.x += 1
	if Input.is_key_pressed(KEY_Q): v.y -= 1
	if Input.is_key_pressed(KEY_E): v.y += 1
	var spd := 12.0 if Input.is_key_pressed(KEY_SHIFT) else 4.0
	cam.position += (cam.global_basis * v).normalized() * spd * delta if v != Vector3.ZERO else Vector3.ZERO
	# el "jugador" sigue a la cámara para que los gladiadores vengan hacia ti
	var player: Node3D = main.get_node("Player")
	player.global_position = Vector3(cam.global_position.x, 0, cam.global_position.z)


## Golpe simulado: lanza un rayo desde el centro de la pantalla contra las zonas golpeables.
func _strike(weapon_name: String, speed: float) -> void:
	var w: MeleeWeapon = main.get_node(weapon_name)
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 6.0, 128)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var r := cam.get_world_3d().direct_space_state.intersect_ray(q)
	if r and r.collider is Hitbox:
		w._vel = dir * speed
		w._cooldowns.clear()
		w._on_area(r.collider)
