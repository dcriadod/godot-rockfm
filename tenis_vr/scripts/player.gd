extends XROrigin3D
## Jugador: raqueta en la mano buena, bola del saque en la otra, movimiento con el joystick
## izquierdo (adelante, atrás y de lado), giro con el derecho y colocación automática entre puntos.
## Botones:
##  - B / Y: la raqueta vuelve a la mano (por si se cae o la lanzas).
##  - Grip dos veces seguidas: soltar la raqueta. Grip cerca de la raqueta en el suelo: recogerla.
##  - Gatillo de la mano libre al sacar: soltar la bola (lanzamiento) y golpearla con la raqueta.
##  - Menú: pausa.

signal pause_pressed
signal serve_practice_requested

const BALL_IN_HAND := Vector3(0, -0.01, -0.09)
const TOSS_ASSIST_SPEED := 5.0  ## m/s hacia arriba si el lanzamiento se queda corto (con ayuda)
const TOSS_MIN_SPEED := 3.5
const TOSS_MAX_SPEED := 7.0

@onready var camera: XRCamera3D = $XRCamera3D
@onready var left: XRController3D = $ManoIzquierda
@onready var right: XRController3D = $ManoDerecha
@onready var hud: Label3D = $ManoIzquierda/Hud
@onready var body: XRToolsPlayerBody = $PlayerBody
@onready var fade: MeshInstance3D = $XRCamera3D/Fade

var racket: Racket
var ball: TennisBall
var match_node: TennisMatch
var racket_hand: XRController3D
var toss_hand: XRController3D
var serving := false

var _hand_hist := {}  # controlador -> Array de [t, posición]
var _last_grip := {}
var _grip_down := {}
var _message: Label3D


func _ready() -> void:
	add_to_group("player")
	for c in [left, right]:
		c.button_pressed.connect(_on_button.bind(c))
		_hand_hist[c] = []
	_message = Label3D.new()
	_message.font_size = 96
	_message.pixel_size = 0.004
	_message.outline_size = 22
	_message.no_depth_test = true
	_message.modulate = Color(1, 0.95, 0.6)
	_message.visible = false
	add_child(_message)
	apply_settings()


func setup(p_racket: Racket, p_ball: TennisBall, p_match: TennisMatch) -> void:
	racket = p_racket
	ball = p_ball
	match_node = p_match
	racket.attach(racket_hand)


## Mano de la raqueta (diestro/zurdo) y tipo de giro.
func apply_settings() -> void:
	racket_hand = left if Tennis.left_handed else right
	toss_hand = right if Tennis.left_handed else left
	# el HUD va en la muñeca de la mano libre
	if hud.get_parent() != toss_hand:
		hud.reparent(toss_hand, false)
	var turn := right.get_node_or_null("MovementTurn")
	if turn:
		turn.turn_mode = 2 if Tennis.smooth_turn else 1
	if racket and racket.holder != racket_hand:
		racket.attach(racket_hand)


func head_position() -> Vector3:
	return camera.global_position


func _physics_process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for c in [left, right]:
		var h: Array = _hand_hist[c]
		h.append([t, (c as XRController3D).global_position])
		while h.size() > 6:
			h.pop_front()
		# grip: doble pulsación suelta la raqueta; cerca de una raqueta suelta, la recoge
		var g := (c as XRController3D).get_float("grip") > 0.7
		if g and not _grip_down.get(c, false):
			_on_grip(c, t)
		_grip_down[c] = g


func hand_velocity(c: XRController3D) -> Vector3:
	var h: Array = _hand_hist[c]
	if h.size() < 2:
		return Vector3.ZERO
	var a: Array = h[0]
	var b: Array = h[h.size() - 1]
	return (b[1] - a[1]) / maxf(b[0] - a[0], 0.001)


func _on_grip(c: XRController3D, t: float) -> void:
	if racket == null:
		return
	if not racket.is_held():
		if racket.try_pickup(c):
			racket_hand = c
		return
	if racket.holder == c:
		if t - float(_last_grip.get(c, -10.0)) < 0.45:
			racket.drop()
			racket._vel = hand_velocity(c)
		_last_grip[c] = t


func _on_button(button: String, c: XRController3D) -> void:
	match button:
		"by_button":
			if racket:
				racket.recall(racket_hand)
		"trigger_click":
			if c == toss_hand:
				if serving:
					toss()
				else:
					serve_practice_requested.emit()
		"menu_button":
			pause_pressed.emit()


# ===================================================================== saque

## Es tu saque: la bola aparece en la mano libre.
func prepare_serve(deuce := true) -> void:
	serving = true
	if ball:
		ball.hold(toss_hand, BALL_IN_HAND)
		ball.serve_box = {"deuce": deuce}


## Suelta la bola con la velocidad de la mano. Con ayuda, el lanzamiento sube siempre lo justo.
func toss() -> void:
	if not serving or ball == null or ball.state != TennisBall.State.HELD or ball.holder != toss_hand:
		return
	# el lanzamiento sale siempre recto hacia arriba, aunque la mano vaya hacia delante:
	# solo cuenta la fuerza vertical, entre un lanzamiento corto y uno alto
	var up := hand_velocity(toss_hand).y
	var vy := clampf(up, TOSS_MIN_SPEED, TOSS_MAX_SPEED)
	if Tennis.aim_assist:
		vy = maxf(vy, TOSS_ASSIST_SPEED)
	var from := toss_hand.global_transform * BALL_IN_HAND
	# la bola sube por delante de la cabeza (unos 30 cm), donde la raqueta la alcanza
	var head := camera.global_position
	var fwd := -camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var over := head + fwd * 0.3
	var t_up := vy / 9.81
	var drift := Vector3(over.x - from.x, 0, over.z - from.z) / maxf(t_up * 2.0, 0.3)
	ball.launch(from, Vector3(0, vy, 0) + drift.limit_length(0.5))
	serving = false
	if match_node:
		match_node.on_toss()


# ================================================================ colocación

## Coloca al jugador en un punto de la pista mirando a la red (con fundido a negro).
func place_at(spot: Vector3, with_fade := true) -> void:
	if with_fade and is_inside_tree():
		await _fade_to(1.0, 0.2)
	# el cuerpo de XR Tools va bajo la cabeza: al moverlo se mueve el origen con él
	body.teleport(Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.0, spot.z)))
	if with_fade and is_inside_tree():
		await _fade_to(0.0, 0.25)


func _fade_to(alpha: float, seconds: float) -> void:
	var m := fade.material_override as StandardMaterial3D
	fade.visible = true
	var tw := create_tween()
	tw.tween_property(m, "albedo_color:a", alpha, seconds)
	await tw.finished
	fade.visible = alpha > 0.01


func show_message(text: String, seconds := 2.0, color := Color(1, 0.95, 0.6)) -> void:
	var fwd := -camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	_message.text = text
	_message.modulate = color
	_message.visible = true
	_message.global_position = camera.global_position + fwd * 3.0 + Vector3.UP * 0.5
	_message.look_at(camera.global_position, Vector3.UP, true)
	var shown := text
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if _message.text == shown:
			_message.visible = false)


func set_hud(text: String) -> void:
	hud.text = text
