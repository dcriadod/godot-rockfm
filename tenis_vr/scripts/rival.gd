class_name Rival
extends Node3D
## Rival controlado por la IA. Se mueve como un tenista: acelera y frena con límites reales,
## hace el "split step" (saltito de preparación) cuando golpeas, predice la trayectoria con la misma
## física de la bola, elige dónde y cuándo golpearla, corre lo justo (trota si le sobra tiempo)
## y vuelve al centro después de cada golpe. Golpea de derecha o de revés, saca con lanzamiento
## real de la bola y comete errores según su nivel. Las piernas, el tronco y los brazos se animan
## por código según la velocidad y la aceleración.

signal hit_ball

const HOME := Vector3(0, 0, -12.6)
const REACH := 1.35  ## distancia máxima de la bola al cuerpo para poder golpearla
const SWING_TIME := 0.5  ## lo que dura la preparación del golpe antes del contacto

var data: Dictionary
var ball: TennisBall
var player_node: Node3D  ## para apuntar lejos del jugador
var parts := {}
var vel := Vector3.ZERO
var state := "ready"
var target := HOME
var plan := {}
var serve_target := Vector3.ZERO
var serve_second := false
var serve_deuce := true

var _visual: Node3D
var _racket: Node3D
var _hand_l: Marker3D
var _time := 0.0
var _state_t := 0.0
var _phase := 0.0
var _acc := Vector3.ZERO
var _split := 0.0
var _swing_side := "fh"
var _swing_t0 := 0.0  ## momento previsto del contacto
var _hit_done := false
var _react := ""
var _yaw := 0.0
var _rng := RandomNumberGenerator.new()


func setup(p_data: Dictionary, p_ball: TennisBall, p_player: Node3D) -> void:
	data = p_data
	ball = p_ball
	player_node = p_player
	_build(int(data.mesh))
	position = HOME
	target = HOME


# ================================================================ cuerpo

func _build(kind: int) -> void:
	for c in get_children():
		c.queue_free()
	parts.clear()
	_visual = Node3D.new()
	_visual.rotation.y = PI  # las mallas miran a -Z; el rival mira hacia el jugador (+Z)
	add_child(_visual)
	for pname in BodyParts.PARTS:
		var mesh := BodyParts.get_mesh(kind, pname)
		var pivot := Node3D.new()
		pivot.name = pname
		pivot.position = mesh.get_meta("pivot", Vector3.ZERO)
		_visual.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		pivot.add_child(mi)
		parts[pname] = {"pivot": pivot, "visual": mi, "splay": float(mesh.get_meta("splay", 0.0))}
	# raqueta en la mano derecha: mango a lo largo del antebrazo, cuerdas mirando al frente
	var grip: Vector3 = parts["arm_r"].visual.mesh.get_meta("grip", Vector3(0, -0.66, 0))
	_racket = RacketModel.build(Color(0.9, 0.9, 0.92), Color(0.1, 0.3, 0.8))
	_racket.transform = Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, -PI / 2), grip)
	(parts["arm_r"].visual as Node3D).add_child(_racket)
	_hand_l = Marker3D.new()
	_hand_l.position = Vector3(0, -0.66, -0.05)
	(parts["arm_l"].visual as Node3D).add_child(_hand_l)


func racket_head() -> Vector3:
	return _racket.global_transform * Racket.HEAD_CENTER


func left_hand() -> Node3D:
	return _hand_l


# ================================================================ órdenes

## Va a una posición (entre puntos, a sacar o a restar).
func go_to(p: Vector3) -> void:
	target = p
	plan = {}
	if state not in ["serve_toss", "serve_swing"]:
		_set_state("ready")


func is_in_position() -> bool:
	return Vector2(position.x - target.x, position.z - target.z).length() < 0.25 and vel.length() < 0.6


## El jugador ha golpeado (o la máquina ha lanzado): saltito y plan para devolverla.
func on_ball_incoming(serve_box := {}) -> void:
	_split = 0.18
	plan_return(serve_box)


## Al acabar el punto.
func react(won: bool) -> void:
	_react = "win" if won else "lose"
	_set_state("react")


func start_serve(deuce: bool, second: bool, box_target: Vector3) -> void:
	serve_deuce = deuce
	serve_second = second
	serve_target = box_target
	ball.hold(_hand_l)
	_set_state("serve_wait")


