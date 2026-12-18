extends Node3D
## Oleadas de gladiadores que salen por las puertas del coliseo.

const MAX_ALIVE := 6

@export var enemy_scene: PackedScene
@export var arena_path: NodePath = ^"../Arena"

var _alive := 0
var _arena: Node


func _ready() -> void:
	_arena = get_node_or_null(arena_path)
	Game.reset()
	_run()


func _run() -> void:
	await _wait(4.0)
	while not Game.game_over:
		Game.wave += 1
		Game.wave_changed.emit(Game.wave)
		if Game.wave > 1 and Game.player:
			Game.player.heal(35.0)
		var to_spawn := mini(2 + Game.wave * 2, 30)
		_announce("RONDA %d" % Game.wave)
		_cheer(0.8)
		await _wait(3.0)
		while to_spawn > 0 and not Game.game_over:
			if _alive < mini(2 + Game.wave, MAX_ALIVE):
				_spawn()
				to_spawn -= 1
				await _wait(randf_range(1.0, 2.5))
			else:
				await _wait(0.5)
		while _alive > 0 and not Game.game_over:
			await _wait(0.5)
		if not Game.game_over:
			_announce("¡RONDA %d SUPERADA!" % Game.wave)
			_cheer(1.0)
			await _wait(5.0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _announce(text: String) -> void:
	if Game.player:
		Game.player.show_message(text, 2.5)
		Sfx.play("wave", Game.player.head_position())


func _cheer(amount: float) -> void:
	if _arena and _arena.has_method("cheer"):
		_arena.cheer(amount)


func _spawn() -> void:
	var e: Enemy = enemy_scene.instantiate()
	var brute_chance := minf(0.05 + Game.wave * 0.07, 0.45)
	e.kind = Enemy.Kind.BRUTE if randf() < brute_chance else Enemy.Kind.RECRUIT
	e.speed = 1.6 + minf(Game.wave * 0.1, 1.0) + randf_range(0.0, 0.3)
	e.max_hp = 100.0 + minf(Game.wave * 6.0, 60.0)
	e.position = Arena.gate_positions(14.0).pick_random() + Vector3(0, 0.1, 0)
	add_child(e)
	_alive += 1
	e.died.connect(func(_e: Enemy) -> void:
		_alive -= 1
		_cheer(0.5))

