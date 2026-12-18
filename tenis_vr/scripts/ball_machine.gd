class_name BallMachine
extends Node3D
## Máquina lanzapelotas del modo entrenamiento. Lanza bolas a tu campo con distintas alturas,
## efectos y direcciones. Hay dianas en el campo contrario: si tu golpe bota dentro, suma puntos.
## Con el gatillo de la mano libre puedes practicar el saque cuando quieras.

signal stats_changed(text: String)

const INTERVAL := 2.8

var ball: TennisBall
var player: Node3D
var stadium: Stadium
var active := false
var hits := 0
var good := 0
var score := 0
var _t := 1.5
var _targets: Array = []  # [{pos, r, points, mesh}]
var _waiting_bounce := false
var _serving := false


func setup(p_ball: TennisBall, p_player: Node3D, p_stadium: Stadium) -> void:
	ball = p_ball
	player = p_player
	stadium = p_stadium
	position = Vector3(0, 0, -11.2)
	_build()
	ball.bounced.connect(_on_bounce)
	ball.struck.connect(_on_struck)


func _build() -> void:
	var body := MeshInstance3D.new()
	body.mesh = BodyBuilder.box(Vector3(0.7, 0.7, 0.9))
	body.position.y = 0.45
	body.material_override = Mats.plain(Color(0.15, 0.2, 0.55), 0.5, 0.3)
	add_child(body)
	var tube := MeshInstance3D.new()
	tube.mesh = BodyBuilder.cylinder(0.09, 0.5, 14)
	tube.rotation.x = PI / 2 - 0.35
	tube.position = Vector3(0, 0.95, 0.3)
	tube.material_override = Mats.metal()
	add_child(tube)
	var basket := MeshInstance3D.new()
	basket.mesh = BodyBuilder.cylinder(0.3, 0.3, 14)
	basket.position = Vector3(0, 0.95, -0.2)
	basket.material_override = Mats.plain(Color(0.82, 0.95, 0.2), 1.0)
	add_child(basket)


## Dianas en el campo contrario (se quitan al salir del entrenamiento).
func setup_targets_if_needed() -> void:
	if not _targets.is_empty():
		return
	for t in [[Vector3(-2.8, 0, -9.5), 1.0, 20], [Vector3(2.8, 0, -9.5), 1.0, 20], [Vector3(0, 0, -9.0), 1.3, 10],
			[Vector3(-3.2, 0, -3.5), 0.8, 30], [Vector3(3.2, 0, -3.5), 0.8, 30]]:
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = t[1] - 0.06
		tor.outer_radius = t[1]
		tor.rings = 32
		tor.ring_segments = 4
		ring.mesh = tor
		ring.scale = Vector3(1, 0.05, 1)
		ring.material_override = Mats.plain(Color(1, 0.85, 0.15), 0.5, 0.0, 1.5)
		ring.position = t[0] + Vector3.UP * 0.01
		get_parent().add_child(ring)
		var l := Label3D.new()
		l.text = str(t[2])
		l.font_size = 96
		l.pixel_size = 0.005
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = t[0] + Vector3.UP * 0.35
		get_parent().add_child(l)
		_targets.append({"pos": t[0], "r": t[1], "points": t[2], "nodes": [ring, l]})


func start() -> void:
	active = true
	visible = true
	hits = 0
	good = 0
	score = 0
	_t = 2.0
	_emit()


func stop() -> void:
	active = false
	visible = false
	for t in _targets:
		for n in t.nodes:
			if is_instance_valid(n):
				n.queue_free()
	_targets.clear()


## Practicar el saque: la bola aparece en la mano libre.
func serve_practice() -> void:
	if not active:
		return
	_serving = true
	_t = 6.0
	var deuce := randf() < 0.5
	player.prepare_serve(deuce)
	player.place_at(Court.serve_spot(Court.PLAYER, deuce), true)


func _physics_process(delta: float) -> void:
	if not active:
		return
	_t -= delta
	if _t <= 0.0 and not _serving:
		_t = INTERVAL
		_feed()
	if _serving and ball.state != TennisBall.State.HELD and _t <= 0.0:
		_serving = false
		_t = 1.5


func _feed() -> void:
	var from := global_position + Vector3(0, 1.05, 0.55)
	var x := randf_range(-3.3, 3.3)
	var z := randf_range(6.5, 10.5)
	var speed := randf_range(13.0, 20.0) * Tennis.speed_factor()
	var spin := randf_range(-40.0, 140.0)
	var sol := BallPhysics.solve_shot(from, Vector3(x, 0, z), speed, spin)
	ball.launch(from, sol.v, sol.w)
	ball.last_hitter = Court.RIVAL
	Sfx.play("hit", from, -4.0, 0.7)
	_waiting_bounce = false


func _on_struck(by: int, speed: float) -> void:
	if not active or by != Court.PLAYER:
		return
	hits += 1
	_waiting_bounce = true
	if _serving or speed > 25.0:
		stats_changed.emit("Saque: %d km/h" % int(speed * 3.6))
		Tennis.fastest_serve = maxf(Tennis.fastest_serve, speed * 3.6)
	_serving = false
	_t = maxf(_t, 2.2)


func _on_bounce(p: Vector3) -> void:
	if not active:
		return
	if stadium:
		stadium.mark(p)
	if not _waiting_bounce:
		return
	_waiting_bounce = false
	if Court.side_of(p) == Court.RIVAL and Court.in_singles(p):
		good += 1
		for t in _targets:
			if Vector2(p.x - t.pos.x, p.z - t.pos.z).length() <= t.r:
				score += int(t.points)
				Sfx.play_2d("applause", -6.0)
				break
	_emit()


func _emit() -> void:
	stats_changed.emit("Entrenamiento\nDentro %d / %d\nPuntos %d" % [good, hits, score])