# ======================================================================= IA

## Calcula dónde y cuándo golpear. serve_box: {server, deuce} si es un saque (para dejarla pasar si va fuera).
func plan_return(serve_box := {}) -> void:
	plan = {}
	var samples := BallPhysics.predict(ball.physics_state(), 4.0, 1.0 / 120.0, 2)
	var b1 := -1
	for i in samples.size():
		if samples[i].ev & BallPhysics.BOUNCE:
			b1 = i
			break
	if b1 < 0 or (samples[b1].p as Vector3).z > 0.0:
		go_to(HOME)  # se queda en la red o no llega: no hay nada que hacer
		return
	var bp: Vector3 = samples[b1].p
	var going_out := not Court.in_singles(bp)
	if not serve_box.is_empty():
		going_out = not Court.service_box_ok(bp, serve_box.server, serve_box.deuce)
	if going_out and _rng.randf() < float(data.leave_out):
		# la deja pasar y se aparta mirándola
		target = Vector3(clampf(bp.x + (1.2 if bp.x < position.x else -1.2), -9.0, 9.0), 0, minf(bp.z - 1.0, -1.0))
		_set_state("leave")
		return
	var best := -1
	var fallback := -1
	var best_score := 1e9
	var reaction: float = data.reaction
	for i in range(b1 + 1, samples.size(), 2):
		var s: Dictionary = samples[i]
		var p: Vector3 = s.p
		if p.z > -0.6 or p.y < 0.3 or p.y > 1.7:
			continue
		var stand := _stand_point(p)
		var need := Vector2(stand.x - position.x, stand.z - position.z).length()
		var time_left: float = s.t - reaction
		if _can_reach(need, time_left):
			var score := absf(p.y - 0.95) + float(s.t) * 0.15  # altura cómoda y cuanto antes, mejor
			if score < best_score:
				best_score = score
				best = i
		elif fallback < 0 or need - _reach_dist(time_left) < 0.0:
			fallback = i
	var pick := best if best >= 0 else fallback
	if pick < 0:
		go_to(HOME)
		return
	var c: Dictionary = samples[pick]
	plan = {"contact": c.p, "t": _time + float(c.t), "side": _side_for(c.p), "desperate": best < 0}
	target = _stand_point(c.p)
	_set_state("move")


## Derecha si la bola le queda a su derecha (su derecha es -X porque mira a +Z).
func _side_for(p: Vector3) -> String:
	return "fh" if p.x <= position.x + 0.2 else "bh"


## Donde ponerse para golpear: la bola queda a un brazo y raqueta de distancia, al lado del golpe.
func _stand_point(contact: Vector3) -> Vector3:
	var side := _side_for(contact)
	var off := 0.85 if side == "fh" else -0.85
	var s := Vector3(contact.x + off, 0, contact.z - 0.3)
	s.z = clampf(s.z, -Court.WALL_Z + 0.5, -0.8)
	s.x = clampf(s.x, -Court.WALL_X + 0.4, Court.WALL_X - 0.4)
	return s


## Distancia que puede recorrer en t segundos saliendo de su velocidad actual (aceleración limitada).
func _reach_dist(t: float) -> float:
	if t <= 0.0:
		return 0.0
	var vmax: float = data.speed
	var a: float = data.accel
	var t_acc := vmax / a
	var d := 0.5 * a * t * t if t < t_acc else vmax * (t - t_acc * 0.5)
	return d + 0.35  # estirada final


func _can_reach(d: float, t: float) -> bool:
	return _reach_dist(t) >= d


