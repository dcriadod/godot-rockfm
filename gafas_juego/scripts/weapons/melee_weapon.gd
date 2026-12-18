class_name MeleeWeapon
extends XRToolsPickable
## Arma cuerpo a cuerpo con física. El daño depende de la velocidad de la zona de impacto,
## así que vale igual empuñada que lanzada.
## Nodos esperados: Blade (Area3D, zona que hace daño) y Guard (Area3D, zona que bloquea).

const HITBOX_LAYER := 128
const GUARD_LAYER := 256

@export var damage_per_speed := 12.0  ## daño por cada m/s de la zona de impacto
@export var min_speed := 1.8  ## por debajo de esta velocidad no hace daño
@export var max_damage := 160.0
@export var can_sever := true  ## corta miembros (filo) o no (contundente/punta)
@export var blunt := false  ## aplasta: revienta cabezas y empuja mucho
@export var knockback := 1.0
@export var respawn_time := 15.0
## A dos manos: la segunda mano apunta el arma y el golpe hace más daño.
@export var two_handed := false
@export var two_hand_bonus := 1.4
## Regalo del público: desaparece si se pierde o nadie lo usa.
@export var is_gift := false

@onready var blade: Area3D = $Blade
@onready var guard: Area3D = $Guard

var _prev := Vector3.ZERO
var _vel := Vector3.ZERO
var _cooldowns := {}  # Enemy -> segundos
var _home: Transform3D
var _controller: XRController3D
var _dropped_at := -1.0


func _ready() -> void:
	super()
	collision_mask = 1 | 4 | 16  # mundo, otros objetos y cadáveres (no la cápsula del enemigo)
	_home = global_transform
	_prev = blade.global_position
	blade.collision_layer = 0
	blade.collision_mask = HITBOX_LAYER
	blade.monitorable = false
	guard.collision_layer = GUARD_LAYER
	guard.collision_mask = 0
	guard.monitoring = false
	blade.area_entered.connect(_on_area)
	picked_up.connect(func(_p) -> void:
		_controller = get_picked_up_by_controller()
		_dropped_at = -1.0)
	dropped.connect(func(_p) -> void:
		_controller = null
		_dropped_at = Time.get_ticks_msec() / 1000.0)
	add_to_group("player_weapons")
	if two_handed:
		second_hand_grab = SecondHandGrab.SECOND
		grabbed.connect(_on_grabbed)
	if is_gift:
		_dropped_at = Time.get_ticks_msec() / 1000.0 + 20.0  # margen para que alguien lo recoja


## Segunda mano: el arma sigue a la primera mano y apunta hacia la segunda (como una lanza real).
func _on_grabbed(_p: Node3D, by: Node3D) -> void:
	if _grab_driver and _grab_driver.secondary and _grab_driver.secondary.by == by:
		var s := _grab_driver.secondary
		s.drive_position = 0.0
		s.drive_angle = 0.0
		s.drive_aim = 1.0


func is_two_hand_grip() -> bool:
	return _grab_driver != null and _grab_driver.secondary != null


func _physics_process(delta: float) -> void:
	var p := blade.global_position
	_vel = (p - _prev) / maxf(delta, 0.0001)
	_prev = p
	for k in _cooldowns.keys():
		_cooldowns[k] -= delta
		if _cooldowns[k] <= 0.0:
			_cooldowns.erase(k)
	for a in blade.get_overlapping_areas():
		_on_area(a)
	_check_respawn()


func is_held() -> bool:
	return is_picked_up()


func impact_velocity() -> Vector3:
	return _vel


func _on_area(area: Area3D) -> void:
	if not area is Hitbox:
		return
	var hb := area as Hitbox
	if not is_instance_valid(hb.enemy) or _cooldowns.has(hb.enemy):
		return
	var speed := _vel.length()
	var two := is_two_hand_grip()
	if speed < min_speed * (0.8 if two else 1.0):
		return
	_cooldowns[hb.enemy] = 0.3
	var dmg := minf(speed * damage_per_speed * (two_hand_bonus if two else 1.0), max_damage)
	var point := blade.global_position.lerp(hb.global_position, 0.5)
	hb.enemy.take_hit(hb, dmg, point, _vel.normalized(), speed * knockback, can_sever, blunt)
	if blunt:
		Sfx.play("thud", point, 0.0, 0.8)
	else:
		Sfx.play("stab", point)
	if _controller:
		_controller.trigger_haptic_pulse("haptic", 0.0, clampf(dmg / 80.0, 0.3, 1.0), 0.12, 0.0)


## Al bloquear un golpe enemigo.
func on_parry(point: Vector3) -> void:
	Sfx.play("clang", point)
	Gore.impact(point, Vector3.UP)
	if _controller:
		_controller.trigger_haptic_pulse("haptic", 0.0, 1.0, 0.2, 0.0)


func _check_respawn() -> void:
	if is_picked_up():
		return
	var lost := global_position.y < -2.0
	var abandoned := _dropped_at > 0.0 and Time.get_ticks_msec() / 1000.0 - _dropped_at > respawn_time
	if is_gift and (lost or abandoned):
		queue_free()
		return
	if lost or abandoned:
		_dropped_at = -1.0
		freeze = true
		global_transform = _home
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_prev = blade.global_position
		freeze = false
