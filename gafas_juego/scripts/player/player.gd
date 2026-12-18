extends XROrigin3D
## Jugador gladiador: vida, daño, HUD de muñeca, brazales y récord.

signal died

const LEATHER := Color(0.42, 0.26, 0.14)
const BRONZE := Color(0.8, 0.58, 0.28)
const HURT_LAYER := 512

@export var max_health := 100.0

var health := 100.0
var dead := false

@onready var camera: XRCamera3D = $XRCamera3D
@onready var flash: MeshInstance3D = $XRCamera3D/DamageFlash
@onready var hud: Label3D = $ManoIzquierda/Hud
@onready var left: XRController3D = $ManoIzquierda
@onready var right: XRController3D = $ManoDerecha

const BASE_SPEED := 1.8  ## velocidad del joystick (igual que en player.tscn)

var _entangled_until := 0.0
var _message: Label3D
var _flash_mat: StandardMaterial3D
var _hud_timer := 0.0


func _ready() -> void:
	add_to_group("player")
	Game.player = self
	health = max_health
	_flash_mat = flash.material_override
	flash.visible = false
	_message = Label3D.new()
	_message.font_size = 96
	_message.pixel_size = 0.004
	_message.modulate = Color(1, 0.9, 0.3)
	_message.outline_size = 24
	_message.no_depth_test = true
	_message.visible = false
	add_child(_message)
	_add_sleeve(left)
	_add_sleeve(right)
	_add_hurtbox()
	_update_hud()


## Zona del cuerpo del jugador que reciben los golpes enemigos (cabeza y torso).
func _add_hurtbox() -> void:
	var area := Area3D.new()
	area.name = "Hurtbox"
	area.collision_layer = HURT_LAYER
	area.collision_mask = 0
	area.monitoring = false
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.22
	cap.height = 0.9
	cs.shape = cap
	cs.position = Vector3(0, -0.3, 0.05)
	area.add_child(cs)
	camera.add_child(area)


## Brazal de cuero con anillas de bronce, detrás de la mano.
func _add_sleeve(controller: XRController3D) -> void:
	var X90 := Vector3(PI / 2, 0, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = BodyBuilder.merge([
		[BodyBuilder.cylinder(0.044, 0.2, 12), BodyBuilder.at(Vector3(0, 0, 0.13), X90), LEATHER],
		[BodyBuilder.cylinder(0.047, 0.025, 12), BodyBuilder.at(Vector3(0, 0, 0.05), X90), BRONZE],
		[BodyBuilder.cylinder(0.047, 0.025, 12), BodyBuilder.at(Vector3(0, 0, 0.2), X90), BRONZE],
		[BodyBuilder.cylinder(0.04, 0.1, 12), BodyBuilder.at(Vector3(0, 0, 0.28), X90), Color(0.85, 0.62, 0.47)],
	])
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.7
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, -0.02, 0.11)
	mi.rotation.x = deg_to_rad(-15)
	controller.add_child(mi)


func _process(delta: float) -> void:
	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = 0.2
		_update_hud()
	_check_floor(delta)


var _tracked_time := 0.0
var _height_warned := false


## Rescate si el jugador atraviesa el suelo y aviso si la altura de la cabeza no tiene sentido
## (pasa cuando las gafas no tienen configurado el suelo o están en modo sentado/estático).
func _check_floor(delta: float) -> void:
	var body := get_node_or_null("PlayerBody") as XRToolsPlayerBody
	if global_position.y < -1.5 or (body and body.global_position.y < -1.5):
		push_warning("Jugador bajo el suelo: se recoloca en el inicio")
		if body:
			body.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
		else:
			global_position = Vector3.ZERO

	if _height_warned or not XRServer.primary_interface:
		return
	# La cámara empieza en (0,0,0) hasta que llega la primera pose del visor.
	if not camera.position.is_zero_approx():
		_tracked_time += delta
	if _tracked_time > 2.0:
		_height_warned = true
		var h := camera.position.y
		print("Altura de la cabeza sobre el suelo: %.2f m" % h)
		if h < 0.7:
			show_message("La cabeza está a %.1f m del suelo.\nQuítate las gafas, ve a Ajustes > Límite de seguridad\ny elige modo de pie (escala de sala). Luego reinicia el juego." % h, 12.0)


func head_position() -> Vector3:
	return camera.global_position


func _update_hud() -> void:
	hud.text = "VIDA   %d\nOLA    %d\nBAJAS  %d\nPUNTOS %d\nRÉCORD %d" % [
		maxi(int(health), 0), Game.wave, Game.kills, Game.score, maxi(Game.best_score, Game.score)]
	hud.modulate = Color(1, 0.35, 0.3) if health < 30 else Color(0.75, 1, 0.75)


func take_damage(amount: float) -> void:
	if dead:
		return
	health -= amount
	Sfx.play("hurt", head_position())
	_do_flash()
	for c in [left, right]:
		(c as XRController3D).trigger_haptic_pulse("haptic", 0.0, 1.0, 0.25, 0.0)
	if health <= 0.0:
		_die()


## Red del reciario: frena al jugador unos segundos.
func entangle(seconds: float) -> void:
	if dead:
		return
	_entangled_until = Game.now() + seconds
	_set_move_scale(0.35)
	show_message("¡ATRAPADO EN LA RED!", 1.5)
	Sfx.play("thud", head_position(), -4.0, 1.3)
	for c in [left, right]:
		(c as XRController3D).trigger_haptic_pulse("haptic", 0.0, 0.6, 0.4, 0.0)
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if Game.now() >= _entangled_until - 0.05:
			_set_move_scale(1.0))


func is_entangled() -> bool:
	return Game.now() < _entangled_until


func _set_move_scale(s: float) -> void:
	var direct := get_node_or_null("ManoIzquierda/MovementDirect")
	if direct:
		direct.max_speed = BASE_SPEED * s
	var gorn := get_node_or_null("MovementGorn") as MovementGorn
	if gorn:
		gorn.speed_scale = s


func heal(amount: float) -> void:
	if dead:
		return
	health = minf(health + amount, max_health)


## Destello rojo suave y breve (un destello fuerte a pantalla completa marea en VR).
func _do_flash() -> void:
	flash.visible = true
	_flash_mat.albedo_color.a = 0.3
	var tw := create_tween()
	tw.tween_property(_flash_mat, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(func() -> void: flash.visible = false)


func show_message(text: String, seconds := 2.5) -> void:
	var fwd := -camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var pos := camera.global_position + fwd * 3.0
	pos.y = camera.global_position.y + 0.3
	_message.text = text
	_message.visible = true
	_message.global_position = pos
	_message.look_at(camera.global_position, Vector3.UP, true)
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if not dead:
			_message.visible = false)


func _die() -> void:
	dead = true
	Game.game_over = true
	var record := Game.submit_record()
	died.emit()
	var text := "HAS MUERTO\nPuntos: %d   Bajas: %d   Ola: %d" % [Game.score, Game.kills, Game.wave]
	text += "\n¡NUEVO RÉCORD!" if record else "\nRécord: %d" % Game.best_score
	show_message(text, 30.0)
	get_tree().create_timer(8.0).timeout.connect(func() -> void:
		get_tree().reload_current_scene())
