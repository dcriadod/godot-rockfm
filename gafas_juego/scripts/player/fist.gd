class_name Fist
extends Area3D
## Puño del jugador: va en cada mando.
## - Con la mano vacía, golpear rápido a un enemigo es un puñetazo (daño según la velocidad).
## - Apretar el grip con la mano vacía sobre un enemigo vivo lo agarra: se le puede arrastrar,
##   levantar y lanzar al soltar. Los cadáveres y los miembros cortados se cogen con XR Tools.

const HITBOX_LAYER := 128

@export var damage_per_speed := 9.0  ## daño por cada m/s del puño
@export var min_speed := 2.0  ## por debajo no hay puñetazo
@export var max_damage := 45.0  ## un puñetazo no revienta cabezas (la maza sí)

var controller: XRController3D
var pickup: XRToolsFunctionPickup
var held: Enemy  ## enemigo agarrado con esta mano

var _prev := Vector3.ZERO
var _vel := Vector3.ZERO
var _vel_avg := Vector3.ZERO
var _cooldowns := {}  # Enemy -> segundos
var _grip_down := false
var _grab_wait := 0  # fotogramas de espera para dejar que XR Tools coja antes un objeto


func _ready() -> void:
	add_to_group("player_fists")
	controller = get_parent() as XRController3D
	pickup = XRToolsFunctionPickup.find_instance(self)
	collision_layer = 0
	collision_mask = HITBOX_LAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.07
	cs.shape = sphere
	add_child(cs)
	_prev = global_position


func _physics_process(delta: float) -> void:
	var p := global_position
	_vel = (p - _prev) / maxf(delta, 0.0001)
	_vel_avg = _vel_avg.lerp(_vel, 0.35)  # velocidad suavizada para lanzar
	_prev = p
	for k in _cooldowns.keys():
		_cooldowns[k] -= delta
		if _cooldowns[k] <= 0.0:
			_cooldowns.erase(k)
	if held and (not is_instance_valid(held) or not held.is_grabbed_by(self)):
		held = null  # se ha soltado solo o ha muerto
	if held:
		_check_tear()
	_update_grip()
	if is_empty():
		for a in get_overlapping_areas():
			if a is Hitbox:
				punch(a as Hitbox, _vel)


func speed() -> float:
	return _vel.length()


## Tirón fuerte con un brazo, una pierna o la cabeza agarrados: se arranca y se queda en la mano.
func _check_tear() -> void:
	var part := held.grabbed_part()
	if not part in Enemy.TEARABLE:
		return
	if _vel_avg.length() < held.tear_speed() or held.grab_lag() < 0.2:
		return
	tear()


func tear() -> XRToolsPickable:
	var e := held
	var part := e.grabbed_part()
	held = null
	var gib := e.tear_part(part, _vel_avg.normalized() if _vel_avg.length() > 0.1 else Vector3.UP)
	_haptic(1.0, 0.3)
	if gib and pickup:
		gib.global_position = global_position
		pickup._pick_up_object(gib)
	return gib


## La mano no lleva nada (ni arma ni enemigo).
func is_empty() -> bool:
	return held == null and not (pickup and is_instance_valid(pickup.picked_up_object))


func punch(hb: Hitbox, vel: Vector3) -> void:
	if not is_instance_valid(hb.enemy) or _cooldowns.has(hb.enemy):
		return
	var speed := vel.length()
	if speed < min_speed:
		return
	_cooldowns[hb.enemy] = 0.35
	var dmg := minf(speed * damage_per_speed, max_damage)
	var point := global_position.lerp(hb.global_position, 0.5)
	hb.enemy.take_hit(hb, dmg, point, vel.normalized(), speed * 1.2, false, true)
	Sfx.play("thud", point, 0.0, randf_range(0.9, 1.15))
	_haptic(clampf(dmg / 40.0, 0.3, 1.0), 0.1)


func _update_grip() -> void:
	if controller == null:
		return
	var pressed := controller.get_float("grip") > 0.6 if _grip_down else controller.get_float("grip") > 0.7
	if pressed and not _grip_down:
		_grab_wait = 2
	elif not pressed and _grip_down:
		release()
	_grip_down = pressed
	if _grab_wait > 0:
		_grab_wait -= 1
		if _grab_wait == 0 and _grip_down and is_empty():
			try_grab()


## Agarra al enemigo vivo que toque el puño. Devuelve true si lo ha agarrado.
func try_grab() -> bool:
	var best: Hitbox = null
	for a in get_overlapping_areas():
		var hb := a as Hitbox
		if hb and is_instance_valid(hb.enemy) and hb.enemy.alive and not hb.enemy.is_grabbed():
			if best == null or hb.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
				best = hb
	if best and best.enemy.grab_by(self, best.part_name):
		held = best.enemy
		_haptic(0.6, 0.15)
		return true
	return false


## Suelta al enemigo agarrado y lo lanza con la velocidad de la mano.
func release() -> void:
	if held and is_instance_valid(held):
		held.release_grab(self, _vel_avg)
		if _vel_avg.length() > 3.0:
			_haptic(0.5, 0.1)
	held = null


func _haptic(amount: float, seconds: float) -> void:
	if controller:
		controller.trigger_haptic_pulse("haptic", 0.0, amount, seconds, 0.0)
