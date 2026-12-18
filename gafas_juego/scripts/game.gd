extends Node
## Estado global de la partida y récord guardado (autoload "Game").

signal score_changed(score: int)
signal wave_changed(wave: int)

const SAVE_PATH := "user://save.cfg"

var score := 0
var wave := 0
var kills := 0
var game_over := false
var player: Node3D = null

var best_score := 0
var best_wave := 0
var best_kills := 0

## Reacciones del público: "cheer", "big" (decapitación, aplastamiento), "combo", "boo", "gasp", "gift".
signal crowd_event(kind: String, amount: int)
const COMBO_WINDOW := 4.0
var combo := 0
var last_action := 0.0  ## momento (s) del último golpe con daño o baja, para los abucheos
var _last_kill := -100.0


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func crowd(kind: String, amount := 1) -> void:
	crowd_event.emit(kind, amount)


## Llamado por cada baja: cuenta combos (bajas seguidas en pocos segundos).
func on_kill() -> void:
	kills += 1
	var t := now()
	combo = combo + 1 if t - _last_kill < COMBO_WINDOW else 1
	_last_kill = t
	last_action = t
	if combo >= 2:
		add_score(50 * combo)
		crowd("combo", combo)
	else:
		crowd("cheer")


func on_action() -> void:
	last_action = now()


func _ready() -> void:
	load_record()


func reset() -> void:
	score = 0
	wave = 0
	kills = 0
	combo = 0
	last_action = now()
	_last_kill = -100.0
	game_over = false
	score_changed.emit(score)
	wave_changed.emit(wave)


func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


func load_record() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_score = cfg.get_value("record", "score", 0)
	best_wave = cfg.get_value("record", "wave", 0)
	best_kills = cfg.get_value("record", "kills", 0)


## Guarda la partida actual si supera el récord. Devuelve true si hay récord nuevo.
func submit_record() -> bool:
	var is_new := score > best_score
	best_wave = maxi(best_wave, wave)
	best_kills = maxi(best_kills, kills)
	if is_new:
		best_score = score
	var cfg := ConfigFile.new()
	cfg.set_value("record", "score", best_score)
	cfg.set_value("record", "wave", best_wave)
	cfg.set_value("record", "kills", best_kills)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_error("No se pudo guardar el récord: %s" % error_string(err))
	return is_new
