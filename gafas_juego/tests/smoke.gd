extends Node
## Prueba de humo: godot --headless --xr-mode off --path . res://tests/smoke.tscn

var main: Node
var frame := 0
var a: Enemy
var b: Enemy
var c: Enemy
var _log: FileAccess


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)


func _w(s: String) -> void:
	if _log == null:
		_log = FileAccess.open(OS.get_environment("TEMP") + "/smoke.log", FileAccess.WRITE)
	_log.store_line(s)
	_log.flush()
	print(s)


func _check(cond: bool, msg: String) -> void:
	_w(("OK   " if cond else "FAIL ") + msg)


## Simula un golpe del arma a una velocidad dada sobre una parte del enemigo.
func _strike(weapon: MeleeWeapon, e: Enemy, part: String, speed: float) -> void:
	weapon._vel = Vector3(0, 0, -speed)
	weapon._cooldowns.clear()
	weapon._on_area(e.parts[part].hitbox)


func _process(_delta: float) -> void:
	frame += 1
	if frame > 400:
		_w("TIMEOUT")
		get_tree().quit(1)
	var scene: PackedScene = load("res://scenes/enemy/enemy.tscn")
	if frame == 5:
		a = _spawn(scene, Enemy.Kind.RECRUIT, Vector3(0, 0.1, -5))
		b = _spawn(scene, Enemy.Kind.BRUTE, Vector3(3, 0.1, -5))
		c = _spawn(scene, Enemy.Kind.RECRUIT, Vector3(-3, 0.1, -5))
	elif frame == 8:
		var sword: MeleeWeapon = main.get_node("Sword")
		var mace: MeleeWeapon = main.get_node("Mace")
		var axe: MeleeWeapon = main.get_node("Axe")
		var spear: MeleeWeapon = main.get_node("Spear")
		_check(a.parts.size() == 6, "gladiador tiene 6 partes")
		_check(b._size > 1.0 and b.max_hp > a.max_hp, "el bruto es más grande y resistente")

		var hp0 := a.hp
		_strike(sword, a, "torso", 1.0)
		_check(a.hp == hp0, "golpe lento no hace daño")
		_strike(sword, a, "arm_l", 6.0)
		_check(a.parts["arm_l"].severed, "espada rápida corta el brazo")
		_check(a.alive, "sigue vivo sin un brazo")

		_strike(mace, a, "leg_l", 6.0)
		_check(not a.parts["leg_l"].severed, "la maza no corta miembros")
		_strike(mace, a, "head", 6.0)
		_check(not a.alive and a.parts["head"].severed, "maza rápida revienta la cabeza y mata")
		_check(is_instance_valid(a.parts["torso"].body), "al morir se crea un ragdoll")
		_check(a._joints.size() >= 2, "el ragdoll tiene articulaciones (%d)" % a._joints.size())

		var axe_hp := c.hp
		_strike(axe, c, "torso", 5.0)
		_check(c.hp < axe_hp, "el hacha hace daño al torso")
		while c.alive:
			_strike(spear, c, "torso", 7.0)
		_check(not c.alive, "la lanza remata al gladiador")
		_strike(axe, c, "leg_r", 7.0)
		_check(c.parts["leg_r"].severed, "se puede cortar el cadáver")

		var gib_ok := false
		for g in Gore._gibs:
			if is_instance_valid(g):
				gib_ok = g is XRToolsPickable
				break
		_check(gib_ok, "los miembros cortados se pueden coger")

		# bloqueo: el arma del jugador en la trayectoria del golpe enemigo
		b._set_state("swing")
		b._parried(mace, b.global_position + Vector3.UP)
		_check(b._state == "stagger", "un bloqueo hace tambalearse al enemigo")

		# puñetazos y agarre
		var fist: Fist = main.get_node("Player/ManoDerecha/Fist")
		var fist_l: Fist = main.get_node("Player/ManoIzquierda/Fist")
		var bhp := b.hp
		fist.punch(b.parts["torso"].hitbox, Vector3(0, 0, -1.0))
		_check(b.hp == bhp, "puñetazo lento no hace daño")
		fist.punch(b.parts["head"].hitbox, Vector3(0, 0, -5.0))
		_check(b.hp < bhp and b.alive and not b.parts["head"].severed, "puñetazo rápido hace daño sin cortar")
		_check(b.grab_by(fist_l) and b.is_grabbed_by(fist_l), "se puede agarrar a un enemigo vivo")
		_check(not b.grab_by(fist), "no se agarra dos veces")
		fist.punch(b.parts["torso"].hitbox, Vector3(0, 0, -6.0))
		_check(b._state == "grabbed", "sigue agarrado al recibir un puñetazo")
		b.release_grab(fist_l, Vector3(0, 2, -6))
		_check(b._state == "stagger" and b._knock.length() > 3.0, "al soltarlo sale lanzado")
		_check(a.parts["torso"].body is XRToolsPickable, "el cadáver se puede coger")

		_check(Game.kills == 2, "bajas contadas (%d)" % Game.kills)
		_check(Game.score > 0, "puntuación (%d)" % Game.score)
		var player: Node = main.get_node("Player")
		_check(player.get_node_or_null("XRCamera3D/Hurtbox") != null, "el jugador tiene zona de daño")
		player.take_damage(40.0)
		_check(player.health == 60.0, "jugador pierde vida")
		player.take_damage(100.0)
		_check(player.dead and Game.game_over, "jugador muere")
		_check(Game.best_score >= Game.score, "récord actualizado (%d)" % Game.best_score)
		_check(FileAccess.file_exists("user://save.cfg"), "récord guardado en disco")
		for s in ["hit", "gore", "stab", "hurt", "death", "clang", "thud"]:
			_check(Sfx.has(s), "sonido cargado: " + s)
		_check(main.get_node("Arena") is Arena, "coliseo generado")
	elif frame == 150:
		_check(Gore._splats.size() > 0, "hay manchas de sangre (%d)" % Gore._splats.size())
		var torso: RigidBody3D = a.parts["torso"].body
		_check(is_instance_valid(torso) and torso.global_position.y > -1.0, "el ragdoll no atraviesa el suelo")
		get_tree().quit()


func _spawn(scene: PackedScene, kind: Enemy.Kind, pos: Vector3) -> Enemy:
	var e: Enemy = scene.instantiate()
	e.kind = kind
	main.add_child(e)
	e.global_position = pos
	e.set_physics_process(false)
	return e
