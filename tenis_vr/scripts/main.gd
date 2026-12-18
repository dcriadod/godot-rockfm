extends Node3D
## Escena principal (basada en la plantilla XR del profesor). StartXR arranca la realidad virtual;
## aquí se une todo: menú, partido (árbitro, rival, público, marcador) y entrenamiento.

@onready var player = $Player
@onready var stadium: Stadium = $Stadium
@onready var ball: TennisBall = $Ball
@onready var racket: Racket = $Racket
@onready var rival: Rival = $Rival
@onready var match_node: TennisMatch = $Match
@onready var menu: Menu3D = $Menu
@onready var machine: BallMachine = $BallMachine

var playing := false
var paused := false


func _ready() -> void:
	# renderizado foveado: el centro de cada ojo a toda resolución y los bordes a menos
	get_viewport().vrs_mode = Viewport.VRS_XR
	# en pausa las manos y la raqueta siguen funcionando para pulsar el menú
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	racket.process_mode = Node.PROCESS_MODE_ALWAYS
	stadium.ball = ball
	player.setup(racket, ball, match_node)
	player.pause_pressed.connect(_toggle_pause)
	ball.bounced.connect(func(p: Vector3) -> void:
		if playing and Tennis.mode == Tennis.Mode.MATCH:
			stadium.mark(p))
	ball.struck.connect(_on_struck)
	match_node.serve_ready.connect(_on_serve_ready)
	match_node.call.connect(_on_call)
	match_node.point_finished.connect(_on_point)
	match_node.match_finished.connect(_on_match_end)
	match_node.score_changed.connect(_refresh_score)
	match_node.ball_incoming_rival.connect(func(box: Dictionary) -> void: rival.on_ball_incoming(box))
	match_node.setup(ball, Tennis.sets_to_win, Tennis.rival().name)
	machine.setup(ball, player, stadium)
	player.serve_practice_requested.connect(func() -> void:
		if playing and Tennis.mode == Tennis.Mode.PRACTICE:
			machine.serve_practice())
	machine.stats_changed.connect(func(t: String) -> void: player.set_hud(t))
	machine.visible = false
	menu.pressed.connect(_on_menu)
	rival.setup(Tennis.rival(), ball, player)
	_main_menu()


func _on_start_xr_xr_started() -> void:
	print("Gafas listas: ¡a jugar! (%d Hz de física)" % Engine.physics_ticks_per_second)


func _on_start_xr_failed() -> void:
	# sin gafas (en el PC) se ve en modo normal, con vsync y la física al ritmo del monitor
	push_warning("OpenXR no disponible: se ejecuta sin visor")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var hz := roundi(DisplayServer.screen_get_refresh_rate())
	Engine.physics_ticks_per_second = hz if hz >= 30 else 60
	Engine.max_physics_steps_per_frame = 2


# ======================================================================= menús

func _main_menu() -> void:
	playing = false
	ball.hide_ball()
	machine.stop()
	rival.visible = true
	rival.go_to(Rival.HOME)
	menu.position = Vector3(0, 1.5, 10.6)
	menu.rotation = Vector3.ZERO
	menu.show_items("TENIS VR", [
		["mode", ""], ["rival", ""], ["sets", ""], ["assist", ""], ["hand", ""],
		["speed", ""], ["hint", ""], ["angle", ""], ["turn", ""], ["place", ""], ["play", "¡A JUGAR!"],
	])
	_refresh_menu()
	player.place_at(Vector3(0, 0, 12.4), false)
	player.set_hud("Toca un botón con\nla raqueta o la mano")
	var r: int = Tennis.matches_won
	stadium.umpire_say("Partidos ganados: %d\nSaque más rápido: %d km/h" % [r, int(Tennis.fastest_serve)])


