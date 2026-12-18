extends Node3D
## Oleadas de gladiadores que salen por las puertas del coliseo.
## Cada 5 rondas sale un jefe. Al acabar cada ronda el emperador da su veredicto con el pulgar.
## Durante la partida el público lanza armas de vez en cuando y abuchea si no hay acción.

const MAX_ALIVE := 6
const BORED_AFTER := 18.0  # segundos sin golpes ni bajas para que el público abuchee

@export var enemy_scene: PackedScene
@export var arena_path: NodePath = ^"../Arena"

var _alive := 0
var _arena: Node
var _wave_start := 0.0
var _hp_at_start := 100.0
var _last_boo := 0.0
var _gift_t := 40.0


func _ready() -> void:
	_arena = get_node_or_null(arena_path)
	Game.reset()
	_run()


func _process(delta: float) -> void:
	if Game.game_over:
		return
	var t := Game.now()
	if _alive > 0 and t - Game.last_action > BORED_AFTER and t - _last_boo > BORED_AFTER:
		_last_boo = t
		Game.crowd("boo")
	_gift_t -= delta
	if _gift_t <= 0.0 and _alive > 0:
		_gift_t = randf_range(35.0, 55.0)
		if _arena and _arena.has_method("throw_gift"):
			_arena.throw_gift()


func _run() -> void:
	await _wait(4.0)
	while not Game.game_over:
		Game.wave += 1
		Game.wave_changed.emit(Game.wave)
		if Game.wave > 1 and Game.player:
			Game.player.heal(35.0)
		var boss := Game.wave % 5 == 0
		var to_spawn := mini(2 + Game.wave * 2, 30)
		if boss:
			to_spawn = mini(Game.wave, 12)
		_announce("RONDA %d" % Game.wave + ("\n¡LLEGA EL CAMPEÓN!" if boss else ""))
		_cheer(0.8)
		_wave_start = Game.now()
		Game.last_action = Game.now()
		_hp_at_start = Game.player.health if Game.player else 100.0
		await _wait(3.0)
		if boss and not Game.game_over:
			_spawn(Enemy.Kind.BOSS)
			await _wait(2.0)
		while to_spawn > 0 and not Game.game_over:
			if _alive < mini(2 + Game.wave, MAX_ALIVE):
				_spawn(_pick_kind())
				to_spawn -= 1
				await _wait(randf_range(1.0, 2.5))
			else:
				await _wait(0.5)
		while _alive > 0 and not Game.game_over:
			await _wait(0.5)
		if not Game.game_over:
			_announce("¡RONDA %d SUPERADA!" % Game.wave)
			_cheer(1.0)
			await _wait(2.0)
			await _judge()
			await _wait(2.0)


## Veredicto del emperador: pulgar arriba si la ronda ha sido buena (poco daño o rápida).
func _judge() -> void:
	if Game.game_over:
		return
	var lost: float = _hp_at_start - (Game.player.health if Game.player else 0.0)
	var secs := Game.now() - _wave_start
	var fast := secs < 25.0 + Game.wave * 10.0
	var up: bool = lost < 30.0 or (fast and lost < 60.0)
	var bonus := 100 * Game.wave
	var text := "¡PULGAR ARRIBA!\n+%d puntos" % bonus if up else "PULGAR ABAJO\nEl emperador no está contento"
	if up:
		Game.add_score(bonus)
		if Game.player:
			Game.player.heal(20.0)
	if _arena and _arena.has_method("emperor_judge"):
		await _arena.emperor_judge(up, text)
	elif Game.player:
		Game.player.show_message(text, 3.0)


func _pick_kind() -> Enemy.Kind:
	var w := Game.wave
	var archers := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if (e as Enemy).alive and (e as Enemy).kind == Enemy.Kind.ARCHER:
			archers += 1
	var r := randf()
	var archer_chance := 0.0 if w < 2 else minf(0.12 + w * 0.02, 0.25)
	var net_chance := 0.0 if w < 3 else minf(0.1 + w * 0.02, 0.25)
	var brute_chance := minf(0.05 + w * 0.07, 0.35)
	if r < archer_chance and archers < 2:
		return Enemy.Kind.ARCHER
	r -= archer_chance
	if r < net_chance:
		return Enemy.Kind.RETIARIUS
	r -= net_chance
	if r < brute_chance:
		return Enemy.Kind.BRUTE
	return Enemy.Kind.RECRUIT


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _announce(text: String) -> void:
	if Game.player:
		Game.player.show_message(text, 2.5)
		Sfx.play("wave", Game.player.head_position())


func _cheer(amount: float) -> void:
	if _arena and _arena.has_method("cheer"):
		_arena.cheer(amount)


func _spawn(kind: Enemy.Kind) -> void:
	var e: Enemy = enemy_scene.instantiate()
	e.kind = kind
	e.speed = 1.6 + minf(Game.wave * 0.1, 1.0) + randf_range(0.0, 0.3)
	e.max_hp = 100.0 + minf(Game.wave * 6.0, 60.0)
	e.position = Arena.gate_positions(14.0).pick_random() + Vector3(0, 0.1, 0)
	add_child(e)
	_alive += 1
	e.died.connect(func(_e: Enemy) -> void:
		_alive -= 1
		_cheer(0.5))
