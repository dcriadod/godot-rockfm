extends Node
## Prueba de humo: godot --headless --path . res://tests/smoke.tscn

var main: Node
var frame := 0
var enemy_a: Enemy
var enemy_b: Enemy
var enemy_c: Enemy


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)


var _log: FileAccess


func _w(s: String) -> void:
	if _log == null:
		_log = FileAccess.open("C:/Users/LSanchezG/AppData/Local/Temp/smoke.log", FileAccess.WRITE)
	_log.store_line(s)
	_log.flush()
	print(s)


func _check(cond: bool, msg: String) -> void:
	_w(("OK   " if cond else "FAIL ") + msg)


func _process(_delta: float) -> void:
	frame += 1
	if frame < 12 or frame % 30 == 0:
		_w("frame %d" % frame)
	if frame > 400:
		_w("TIMEOUT")
		get_tree().quit(1)
	var scene: PackedScene = load("res://scenes/enemy/enemy.tscn")
	if frame == 5:
		enemy_a = scene.instantiate()
		enemy_a.kind = Enemy.Kind.MELEE
		main.add_child(enemy_a)
		enemy_a.global_position = Vector3(0, 0.1, -6)
		enemy_b = scene.instantiate()
		enemy_b.kind = Enemy.Kind.GUNNER
		main.add_child(enemy_b)
		enemy_b.global_position = Vector3(3, 0.1, -6)
		enemy_c = scene.instantiate()
		main.add_child(enemy_c)
		enemy_c.global_position = Vector3(-3, 0.1, -6)
	elif frame == 8:
		_w("f8 start")
		_check(enemy_a.parts.size() == 6, "enemigo tiene 6 partes")
		var gun: Gun = main.get_node("Gun")
		gun.freeze = true
		gun.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0))
		var before := enemy_a.hp
		for i in 3:
			gun._shoot()
			gun._cooldown = 0.0
		_check(gun.ammo == gun.magazine_size - 3, "municion baja al disparar")
		_check(enemy_a.hp < before, "el disparo daña al enemigo (hp %.0f -> %.0f)" % [before, enemy_a.hp])
		enemy_b.parts["arm_r"].hitbox.hit(100.0, enemy_b.global_position + Vector3.UP, Vector3.FORWARD)
		_check(enemy_b.parts["arm_r"].severed, "brazo cortado")
		enemy_b.parts["leg_l"].hitbox.hit(100.0, enemy_b.global_position, Vector3.FORWARD)
		enemy_b.parts["leg_r"].hitbox.hit(100.0, enemy_b.global_position, Vector3.FORWARD)
		_check(enemy_b.parts["leg_l"].severed and enemy_b.parts["leg_r"].severed, "piernas cortadas")
		enemy_c.parts["head"].hitbox.hit(50.0, enemy_c.global_position + Vector3.UP * 1.6, Vector3.FORWARD)
		_check(not enemy_c.alive and enemy_c.parts["head"].severed, "decapitacion mata")
		enemy_a.parts["torso"].hitbox.hit(500.0, enemy_a.global_position + Vector3.UP, Vector3.FORWARD)
		_check(not enemy_a.alive, "sobredaño mata y revienta")
		_check(Game.kills >= 2, "bajas y puntuacion (kills=%d score=%d)" % [Game.kills, Game.score])
		var knife: Knife = main.get_node("Knife1")
		_check(knife.tip != null, "cuchillo tiene punta")
		var player: Node = main.get_node("Player")
		player.take_damage(40.0)
		_check(player.health == 60.0, "jugador pierde vida")
		player.take_damage(100.0)
		_check(player.dead and Game.game_over, "jugador muere")
		_check(Game.best_score >= Game.score and Game.score > 0, "record actualizado (%d)" % Game.best_score)
		_check(FileAccess.file_exists("user://save.cfg"), "record guardado en disco")
		var cfg := ConfigFile.new()
		cfg.load("user://save.cfg")
		_check(cfg.get_value("record", "score", -1) == Game.best_score, "record leido de disco coincide")
		for s in ["shot", "enemy_shot", "hit", "gore", "stab", "hurt", "death", "click", "reload"]:
			_check(Sfx.has(s), "sonido real cargado: " + s)
		_check(Mats.sand().albedo_texture != null, "textura de arena cargada")
	elif frame == 120:
		print("gibs=", Gore._gibs.size(), " splats=", Gore._splats.size())
		_check(Gore._splats.size() > 0, "hay manchas de sangre")
		get_tree().quit()