func _refresh_menu() -> void:
	var rv := Tennis.rival()
	menu.set_text("mode", "Modo: %s" % ("Partido" if Tennis.mode == Tennis.Mode.MATCH else "Entrenamiento"))
	menu.set_text("rival", "Rival: %s (%s)" % [rv.name, rv.level])
	menu.set_text("sets", "Partido: %s" % ("a 1 set" if Tennis.sets_to_win == 1 else "al mejor de 3 sets"))
	menu.set_text("assist", "Ayuda al apuntar: %s" % ("Sí" if Tennis.aim_assist else "No"))
	menu.set_text("hand", "Mano: %s" % ("Zurdo" if Tennis.left_handed else "Diestro"))
	menu.set_text("speed", "Velocidad de la bola: %s" % ("lenta" if Tennis.slow_ball else "normal"))
	menu.set_text("hint", "Indicador de bote: %s" % ("Sí" if Tennis.landing_hint else "No"))
	menu.set_text("angle", "Inclinación de la raqueta: %d°" % int(Tennis.racket_angle))
	menu.set_text("turn", "Giro: %s" % ("suave" if Tennis.smooth_turn else "a saltos"))
	menu.set_text("place", "Colocación automática: %s" % ("Sí" if Tennis.auto_position else "No"))


func _on_menu(id: String) -> void:
	match id:
		"mode":
			Tennis.mode = Tennis.Mode.PRACTICE if Tennis.mode == Tennis.Mode.MATCH else Tennis.Mode.MATCH
		"rival":
			Tennis.rival_index = (Tennis.rival_index + 1) % Tennis.RIVALS.size()
			rival.setup(Tennis.rival(), ball, player)
		"sets":
			Tennis.sets_to_win = 2 if Tennis.sets_to_win == 1 else 1
		"speed":
			Tennis.slow_ball = not Tennis.slow_ball
		"hint":
			Tennis.landing_hint = not Tennis.landing_hint
		"assist":
			Tennis.aim_assist = not Tennis.aim_assist
		"hand":
			Tennis.left_handed = not Tennis.left_handed
			player.apply_settings()
		"angle":
			Tennis.racket_angle = -15.0 if Tennis.racket_angle >= 45.0 else Tennis.racket_angle + 10.0
		"turn":
			Tennis.smooth_turn = not Tennis.smooth_turn
			player.apply_settings()
		"place":
			Tennis.auto_position = not Tennis.auto_position
		"play":
			Tennis.save_settings()
			menu.close()
			_start()
			return
		"resume":
			_toggle_pause()
			return
		"restart":
			_toggle_pause()
			_start()
			return
		"quit":
			_toggle_pause()
			match_node.state = TennisMatch.State.IDLE
			_main_menu()
			return
		"again":
			menu.close()
			_start()
			return
		"back":
			_main_menu()
			return
	Tennis.save_settings()
	_refresh_menu()


func _toggle_pause() -> void:
	if not playing:
		return
	paused = not paused
	get_tree().paused = paused
	if paused:
		var cam: Node3D = player.camera
		var fwd := -cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		menu.global_position = cam.global_position + fwd * 0.9 + Vector3.DOWN * 0.2
		menu.look_at(menu.global_position + fwd, Vector3.UP)
		menu.show_items("PAUSA", [["resume", "Continuar"], ["restart", "Reiniciar"], ["quit", "Menú principal"]])
	else:
		menu.close()


# ===================================================================== partido

func _start() -> void:
	playing = true
	if Tennis.mode == Tennis.Mode.PRACTICE:
		rival.visible = false
		rival.process_mode = Node.PROCESS_MODE_DISABLED
		match_node.state = TennisMatch.State.IDLE
		machine.setup_targets_if_needed()
		machine.start()
		player.place_at(Vector3(0, 0, 11.6))
		player.show_message("ENTRENAMIENTO\nGatillo de la mano libre: practicar el saque", 3.0)
		return
	rival.process_mode = Node.PROCESS_MODE_INHERIT
	rival.visible = true
	machine.stop()
	rival.setup(Tennis.rival(), ball, player)
	match_node.setup_names(Tennis.sets_to_win, Tennis.rival().name)
	var first := randi() % 2
	player.show_message("Sorteo: saca %s" % ("TÚ" if first == Court.PLAYER else Tennis.rival().name.to_upper()), 2.2)
	match_node.start(first)


