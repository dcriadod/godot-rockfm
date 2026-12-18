extends Node
## Prueba de humo: godot --headless --xr-mode off --path . res://tests/smoke.tscn
## Física de la bola, reglas, marcador, raqueta, menú, IA del rival (peloteo y saque) y entrenamiento.

var main: Node
var frame := 0
var _log: FileAccess
var _rival_hit := false
var _back_on_player_side := false
var _phase := ""
var _t_phase := 0.0


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)


func _w(s: String) -> void:
	if _log == null:
		_log = FileAccess.open(OS.get_environment("TEMP") + "/tenis_smoke.log", FileAccess.WRITE)
	_log.store_line(s)
	_log.flush()
	print(s)


func _check(cond: bool, msg: String) -> void:
	_w(("OK   " if cond else "FAIL ") + msg)


func _process(_delta: float) -> void:
	frame += 1
	if _now() > 45.0:
		_w("TIMEOUT " + _phase)
		get_tree().quit(1)
	if frame == 5:
		_physics_tests()
		_rules_tests()
		_score_tests()
		_racket_tests()
		_menu_tests()
		_rally_start()
	elif _phase == "rally" and (_now() - _t_phase > 7.0 or _back_on_player_side):
		_check(_rival_hit, "el rival llega a la bola y la devuelve")
		_check(_back_on_player_side, "la devolución del rival bota en tu campo")
		_serve_start()
	elif _phase == "serve" and _now() - _t_phase > 7.0:
		var m: TennisMatch = main.match_node
		_check(m.last_serve_kmh > 60.0, "el rival saca (%d km/h)" % int(m.last_serve_kmh))
		_check(m.stats.points[0] + m.stats.points[1] > 0 or m.serve_number == 2 or m.state in [TennisMatch.State.SERVE, TennisMatch.State.RALLY], "el saque del rival se juega")
		_practice_test()
	elif _phase == "practice" and _now() - _t_phase > 0.5:
		var b: TennisBall = main.ball
		_check(b.is_free() and b.physics_state().v.z > 3.0, "la máquina lanza bolas a tu campo")
		_check(main.machine.active, "modo entrenamiento activo")
		get_tree().quit()


# ====================================================================== física

func _physics_tests() -> void:
	# bote reglamentario: desde 2,54 m debe subir entre 1,35 y 1,47 m (aquí con algo de margen)
	var b := BallPhysics.new(Vector3(0, 2.54, 5), Vector3.ZERO)
	var bounced := false
	var peak := 0.0
	for i in 600:
		var ev := b.step(1.0 / 240.0)
		if ev & BallPhysics.BOUNCE:
			if bounced:
				break
			bounced = true
		if bounced:
			peak = maxf(peak, b.p.y)
	_check(peak > 1.2 and peak < 1.5, "altura de bote reglamentaria (%.2f m)" % peak)
	var d := BallPhysics.new(Vector3(0, 1, 0), Vector3(0, 0, -30))
	for i in 60:
		d.step(1.0 / 120.0)
	_check(d.v.length() < 26.0, "el aire frena la bola (%.1f m/s)" % d.v.length())
	var flat := BallPhysics.first_bounce(BallPhysics.new(Vector3(0, 1, 11), Vector3(0, 4, -22)))
	var top := BallPhysics.first_bounce(BallPhysics.new(Vector3(0, 1, 11), Vector3(0, 4, -22), Vector3(-150, 0, 0)))
	_check(not flat.is_empty() and not top.is_empty() and top.p.z > flat.p.z, "el liftado hace caer antes la bola")
	var sol := BallPhysics.solve_shot(Vector3(0, 1, -11), Vector3(2, 0, 8), 22.0, 120.0)
	var land := BallPhysics.first_bounce(BallPhysics.new(Vector3(0, 1, -11), sol.v, sol.w))
	_check(not land.is_empty() and Vector2(land.p.x - 2, land.p.z - 8).length() < 0.6, "el cálculo de tiro cae donde apunta")
	var low := BallPhysics.new(Vector3(0, 0.5, 3), Vector3(0, 0, -15))
	var hit_net := false
	for i in 120:
		if low.step(1.0 / 120.0) & BallPhysics.NET:
			hit_net = true
	_check(hit_net and low.p.z > 0.0, "una bola baja choca con la red y no pasa")
	_check(is_equal_approx(Court.net_height(0), 0.914) and Court.net_height(6.4) > 1.06, "altura de la red 0,914 / 1,07 m")


# ====================================================================== reglas

