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


func _ready() -> void:
	load_record()


func reset() -> void:
	score = 0
	wave = 0
	kills = 0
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
