extends Node3D
## Genera oleadas de enemigos alrededor de la arena.

const MAX_ALIVE := 12

@export var enemy_scene: PackedScene
@export var spawn_radius := 15.0

var _alive := 0


func _ready() -> void:
	Game.reset()
	_run()


func _run() -> void:
	await _wait(3.0)
	while not Game.game_over:
		Game.wave += 1
		Game.wave_changed.emit(Game.wave)
		if Game.wave > 1 and Game.player:
			Game.player.heal(30.0)
		var to_spawn := mini(4 + Game.wave * 2, 40)
		_announce("OLA %d" % Game.wave)
		await _wait(2.5)
		while to_spawn > 0 and not Game.game_over:
			if _alive < MAX_ALIVE:
				_spawn()
				to_spawn -= 1
				await _wait(randf_range(0.6, 1.5))
			else:
				await _wait(0.5)
		while _alive > 0 and not Game.game_over:
			await _wait(0.5)
		if not Game.game_over:
			_announce("OLA %d SUPERADA" % Game.wave)
			await _wait(4.0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _announce(text: String) -> void:
	if Game.player:
		Game.player.show_message(text, 2.5)
		Sfx.play("wave", Game.player.head_position(), 0.0, 1.0)


func _spawn() -> void:
	var e: Enemy = enemy_scene.instantiate()
	var gunner_chance := minf(0.12 + Game.wave * 0.05, 0.5)
	e.kind = Enemy.Kind.GUNNER if randf() < gunner_chance else Enemy.Kind.MELEE
	e.speed = 1.8 + minf(Game.wave * 0.12, 1.4) + randf_range(0.0, 0.4)
	e.max_hp = 100.0 + minf(Game.wave * 5.0, 60.0)
	var angle := randf() * TAU
	e.position = Vector3(cos(angle), 0.1, sin(angle)) * spawn_radius
	add_child(e)
	_alive += 1
	e.died.connect(func(_e: Enemy) -> void: _alive -= 1)