func _rules_tests() -> void:
	_check(Court.service_box_ok(Vector3(-2, 0, -3), Court.PLAYER, true), "saque deuce al cuadro correcto")
	_check(not Court.service_box_ok(Vector3(2, 0, -3), Court.PLAYER, true), "saque al cuadro equivocado es falta")
	_check(not Court.service_box_ok(Vector3(-2, 0, -7), Court.PLAYER, true), "saque largo es falta")
	_check(Court.service_box_ok(Vector3(1.5, 0, 3), Court.RIVAL, true), "saque del rival a tu cuadro deuce")
	_check(Court.in_singles(Vector3(4.14, 0, 0)) and not Court.in_singles(Vector3(4.2, 0, 0)), "la línea es buena")
	var m: TennisMatch = main.match_node
	m.start(Court.PLAYER)
	m._on_struck(Court.PLAYER, 40.0)
	_check(m.state == TennisMatch.State.SERVE, "tras golpear el saque empieza a contar")
	m._on_bounce(Vector3(2, 0, -3))
	_check(m.serve_number == 2, "primera falta: segundo saque")
	m._new_point(false)
	m._on_struck(Court.PLAYER, 30.0)
	m._on_bounce(Vector3(0, 0, 2))
	_check(m.points[1] == 1 and m.stats.double_faults[0] == 1, "doble falta: punto para el rival")
	# let
	m._new_point(true)
	m._on_struck(Court.PLAYER, 30.0)
	m._on_net(true)
	m._on_bounce(Vector3(-1, 0, -4))  # (punto 1: lado de ventaja, cuadro de ventaja del rival x>0)
	m._new_point(true)
	m._on_struck(Court.PLAYER, 30.0)
	m._on_net(true)
	m._on_bounce(Vector3(1, 0, -4))
	_check(m.points == [0, 1] and m.state == TennisMatch.State.POINT_OVER, "let: se repite el saque sin punto")
	# peloteo: saque bueno, resto y bola fuera
	m._new_point(true)
	m._on_struck(Court.PLAYER, 30.0)
	m._on_bounce(Vector3(1, 0, -4))
	_check(m.state == TennisMatch.State.RALLY, "saque dentro: empieza el peloteo")
	m._on_struck(Court.RIVAL, 20.0)
	m._on_bounce(Vector3(0, 0, 13.5))
	_check(m.points == [1, 1], "bola del rival fuera: punto tuyo")
	# doble bote = punto del que golpeó
	m._new_point(true)
	m._on_struck(Court.PLAYER, 30.0)
	m._on_bounce(Vector3(-1, 0, -4))
	m._on_bounce(Vector3(-1, 0, -8))
	_check(m.points == [2, 1] and m.stats.aces[0] == 1, "doble bote tras el saque: ace")
	# resto de volea antes del bote: punto para el que saca
	m._new_point(true)
	m._on_struck(Court.PLAYER, 30.0)
	m._on_struck(Court.RIVAL, 10.0)
	_check(m.points == [3, 1], "restar sin dejar botar: punto del que saca")


func _score_tests() -> void:
	var m: TennisMatch = main.match_node
	m.sets_to_win = 1
	m.start(Court.PLAYER)
	for i in 3:
		m._add_point(0)
	for i in 3:
		m._add_point(1)
	_check(m.points_text() == "Iguales", "40-40: iguales")
	m._add_point(0)
	_check(m.points_text() == "Ventaja Tú", "ventaja")
	m._add_point(1)
	m._add_point(1)
	m._add_point(1)
	_check(m.games == [0, 1] and m.server == Court.RIVAL, "juego para el rival y cambia el saque")
	m.games = [6, 5]
	m.points = [3, 0]
	var over := m._add_point(0)
	_check(over and m.sets[0] == 1, "7-5: set y partido a un set")
	m.start(Court.PLAYER)
	m.sets_to_win = 2
	m.games = [5, 6]
	m.points = [3, 0]
	m._add_point(0)
	_check(m.tiebreak and m.games == [6, 6], "6-6: tie-break")
	var srv := m.server
	m._add_point(1)
	_check(m.server != srv, "en el tie-break cambia el saque tras el primer punto")
	for i in 6:
		m._add_point(0)
	m._add_point(0)
	_check(not m.tiebreak and m.sets[0] == 1 and m.set_scores[0] == [7, 6], "tie-break ganado 7-6")
	m.state = TennisMatch.State.IDLE


# ===================================================================== raqueta