func _on_serve_ready(server: int, deuce: bool, second: bool) -> void:
	if not playing or Tennis.mode != Tennis.Mode.MATCH:
		return
	stadium.set_quiet(true)
	ball.hide_ball()
	var spot_p := Court.serve_spot(Court.PLAYER, deuce) if server == Court.PLAYER else Court.receive_spot(Court.PLAYER, deuce)
	if Tennis.auto_position:
		player.place_at(spot_p)
	if server == Court.PLAYER:
		rival.go_to(Court.receive_spot(Court.RIVAL, deuce))
		player.prepare_serve(deuce)
		if second:
			player.show_message("Segundo saque", 1.2)
	else:
		rival.go_to(Court.serve_spot(Court.RIVAL, deuce))
		rival.start_serve(deuce, second, Court.service_box_center(Court.RIVAL, deuce))
	var announce := match_node.umpire_score()
	if announce != "":
		stadium.umpire_say(announce)


func _on_struck(by: int, speed: float) -> void:
	stadium.set_quiet(false)
	if not playing:
		return
	if match_node.state == TennisMatch.State.SERVE and by == match_node.server:
		stadium.update_scoreboard(match_node, speed * 3.6)


func _on_call(text: String, kind: String) -> void:
	if Tennis.mode != Tennis.Mode.MATCH:
		return
	stadium.umpire_say(text)
	match kind:
		"out":
			stadium.hawk_eye(match_node.last_mark)
			player.show_message(text, 1.5, Color(1, 0.5, 0.4))
		"fault", "let":
			player.show_message(text, 1.4, Color(1, 0.85, 0.4))
		"game", "set", "match":
			player.show_message(text, 2.4, Color(0.6, 1, 0.6))


func _on_point(winner: int, _reason: String) -> void:
	rival.react(winner == Court.RIVAL)
	var rally: int = match_node._rally
	var amount := clampf(0.4 + rally * 0.08, 0.4, 1.2)
	if winner == Court.PLAYER:
		amount += 0.2
	stadium.applause(amount)
	if rally >= 8:
		stadium.gasp()
	_refresh_score()


func _refresh_score() -> void:
	stadium.update_scoreboard(match_node, match_node.last_serve_kmh if match_node.state == TennisMatch.State.RALLY else 0.0)
	var sets_txt := ""
	for s in match_node.set_scores:
		sets_txt += "%d-%d  " % [s[0], s[1]]
	player.set_hud("%s\n%sJuegos %d-%d\n%s" % [
		"Sacas tú" if match_node.server == Court.PLAYER else "Saca %s" % match_node.names[1],
		sets_txt, match_node.games[0], match_node.games[1], match_node.points_text()])


func _on_match_end(winner: int) -> void:
	playing = false
	ball.hide_ball()
	stadium.applause(1.2)
	var s: Dictionary = match_node.stats
	if winner == Court.PLAYER:
		Tennis.matches_won += 1
	Tennis.fastest_serve = maxf(Tennis.fastest_serve, s.fastest_serve[0])
	Tennis.save_settings()
	var sets_txt := ""
	for st in match_node.set_scores:
		sets_txt += "%d-%d " % [st[0], st[1]]
	menu.position = Vector3(0, 1.35, 10.6)
	menu.rotation = Vector3.ZERO
	menu.show_items("¡HAS GANADO!" if winner == Court.PLAYER else "Gana %s" % match_node.names[1], [
		["info1", "Resultado: %s" % sets_txt],
		["info2", "Aces %d - %d   Dobles faltas %d - %d" % [s.aces[0], s.aces[1], s.double_faults[0], s.double_faults[1]]],
		["info3", "Ganadores %d - %d   Errores %d - %d" % [s.winners[0], s.winners[1], s.errors[0], s.errors[1]]],
		["info4", "Saque más rápido: %d km/h   Peloteo más largo: %d" % [int(s.fastest_serve[0]), s.longest_rally]],
		["again", "Revancha"], ["back", "Menú principal"],
	])
	player.place_at(Vector3(0, 0, 12.4))
