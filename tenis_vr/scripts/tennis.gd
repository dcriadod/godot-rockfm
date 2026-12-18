extends Node
## Ajustes de la partida y datos comunes (autoload "Tennis"). Se guardan en user://tenis.cfg.

const SAVE_PATH := "user://tenis.cfg"

enum Mode { MATCH, PRACTICE }

## Rivales: nombre, malla, velocidad (m/s), aceleración, reacción (s), fallo (m), potencia (m/s), errores
const RIVALS := [
	{"name": "Marco", "level": "Fácil", "mesh": 0, "speed": 4.2, "accel": 7.0, "reaction": 0.32,
		"aim_error": 1.2, "power": Vector2(15, 20), "serve": Vector2(28, 21), "mistakes": 0.18, "leave_out": 0.55},
	{"name": "Bruno", "level": "Normal", "mesh": 1, "speed": 5.0, "accel": 9.0, "reaction": 0.24,
		"aim_error": 0.8, "power": Vector2(19, 26), "serve": Vector2(36, 26), "mistakes": 0.1, "leave_out": 0.8},
	{"name": "Viktor", "level": "Difícil", "mesh": 2, "speed": 5.8, "accel": 11.0, "reaction": 0.16,
		"aim_error": 0.5, "power": Vector2(23, 31), "serve": Vector2(44, 30), "mistakes": 0.05, "leave_out": 0.95},
]

var mode: Mode = Mode.MATCH
var rival_index := 1
var sets_to_win := 1  ## 1 = a un set, 2 = al mejor de tres
var aim_assist := true  ## corrige un poco la dirección para que la bola caiga dentro
var left_handed := false
var racket_angle := 15.0  ## grados que se inclina la raqueta respecto al mando
var auto_position := true  ## colocar al jugador en su sitio antes de cada punto
var smooth_turn := false
var slow_ball := true  ## bola más lenta para que sea más fácil
var landing_hint := true  ## marca en el suelo donde va a botar la bola


## Factor de velocidad de los golpes del rival, de la máquina y de los tuyos.
func speed_factor() -> float:
	return 0.7 if slow_ball else 1.0

## Récords
var matches_won := 0
var fastest_serve := 0.0  ## km/h


func _ready() -> void:
	load_settings()


func rival() -> Dictionary:
	return RIVALS[clampi(rival_index, 0, RIVALS.size() - 1)]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	rival_index = cfg.get_value("ajustes", "rival", rival_index)
	sets_to_win = cfg.get_value("ajustes", "sets", sets_to_win)
	aim_assist = cfg.get_value("ajustes", "ayuda", aim_assist)
	left_handed = cfg.get_value("ajustes", "zurdo", left_handed)
	racket_angle = cfg.get_value("ajustes", "angulo", racket_angle)
	auto_position = cfg.get_value("ajustes", "colocar", auto_position)
	smooth_turn = cfg.get_value("ajustes", "giro_suave", smooth_turn)
	slow_ball = cfg.get_value("ajustes", "bola_lenta", slow_ball)
	landing_hint = cfg.get_value("ajustes", "indicador", landing_hint)
	matches_won = cfg.get_value("records", "ganados", 0)
	fastest_serve = cfg.get_value("records", "saque", 0.0)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("ajustes", "rival", rival_index)
	cfg.set_value("ajustes", "sets", sets_to_win)
	cfg.set_value("ajustes", "ayuda", aim_assist)
	cfg.set_value("ajustes", "zurdo", left_handed)
	cfg.set_value("ajustes", "angulo", racket_angle)
	cfg.set_value("ajustes", "colocar", auto_position)
	cfg.set_value("ajustes", "giro_suave", smooth_turn)
	cfg.set_value("ajustes", "bola_lenta", slow_ball)
	cfg.set_value("ajustes", "indicador", landing_hint)
	cfg.set_value("records", "ganados", matches_won)
	cfg.set_value("records", "saque", fastest_serve)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("No se pudieron guardar los ajustes: %s" % error_string(err))