func _physics_process(delta: float) -> void:
	_time += delta
	_state_t += delta
	_split = maxf(_split - delta, 0.0)
	match state:
		"move":
			if plan.is_empty():
				_set_state("ready")
			elif _time >= float(plan.t) - SWING_TIME:
				_swing_side = plan.side
				_swing_t0 = plan.t
				_hit_done = false
				_set_state("swing")
		"swing":
			if not _hit_done and _time >= _swing_t0 - 0.03:
				_try_hit()
			if _time > _swing_t0 + 0.35:
				go_to(_recover_point())
		"leave":
			if _state_t > 1.8:
				go_to(HOME)
		"react":
			if _state_t > 1.6:
				_set_state("ready")
		"serve_wait":
			# pausa antes de sacar, como un tenista de verdad
			if _state_t > 1.2 and is_in_position():
				ball.launch(_hand_l.global_position, Vector3(0, 7.0, 0.35))
				_set_state("serve_toss")
		"serve_toss":
			# golpea cuando la bola cae a la altura de la raqueta estirada
			if ball.is_free() and ball.physics_state().v.y < 0.0 and ball.global_position.y < 3.0:
				_serve_hit()
				_set_state("serve_swing")
			elif _state_t > 2.5:
				ball.hold(_hand_l)  # mal lanzamiento: la recoge y vuelve a lanzar
				_set_state("serve_wait")
		"serve_swing":
			if _state_t > 0.5:
				go_to(_recover_point())
	_move(delta)
	_animate(delta)


func _set_state(s: String) -> void:
	state = s
	_state_t = 0.0


func _recover_point() -> Vector3:
	# vuelve detrás de la línea de fondo, un poco hacia el lado donde ha mandado la bola
	return Vector3(clampf(ball.global_position.x * 0.2, -1.5, 1.5), 0, HOME.z)


## Movimiento con aceleración limitada: trota si tiene tiempo y esprinta si no.
func _move(delta: float) -> void:
	if state in ["serve_toss", "serve_swing"]:
		vel = vel.move_toward(Vector3.ZERO, float(data.accel) * delta)
	var to := Vector3(target.x - position.x, 0, target.z - position.z)
	var d := to.length()
	var vmax: float = data.speed
	var a: float = data.accel
	var want := Vector3.ZERO
	if d > 0.05 and _split <= 0.0 and state not in ["serve_toss", "serve_swing"]:
		var speed := minf(vmax, sqrt(2.0 * a * 0.8 * d))  # frena a tiempo para llegar parado
		if state == "move" and not plan.is_empty():
			var remaining := float(plan.t) - _time - 0.15
			if remaining > 0.1:
				speed = minf(speed, maxf(d / remaining * 1.25, 1.2))
		elif state in ["ready", "react"]:
			speed = minf(speed, 3.0)  # entre puntos camina o trota
		want = to / d * speed
	var prev := vel
	vel = vel.move_toward(want, a * delta)
	_acc = (vel - prev) / maxf(delta, 0.0001)
	position += vel * delta
	position.x = clampf(position.x, -Court.WALL_X + 0.4, Court.WALL_X - 0.4)
	position.z = clampf(position.z, -Court.WALL_Z + 0.4, -0.7)
	position.y = 0.0


# ===================================================================== golpes

func _try_hit() -> void:
	if not ball.is_free() or ball.last_hitter == Court.RIVAL:
		_hit_done = true
		return
	var bp := ball.global_position
	var flat := Vector2(bp.x - position.x, bp.z - position.z).length()
	if bp.y > 2.3 or flat > REACH:
		if _time > _swing_t0 + 0.1:
			_hit_done = true  # no llega: falla
		return
	_hit_done = true
	var stretch := clampf((flat - 0.7) / (REACH - 0.7), 0.0, 1.0)
	var low := clampf((0.55 - bp.y) / 0.3, 0.0, 1.0)
	var power := _rng.randf_range(data.power.x, data.power.y) * Tennis.speed_factor() * (1.0 - 0.3 * stretch) * (1.0 - 0.15 * low)
	var tgt := _choose_target()
	var aim_err: float = data.aim_error * (1.0 + stretch)
	tgt.x += _rng.randfn(0.0, aim_err)
	tgt.z += _rng.randfn(0.0, aim_err * 0.7)
	var topspin := _rng.randf_range(70.0, 190.0)
	if _swing_side == "bh" and stretch > 0.5:
		topspin = -_rng.randf_range(40.0, 90.0)  # cortado defensivo
		power *= 0.85
	var mistake := _rng.randf() < float(data.mistakes) * (1.0 + 2.0 * stretch + low)
	var into_net := false
	if mistake:
		match _rng.randi() % 3:
			0: tgt.z = _rng.randf_range(12.6, 14.5)  # larga
			1: tgt.x = signf(tgt.x if tgt.x != 0.0 else 1.0) * _rng.randf_range(4.5, 5.6)  # ancha
			_: into_net = true
	var sol := BallPhysics.solve_shot(bp, tgt, power, topspin)
	var v: Vector3 = sol.v
	if into_net:
		v.y -= _rng.randf_range(2.5, 4.0)
	ball.strike(v, sol.w, Court.RIVAL)
	hit_ball.emit()


