class_name MovementGorn
extends XRToolsMovementProvider
## Movimiento "agarrar el aire y tirar", como en GORN: mantén A o X, estira el brazo y tira
## hacia ti; el cuerpo avanza en sentido contrario a la mano. Al soltar se sigue deslizando un
## poco (inercia) y se frena suave. Se puede tirar con las dos manos a la vez, como al nadar.
## El joystick izquierdo sigue funcionando.

@export var order := 12  ## después del joystick
@export var action := "ax_button"
@export var gain := 1.5  ## cuánto avanza el cuerpo por cada metro que se mueve la mano
@export var max_speed := 5.0
@export var glide_drag := 3.0  ## frenado al soltar (m/s por segundo)

## Multiplicador externo (la red del reciario lo baja).
var speed_scale := 1.0

var _left: XRController3D
var _right: XRController3D
var _prev := {}
var _held := {}
var _momentum := Vector3.ZERO


func _init() -> void:
	add_to_group("movement_providers")


func _ready() -> void:
	super()
	var origin := get_parent() as XROrigin3D
	if origin:
		_left = origin.get_node_or_null("ManoIzquierda") as XRController3D
		_right = origin.get_node_or_null("ManoDerecha") as XRController3D


func physics_movement(delta: float, player_body: XRToolsPlayerBody, disabled: bool) -> void:
	if disabled or not enabled or delta <= 0.0:
		_momentum = Vector3.ZERO
		return
	var origin := player_body.origin_node
	var pull := Vector3.ZERO
	var hands := 0
	for c in [_left, _right]:
		if c == null:
			continue
		var pressed: bool = c.get_is_active() and c.is_button_pressed(action)
		var p: Vector3 = c.position  # relativa al origen: solo cuenta el movimiento de la mano
		if pressed and _held.get(c, false):
			pull -= origin.global_basis * (p - _prev[c]) / delta
			hands += 1
		_held[c] = pressed
		_prev[c] = p
	if hands > 0:
		pull = pull / hands * gain * speed_scale
		pull.y = 0.0
		pull = pull.limit_length(max_speed * speed_scale)
		_momentum = _momentum.lerp(pull, 0.45)  # suavizado: sin tirones
	else:
		_momentum = _momentum.move_toward(Vector3.ZERO, glide_drag * delta)
	if _momentum.length() > 0.05:
		player_body.velocity.x = _momentum.x
		player_body.velocity.z = _momentum.z


func is_moving() -> bool:
	return _momentum.length() > 0.05
