class_name TennisMatch
extends Node
## Reglas del tenis y marcador: saque (dos oportunidades, let, falta, doble falta), bote
## dentro/fuera, doble bote, red, volea del resto (no vale), puntos 15-30-40, iguales y ventaja,
## juegos, sets con tie-break a 7 y partido a uno o tres sets. Cambia el saque cada juego y el lado
## (deuce/ventaja) cada punto. Lleva estadísticas: aces, dobles faltas, golpes ganadores, errores,
## saque más rápido y peloteo más largo.

signal score_changed
signal call(text: String, kind: String)  ## anuncio del juez: kind = "out", "fault", "let", "point", "game", "set", "match"
signal point_finished(winner: int, reason: String)
signal match_finished(winner: int)
signal serve_ready(server: int, deuce: bool, second: bool)
signal ball_incoming_rival(serve_box: Dictionary)

enum State { IDLE, PRE_SERVE, SERVE, RALLY, POINT_OVER, MATCH_OVER }

const NAMES := ["Tú", "Rival"]
const POINT_WORDS := ["0", "15", "30", "40"]

var state := State.IDLE
var ball: TennisBall
var sets_to_win := 1
var names := ["Tú", "Rival"]

var server := Court.PLAYER
var serve_number := 1
var points := [0, 0]
var games := [0, 0]
var sets := [0, 0]
var set_scores: Array = []  ## [[6, 4], ...]
var tiebreak := false
var _tb_first_server := 0

var last_hitter := -1
var bounces := 0  ## botes desde el último golpe
var _let := false
var _tossed := false
var _rally := 0
var stats := {
	"aces": [0, 0], "double_faults": [0, 0], "winners": [0, 0], "errors": [0, 0],
	"points": [0, 0], "fastest_serve": [0.0, 0.0], "longest_rally": 0,
}
var last_serve_kmh := 0.0
var _serve_speed := 0.0


func setup(p_ball: TennisBall, p_sets_to_win: int, rival_name: String) -> void:
	ball = p_ball
	sets_to_win = p_sets_to_win
	names = ["Tú", rival_name]
	ball.bounced.connect(_on_bounce)
	ball.net_touched.connect(_on_net)
	ball.wall_hit.connect(_on_wall)
	ball.struck.connect(_on_struck)


func setup_names(p_sets_to_win: int, rival_name: String) -> void:
	sets_to_win = p_sets_to_win
	names = ["Tú", rival_name]


func start(first_server := -1) -> void:
	points = [0, 0]
	games = [0, 0]
	sets = [0, 0]
	set_scores = []
	tiebreak = false
	server = first_server if first_server >= 0 else randi() % 2
	for k in stats.keys():
		if stats[k] is Array:
			stats[k] = [0, 0] if stats[k][0] is int else [0.0, 0.0]
	stats.longest_rally = 0
	_new_point(true)


# ==================================================================== estado

func is_deuce_side() -> bool:
	var total: int = points[0] + points[1]
	return total % 2 == 0


func receiver() -> int:
	return 1 - server


func _new_point(first_serve: bool) -> void:
	if first_serve:
		serve_number = 1
	last_hitter = -1
	bounces = 0
	_let = false
	_tossed = false
	_rally = 0
	state = State.PRE_SERVE
	score_changed.emit()
	serve_ready.emit(server, is_deuce_side(), serve_number == 2)


## El que saca ha lanzado la bola al aire (si cae sin golpearla, se repite sin falta).
func on_toss() -> void:
	if state == State.PRE_SERVE:
		_tossed = true


# ==================================================================== eventos

func _on_struck(by: int, speed: float) -> void:
	match state:
		State.PRE_SERVE:
			if by == server:
				state = State.SERVE
				last_hitter = by
				bounces = 0
				_serve_speed = speed
				last_serve_kmh = speed * 3.6
				stats.fastest_serve[by] = maxf(stats.fastest_serve[by], last_serve_kmh)
				score_changed.emit()
				if by == Court.PLAYER:
					ball_incoming_rival.emit({"server": server, "deuce": is_deuce_side()})
		State.SERVE:
			if by == receiver():
				# el resto se golpea antes de que bote: punto para el que saca
				_point(server, "¡Tiene que botar!", "point")
		State.RALLY:
			if by == last_hitter and bounces == 0:
				return  # golpes seguidos del mismo jugador sin cruzar (rebote en la raqueta)
			if by == last_hitter:
				_point(1 - by, "Doble golpe", "point")
				return
			last_hitter = by
			bounces = 0
			_rally += 1
			if by == Court.PLAYER:
				ball_incoming_rival.emit({})


func _on_net(cord: bool) -> void:
	if state == State.SERVE and cord:
		_let = true  # si entra en el cuadro, se repite


func _on_bounce(p: Vector3) -> void:
	var side := Court.side_of(p)
	match state:
		State.PRE_SERVE:
			if _tossed:
				# el lanzamiento ha caído sin golpe: se repite
				_tossed = false
				call.emit("Repite el lanzamiento", "let")
				_restart_serve()
		State.SERVE:
			if Court.service_box_ok(p, server, is_deuce_side()):
				if _let:
					call.emit("¡Let! Se repite", "let")
					_restart_serve()
					return
				state = State.RALLY
				bounces = 1
				_rally = 1
			else:
				_fault(p)
		State.RALLY:
			if side == last_hitter:
				# bota en su propio campo: no ha pasado la red
				stats.errors[last_hitter] += 1
				_point(1 - last_hitter, "Red", "point")
				return
			bounces += 1
			if bounces == 1 and not Court.in_singles(p):
				stats.errors[last_hitter] += 1
				_point(1 - last_hitter, "¡Fuera!", "out", p)
			elif bounces >= 2:
				stats.winners[last_hitter] += 1
				if _rally <= 1 and last_hitter == server:
					stats.aces[server] += 1
					_point(last_hitter, "¡Ace!", "point")
				else:
					_point(last_hitter, "Punto", "point")


