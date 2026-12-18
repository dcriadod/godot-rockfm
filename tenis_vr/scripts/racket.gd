class_name Racket
extends Node3D
## Raqueta del jugador. Siempre se coloca bien en la mano (empuñadura fija respecto al mando),
## no se puede coger torcida. Si se cae o se lanza, el botón B/Y la devuelve a la mano.
## También se recoge acercando la mano y apretando el grip.
## Ejes locales: mango hacia +Z, cabeza hacia -Z, cuerdas en el plano YZ (normal = X).

signal recalled

const HEAD_CENTER := Vector3(0, 0, -0.44)
const HEAD_HALF := Vector2(0.125, 0.165)  ## semiejes del óvalo de cuerdas (Y, Z)
const LENGTH := 0.69

@export var owner_id := Court.PLAYER

var holder: XRController3D
var prev_xf := Transform3D()
var _vel := Vector3.ZERO
var _ang := Vector3.ZERO
var _free := false
var _on_ground := false
var _grip_was := false
var _swing_speed := 0.0


func _ready() -> void:
	add_to_group("rackets")
	add_child(RacketModel.build())
	prev_xf = global_transform


## Transformación de la empuñadura respecto al mando: mango en el puño, cabeza hacia delante
## y un poco hacia arriba; las cuerdas quedan en el plano de la palma.
static func hold_transform() -> Transform3D:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(Tennis.racket_angle))
	return Transform3D(tilt, Vector3(0, 0, 0.04))


func is_active() -> bool:
	return holder != null and visible


func is_held() -> bool:
	return holder != null


func attach(controller: XRController3D) -> void:
	holder = controller
	_free = false
	_on_ground = false
	visible = true
	global_transform = controller.global_transform * hold_transform()
	prev_xf = global_transform
	_set_hand_closed(controller, true)


## Suelta la raqueta con la velocidad de la mano (se puede lanzar).
func drop() -> void:
	if holder == null:
		return
	_set_hand_closed(holder, false)
	holder = null
	_free = true
	_on_ground = false


## Botón B/Y: la raqueta vuelve a la mano.
func recall(controller: XRController3D) -> void:
	if holder and holder != controller:
		_set_hand_closed(holder, false)
	attach(controller)
	Sfx.play("whoosh", global_position, -6.0)
	controller.trigger_haptic_pulse("haptic", 0.0, 0.5, 0.12, 0.0)
	recalled.emit()


## Cierra el puño del modelo de mano de XR Tools mientras se lleva la raqueta.
func _set_hand_closed(controller: XRController3D, closed: bool) -> void:
	for c in controller.get_children():
		if c is XRToolsHand:
			(c as XRToolsHand).force_grip_trigger(1.0 if closed else -1.0, 0.6 if closed else -1.0)


func _physics_process(delta: float) -> void:
	prev_xf = global_transform
	if holder:
		var target := holder.global_transform * hold_transform()
		_vel = (target.origin - global_transform.origin) / maxf(delta, 0.0001)
		_swing_speed = lerpf(_swing_speed, (target * HEAD_CENTER - global_transform * HEAD_CENTER).length() / maxf(delta, 0.0001), 0.5)
		global_transform = target
		return
	if _free and not _on_ground:
		# caída libre sencilla hasta quedar tumbada en el suelo
		_vel.y -= 9.81 * delta
		var p := global_position + _vel * delta
		if p.y < 0.03:
			p.y = 0.03
			_on_ground = true
			Sfx.play("bounce", p, -8.0, 0.6)
			var flat := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.FORWARD, PI / 2)
			global_transform = Transform3D(flat, p)
			return
		p.x = clampf(p.x, -Court.WALL_X, Court.WALL_X)
		p.z = clampf(p.z, -Court.WALL_Z, Court.WALL_Z)
		global_position = p
		rotate_object_local(Vector3.RIGHT, delta * 8.0)


## Recoger con el grip si la mano está cerca del mango.
func try_pickup(controller: XRController3D) -> bool:
	if holder:
		return false
	if controller.global_position.distance_to(global_position) > 0.35:
		return false
	attach(controller)
	return true


func swing_speed() -> float:
	return _swing_speed


## Cruce del plano de las cuerdas (x = 0 local) entre a y b, dentro del óvalo. Devuelve {point}.
func face_crossing(a: Vector3, b: Vector3) -> Dictionary:
	var r := Court.BALL_R + 0.04  # margen: no hace falta dar con el centro exacto
	# se acepta el contacto si la bola toca el plano (teniendo en cuenta su radio)
	var da := a.x
	var db := b.x
	if signf(da) == signf(db) and minf(absf(da), absf(db)) > r:
		return {}
	var t := 0.5
	if da != db:
		t = clampf(da / (da - db), 0.0, 1.0)
	var c := a.lerp(b, t)
	var dy := c.y - HEAD_CENTER.y
	var dz := c.z - HEAD_CENTER.z
	var e := (dy * dy) / pow(HEAD_HALF.x + r + 0.04, 2) + (dz * dz) / pow(HEAD_HALF.y + r + 0.04, 2)
	if e > 1.0:
		return {}
	return {"point": Vector3(0, c.y, c.z)}


func on_hit(ball_speed: float) -> void:
	if holder:
		holder.trigger_haptic_pulse("haptic", 0.0, clampf(ball_speed / 30.0, 0.35, 1.0), 0.08, 0.0)