func _racket_tests() -> void:
	var racket: Racket = main.racket
	var hand: XRController3D = main.player.racket_hand
	_check(racket.is_held() and racket.holder == hand, "empiezas con la raqueta en la mano")
	var xf := hand.global_transform * Racket.hold_transform()
	_check(racket.global_transform.origin.is_equal_approx(xf.origin), "la raqueta queda bien puesta en la mano")
	racket.drop()
	_check(not racket.is_held(), "la raqueta se puede soltar")
	racket.recall(hand)
	_check(racket.is_held(), "el botón la devuelve a la mano")
	# golpe: raqueta con las cuerdas mirando a -Z avanzando hacia la red; bola que viene hacia ti
	var ball: TennisBall = main.ball
	var test_xf := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 1, 9))
	var head := test_xf * Racket.HEAD_CENTER
	racket.prev_xf = test_xf.translated(Vector3(0, 0, 0.25))
	racket.global_transform = test_xf
	ball.launch(head + Vector3(0, 0, -0.3), Vector3(0, 0, 15))
	ball._check_rackets(head + Vector3(0, 0, -0.3), head + Vector3(0, 0, 0.05), 1.0 / 72.0)
	_check(ball.last_hitter == Court.PLAYER and ball.physics_state().v.z < -10.0,
		"golpe con la raqueta: la bola sale hacia el rival (%.1f m/s)" % ball.physics_state().v.length())
	ball.hide_ball()
	# golpe por cercanía: la bola pasa a 30 cm de la cabeza sin cruzar las cuerdas
	var side_xf := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 1, 9))
	var head2 := side_xf * Racket.HEAD_CENTER
	racket.prev_xf = side_xf.translated(Vector3(0, 0, 0.2))
	racket.global_transform = side_xf
	var p0 := head2 + Vector3(0.0, 0.3, -0.4)
	var p1 := head2 + Vector3(0.0, 0.3, -0.05)
	ball.launch(p0, Vector3(0, 0, 14))
	ball.last_hitter = Court.RIVAL
	ball._check_rackets(p0, p1, 1.0 / 72.0)
	_check(ball.last_hitter == Court.PLAYER and ball.physics_state().v.z < -5.0, "si la bola pasa cerca de la raqueta, cuenta como golpe")
	# indicador de bote
	_check(ball._hint.visible and ball._hint.global_position.z < 0.0, "indicador de dónde va a botar")
	ball.hide_ball()
	# lanzamiento del saque: aunque la mano vaya hacia delante, la bola sube recta
	var pl = main.player
	pl.prepare_serve(true)
	var th: XRController3D = pl.toss_hand
	var hist: Array = pl._hand_hist[th]
	hist.clear()
	var now := Time.get_ticks_msec() / 1000.0
	hist.append([now - 0.1, th.global_position])
	hist.append([now, th.global_position + Vector3(0, 0.55, -0.4)])  # mano hacia arriba y adelante
	pl.toss()
	var tv := ball.physics_state().v
	_check(ball.is_free() and tv.y > 4.0 and Vector2(tv.x, tv.z).length() < 0.6, "el lanzamiento del saque sube recto (%.1f arriba, %.2f horizontal)" % [tv.y, Vector2(tv.x, tv.z).length()])
	# ayuda en el saque: la bola va al cuadro correcto
	ball.serve_box = {"deuce": true}
	ball.last_hitter = -1
	ball.phys.p = Vector3(0.8, 2.6, 12.2)
	var v_serve := ball._assist(Vector3(-1.0, -1.0, -28.0), Vector3.ZERO)
	var sb := BallPhysics.first_bounce(BallPhysics.new(Vector3(0.8, 2.6, 12.2), v_serve))
	_check(not sb.is_empty() and Court.service_box_ok(sb.p, Court.PLAYER, true), "con ayuda el saque entra en el cuadro")
	ball.serve_box = {}
	ball.hide_ball()
	pl.serving = false
	racket.attach(hand)


func _menu_tests() -> void:
	var menu: Menu3D = main.menu
	_check(menu.visible and menu._buttons.size() >= 8, "menú principal con opciones")
	var idx := Tennis.rival_index
	menu.pressed.emit("rival")
	_check(Tennis.rival_index != idx, "el menú cambia de rival")
	menu.pressed.emit("rival")
	menu.pressed.emit("rival")
	var st: Stadium = main.stadium
	_check(st.get_children().any(func(n: Node) -> bool: return n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh.instance_count > 400), "gradas con público")
	_check(st._umpire_head != null, "juez de silla")


# ================================================================ IA del rival

func _rally_start() -> void:
	_phase = "rally"
	_t_phase = _now()
	Tennis.mode = Tennis.Mode.MATCH
	var rival: Rival = main.rival
	rival.setup(Tennis.RIVALS[2], main.ball, main.player)
	rival.position = Rival.HOME
	var ball: TennisBall = main.ball
	ball.struck.connect(func(by: int, _s: float) -> void:
		if by == Court.RIVAL:
			_rival_hit = true)
	ball.bounced.connect(func(p: Vector3) -> void:
		if _rival_hit and p.z > 0.0:
			_back_on_player_side = true)
	var from := Vector3(0.5, 1.0, 11.0)
	var sol := BallPhysics.solve_shot(from, Vector3(-2.0, 0, -8.5), 20.0, 90.0)
	ball.launch(from, sol.v, sol.w)
	ball.last_hitter = Court.PLAYER
	rival.on_ball_incoming()
	_check(not rival.plan.is_empty(), "el rival calcula dónde golpear")


var _serve_frame := 0
var _practice_frame := 0


func _serve_start() -> void:
	_phase = "serve"
	_t_phase = _now()
	_serve_frame = frame
	main.playing = true
	var m: TennisMatch = main.match_node
	m.sets_to_win = 1
	m.start(Court.RIVAL)
	_check(main.rival.state == "serve_wait", "el rival se prepara para sacar")


func _practice_test() -> void:
	_phase = "practice"
	_t_phase = _now()
	_practice_frame = frame
	main.match_node.state = TennisMatch.State.IDLE
	Tennis.mode = Tennis.Mode.PRACTICE
	main._start()
	main.machine._feed()
	# turno de saque del jugador: la bola aparece en la mano libre
	main.player.prepare_serve()
	_check(main.ball.state == TennisBall.State.HELD and main.ball.holder == main.player.toss_hand, "al sacar la bola aparece en la mano libre")
	main.machine._feed()