func _on_wall(_p: Vector3) -> void:
	match state:
		State.SERVE:
			_fault(_p)
		State.RALLY:
			if bounces == 0:
				stats.errors[last_hitter] += 1
				_point(1 - last_hitter, "¡Fuera!", "out")
			else:
				stats.winners[last_hitter] += 1
				_point(last_hitter, "Punto", "point")


## Comprobación periódica: bola parada o perdida.
func _physics_process(_delta: float) -> void:
	if ball == null or not ball.is_free():
		return
	if state in [State.SERVE, State.RALLY] and ball.physics_state().is_rolling():
		if state == State.SERVE:
			_fault(ball.global_position)
		elif bounces == 0 or Court.side_of(ball.global_position) == last_hitter:
			_point(1 - last_hitter, "Red", "point")
		else:
			_point(last_hitter, "Punto", "point")
	elif state == State.PRE_SERVE and _tossed and ball.physics_state().is_rolling():
		_tossed = false
		_restart_serve()


func _fault(p := Vector3.ZERO) -> void:
	if state != State.SERVE:
		return
	if serve_number == 1:
		serve_number = 2
		state = State.POINT_OVER
		call.emit("Falta", "fault")
		_mark(p)
		get_tree().create_timer(1.6).timeout.connect(func() -> void:
			if state == State.POINT_OVER:
				_new_point(false))
	else:
		stats.double_faults[server] += 1
		_point(receiver(), "Doble falta", "fault", p)


func _restart_serve() -> void:
	state = State.POINT_OVER
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if state == State.POINT_OVER:
			_new_point(serve_number == 1))


var last_mark := Vector3.INF


func _mark(p: Vector3) -> void:
	last_mark = p


# ================================================================== marcador

func _point(winner: int, reason: String, kind: String, mark := Vector3.INF) -> void:
	if state in [State.POINT_OVER, State.MATCH_OVER, State.IDLE]:
		return
	state = State.POINT_OVER
	last_mark = mark
	stats.points[winner] += 1
	stats.longest_rally = maxi(stats.longest_rally, _rally)
	call.emit(reason, kind)
	point_finished.emit(winner, reason)
	var over := _add_point(winner)
	score_changed.emit()
	if over:
		state = State.MATCH_OVER
		get_tree().create_timer(1.5).timeout.connect(func() -> void: match_finished.emit(winner))
		return
	get_tree().create_timer(2.6).timeout.connect(func() -> void:
		if state == State.POINT_OVER:
			_new_point(true))


## Suma un punto. Devuelve true si se acaba el partido.
func _add_point(w: int) -> bool:
	points[w] += 1
	var l := 1 - w
	if tiebreak:
		var total: int = points[0] + points[1]
		# en el tie-break el saque cambia tras el primer punto y luego cada dos
		if total % 2 == 1:
			server = 1 - server
		if points[w] >= 7 and points[w] - points[l] >= 2:
			games[w] += 1
			return _win_set(w)
		return false
	if points[w] >= 4 and points[w] - points[l] >= 2:
		return _win_game(w)
	return false


func _win_game(w: int) -> bool:
	games[w] += 1
	points = [0, 0]
	server = 1 - server
	var l := 1 - w
	if (games[w] >= 6 and games[w] - games[l] >= 2) or games[w] == 7:
		return _win_set(w)
	if games[0] == 6 and games[1] == 6:
		tiebreak = true
		_tb_first_server = server
		call.emit("Tie-break", "game")
	else:
		call.emit("Juego para %s" % ("ti" if w == Court.PLAYER else names[1]), "game")
	return false


func _win_set(w: int) -> bool:
	set_scores.append([games[0], games[1]])
	sets[w] += 1
	if tiebreak:
		server = 1 - _tb_first_server  # saca el que restó primero en el tie-break
	tiebreak = false
	games = [0, 0]
	points = [0, 0]
	if sets[w] >= sets_to_win:
		call.emit("Juego, set y partido", "match")
		return true
	call.emit("Juego y set para %s" % ("ti" if w == Court.PLAYER else names[1]), "set")
	return false


## Texto de los puntos del juego actual: "15-30", "Iguales", "Ventaja Tú"...
func points_text() -> String:
	if tiebreak:
		return "%d - %d" % [points[0], points[1]]
	var a: int = points[0]
	var b: int = points[1]
	if a >= 3 and b >= 3:
		if a == b:
			return "Iguales"
		return "Ventaja %s" % names[0 if a > b else 1]
	return "%s - %s" % [POINT_WORDS[mini(a, 3)], POINT_WORDS[mini(b, 3)]]


## Anuncio del juez con el marcador del que saca primero, como en la tele.
func umpire_score() -> String:
	if tiebreak:
		return "%d - %d" % [points[server], points[1 - server]]
	var s: int = points[server]
	var r: int = points[1 - server]
	if s >= 3 and r >= 3:
		return "Iguales" if s == r else "Ventaja %s" % names[server if s > r else 1 - server]
	if s == 0 and r == 0:
		return ""
	var words := ["Nada", "Quince", "Treinta", "Cuarenta"]
	if s == r:
		return "%s iguales" % words[s]
	return "%s - %s" % [words[mini(s, 3)], words[mini(r, 3)]]