## Apunta lejos del jugador casi siempre, profundo.
func _choose_target() -> Vector3:
	var px := player_node.global_position.x if player_node else 0.0
	var x := 0.0
	if _rng.randf() < 0.65:
		x = -signf(px if absf(px) > 0.3 else _rng.randf_range(-1, 1)) * _rng.randf_range(1.6, 3.3)
	else:
		x = _rng.randf_range(-2.8, 2.8)
	var z := _rng.randf_range(7.5, 10.6)
	return Vector3(x, 0, z)


func _serve_hit() -> void:
	var bp := ball.global_position
	var speed: float = data.serve.y if serve_second else data.serve.x
	speed *= _rng.randf_range(0.92, 1.04) * lerpf(1.0, Tennis.speed_factor(), 0.85)
	var topspin := _rng.randf_range(160.0, 240.0) if serve_second else _rng.randf_range(70.0, 130.0)
	var tgt := serve_target
	# al cuerpo, abierto o a la T
	tgt.x += _rng.randf_range(-1.3, 1.3)
	tgt.z += _rng.randf_range(0.3, 2.3) * signf(tgt.z)
	tgt.x = clampf(tgt.x, -Court.SINGLES_HALF + 0.25, Court.SINGLES_HALF - 0.25)
	tgt.z = clampf(absf(tgt.z), 2.5, Court.SERVICE - 0.25) * signf(tgt.z)
	var fault_p: float = float(data.mistakes) * (0.8 if serve_second else 2.6)
	var into_net := false
	if _rng.randf() < fault_p:
		if _rng.randf() < 0.5:
			tgt.z += signf(tgt.z) * _rng.randf_range(0.6, 1.8)  # larga
		else:
			into_net = true
	var sol := BallPhysics.solve_shot(bp, tgt, speed, topspin)
	var v: Vector3 = sol.v
	if into_net:
		v.y -= _rng.randf_range(1.5, 3.0)
	ball.strike(v, sol.w, Court.RIVAL)
	hit_ball.emit()


# ================================================================== animación

func _animate(delta: float) -> void:
	var fwd := Vector3(0, 0, 1)  # mira a la red (+Z)
	var right := Vector3(-1, 0, 0)
	var speed := vel.length()
	var f_comp := vel.dot(fwd)
	var l_comp := vel.dot(right)
	# zancada: ~1,4 m por ciclo corriendo
	_phase += TAU * maxf(speed, 0.0) / 1.4 * delta
	var run := clampf(absf(f_comp) / 4.0, 0.0, 1.0)
	var shuffle := clampf(absf(l_comp) / 3.0, 0.0, 1.0)
	var sw := sin(_phase)
	var legs := {
		"leg_l": Vector3(sw * 0.7 * run, 0, -absf(sw) * 0.35 * shuffle - 0.05),
		"leg_r": Vector3(-sw * 0.7 * run, 0, absf(sw) * 0.35 * shuffle + 0.05),
	}
	var crouch := 0.06 if state in ["ready", "move", "leave"] else 0.02
	var bob := absf(sw) * 0.05 * maxf(run, shuffle)
	if _split > 0.0:
		bob = sin(_split / 0.18 * PI) * 0.09  # saltito de preparación
	var arm_l := Vector3(0.35 - sw * 0.5 * run, 0, parts["arm_l"].splay - 0.1)
	var arm_r := Vector3(0.7, 0, parts["arm_r"].splay + 0.1)  # raqueta delante, preparada
	var yaw := 0.0
	var head := Vector3.ZERO
	match state:
		"swing":
			var k := clampf((_time - (_swing_t0 - SWING_TIME)) / (SWING_TIME + 0.35), 0.0, 1.0)
			var at := SWING_TIME / (SWING_TIME + 0.35)  # momento del contacto en la animación
			var back := at * 0.65  # fin de la preparación (raqueta atrás)
			if _swing_side == "fh":
				yaw = _keys(k, [0.0, 0.0, back, 1.0, at, -0.4, 1.0, -1.0])
				arm_r = Vector3(_keys(k, [0.0, 0.7, back, 0.3, at, 1.1, 1.0, 2.2]), 0,
					_keys(k, [0.0, 0.1, back, -1.2, at, -0.8, 1.0, 0.6]))
			else:
				yaw = _keys(k, [0.0, 0.0, back, -1.0, at, 0.3, 1.0, 0.9])
				arm_r = Vector3(_keys(k, [0.0, 0.7, back, 0.6, at, 1.0, 1.0, 1.9]), 0,
					_keys(k, [0.0, 0.1, back, 1.0, at, -0.4, 1.0, -1.3]))
			arm_l = Vector3(0.9, 0, -0.6 if _swing_side == "fh" else 0.2)
		"serve_wait":
			arm_l = Vector3(0.6, 0, parts["arm_l"].splay - 0.3)
			yaw = 0.5
		"serve_toss":
			var k := clampf(_state_t / 0.5, 0.0, 1.0)
			arm_l = Vector3(lerpf(0.6, 3.0, k), 0, parts["arm_l"].splay - 0.2)  # brazo del lanzamiento arriba
			arm_r = Vector3(lerpf(0.7, 2.6, k), 0, lerpf(0.1, -1.2, k))  # posición de trofeo
			yaw = lerpf(0.5, 0.9, k)
		"serve_swing":
			var k := clampf(_state_t / 0.35, 0.0, 1.0)
			arm_r = Vector3(lerpf(3.4, 0.4, k), 0, lerpf(-0.6, 0.6, k))
			arm_l = Vector3(lerpf(3.0, 0.8, k), 0, -0.4)
			yaw = lerpf(0.9, -0.6, k)
		"react":
			if _react == "win":
				arm_l = Vector3(1.4 + sin(_state_t * 14.0) * 0.15, 0, -0.9)  # puño cerrado
			else:
				head = Vector3(0.45, 0, 0)  # cabeza gacha
				arm_r = Vector3(0.2, 0, parts["arm_r"].splay)
	# la cabeza sigue a la bola
	if ball and ball.visible and state != "react":
		var to_ball := ball.global_position - (global_position + Vector3.UP * 1.6)
		var local := _visual.global_basis.inverse() * to_ball
		head = Vector3(clampf(atan2(-local.y, Vector2(local.x, local.z).length()) * 0.6, -0.5, 0.5),
			clampf(atan2(-local.x, -local.z), -1.1, 1.1) - yaw, 0)
	_yaw = lerpf(_yaw, yaw, minf(delta * 14.0, 1.0))
	_visual.rotation.y = PI + _yaw
	# inclinación por la aceleración (se echa hacia delante al arrancar y atrás al frenar)
	var a_f := clampf(_acc.dot(fwd) * 0.025, -0.25, 0.25)
	var a_l := clampf(_acc.dot(right) * 0.025, -0.2, 0.2)
	_visual.rotation.x = lerpf(_visual.rotation.x, -a_f - crouch, 0.2)
	_visual.rotation.z = lerpf(_visual.rotation.z, a_l, 0.2)
	_visual.position.y = lerpf(_visual.position.y, -crouch * 0.8 + bob, 0.4)
	_pose("leg_l", legs.leg_l, delta)
	_pose("leg_r", legs.leg_r, delta)
	_pose("arm_l", arm_l, delta)
	_pose("arm_r", arm_r, delta, 22.0)
	_pose("head", head, delta)


func _pose(pname: String, rot: Vector3, delta: float, rate := 12.0) -> void:
	var piv: Node3D = parts[pname].pivot
	piv.rotation = piv.rotation.lerp(rot, minf(delta * rate, 1.0))


## Interpola una curva [t0, v0, t1, v1, ...] (t creciente) en el instante k.
static func _keys(k: float, kv: Array) -> float:
	for i in range(0, kv.size() - 2, 2):
		var t0: float = kv[i]
		var t1: float = kv[i + 2]
		if k <= t1:
			var u := clampf((k - t0) / maxf(t1 - t0, 0.0001), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			return lerpf(kv[i + 1], kv[i + 3], u)
	return kv[kv.size() - 1]
