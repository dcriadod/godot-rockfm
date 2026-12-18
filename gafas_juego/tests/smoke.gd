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
		_new_features(scene)
	elif frame == 150:
		_check(Gore._splats.size() > 0, "hay manchas de sangre (%d)" % Gore._splats.size())
		var torso: RigidBody3D = a.parts["torso"].body
		_check(is_instance_valid(torso) and torso.global_position.y > -1.0, "el ragdoll no atraviesa el suelo")
		_check(not is_instance_valid(_thrown) or not _thrown.alive or _thrown.hp < _thrown_hp,
			"lanzado contra el muro de pinchos recibe daño")
		_check(_arrow_done, "la flecha se clava al llegar al muro")
		_check(_crowd_events.size() > 0, "el público reacciona (%s)" % ", ".join(_crowd_events.keys()))
		get_tree().quit()


var _thrown: Enemy
var _thrown_hp := 0.0
var _arrow: Projectile
var _arrow_done := false
var _crowd_events := {}


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_arrow) and _arrow._stuck:
		_arrow_done = true


func _new_features(scene: PackedScene) -> void:
	Game.crowd_event.connect(func(k: String, _n: int) -> void: _crowd_events[k] = true)
	var arena: Arena = main.get_node("Arena")
	# nuevos tipos
	var archer := _spawn(scene, Enemy.Kind.ARCHER, Vector3(-5, 0.1, 3))
	var ret := _spawn(scene, Enemy.Kind.RETIARIUS, Vector3(5, 0.1, 3))
	var boss := _spawn(scene, Enemy.Kind.BOSS, Vector3(0, 0.1, 6))
	_check(archer.parts.size() == 6 and ret.parts.size() == 6, "arquero y reciario completos")
	_check(boss._size > 1.5 and boss.max_hp > 500.0, "el jefe es enorme (%.1f, %d PV)" % [boss._size, boss.max_hp])
	_check(not boss.grab_by(main.get_node("Player/ManoDerecha/Fist")), "al jefe no se le puede agarrar")

	# arrancar un brazo de un tirón
	var fist: Fist = main.get_node("Player/ManoDerecha/Fist")
	_check(ret.grab_by(fist, "arm_l"), "agarrar al reciario por el brazo")
	fist.held = ret
	var gib := fist.tear()
	_check(ret.parts["arm_l"].severed and gib is XRToolsPickable, "un tirón arranca el brazo")
	_check(ret.alive and ret._state == "stagger", "sin brazo sigue vivo y aturdido")
	_check(archer.tear_part("head", Vector3.UP) != null and not archer.alive, "arrancar la cabeza mata")

	# bloqueo de frente
	var blocker := _spawn(scene, Enemy.Kind.RECRUIT, Vector3(2, 0.1, 6))
	blocker._set_state("block")
	var bhp := blocker.hp
	blocker.take_hit(blocker.parts["torso"].hitbox, 40.0, blocker.global_position + Vector3.UP, blocker.global_basis.z, 2.0)
	_check(blocker.hp == bhp, "el enemigo bloquea golpes de frente")
	blocker.take_hit(blocker.parts["leg_l"].hitbox, 20.0, blocker.global_position, blocker.global_basis.z, 2.0)
	_check(blocker.hp < bhp, "el bloqueo no cubre las piernas")

	# trampa de pinchos
	var traps := arena.get_children().filter(func(n: Node) -> bool: return n is SpikeTrap)
	_check(traps.size() == 4, "hay 4 trampas de pinchos")
	var trap: SpikeTrap = traps[0]
	var victim := _spawn(scene, Enemy.Kind.RECRUIT, trap.global_position + Vector3(0, 0.05, 0))
	var vhp := victim.hp
	trap._go("up")
	trap._hit.clear()
	trap._hurt_things()
	_check(victim.hp < vhp, "los pinchos hieren al que está encima")

	# muro de pinchos: lanzar a un gladiador contra él
	_check(Arena.spike_wall_points.size() == 2, "hay 2 muros con pinchos")
	var wall_p: Vector3 = Arena.spike_wall_points[0]
	var inward := -Vector3(wall_p.x, 0, wall_p.z).normalized()
	_thrown = _spawn(scene, Enemy.Kind.RECRUIT, Vector3(wall_p.x, 0.05, wall_p.z) + inward * 1.6)
	_thrown_hp = _thrown.hp
	_thrown._knock = -inward * 9.0
	_thrown._thrown_t = 1.5
	_thrown._set_state("stagger")
	_thrown.set_physics_process(true)
	_check(Arena.near_spike_wall(wall_p), "se detecta el muro de pinchos")

	# flecha contra el muro
	var from := Vector3(0, 1.5, 0)
	_arrow = Projectile.launch(Projectile.Type.ARROW, from, Vector3(0, 1.5, 12.9), 22.0)
	_check(_arrow != null and _arrow.velocity.length() > 10.0, "el arquero puede disparar flechas")
	var net := Projectile.launch(Projectile.Type.NET, from, Vector3(3, 1, 3), 10.0)
	_check(net != null, "el reciario puede lanzar la red")

	# armas nuevas y regalos del público
	var spear: MeleeWeapon = main.get_node("Spear")
	var hammer: MeleeWeapon = main.get_node("Hammer")
	var shield: MeleeWeapon = main.get_node("Shield")
	_check(spear.two_handed and spear.second_hand_grab == XRToolsPickable.SecondHandGrab.SECOND, "la lanza se coge a dos manos")
	_check(hammer.two_handed and hammer.blunt, "martillo a dos manos contundente")
	_check(shield.guard.collision_layer == 256 and shield.blunt and not shield.can_sever, "el escudo bloquea y empuja")
	var gift := arena.throw_gift() as MeleeWeapon
	_check(gift != null and gift.is_gift and gift.linear_velocity.length() > 3.0, "el público lanza un arma")

	# emperador y movimiento tipo GORN
	_check(arena._emperor_arm != null and arena._verdict != null, "palco del emperador")
	arena.emperor_judge(true, "test")
	_check(main.get_node_or_null("Player/MovementGorn") is MovementGorn, "movimiento de tirar con A/X")
	Game.crowd("boo")


func _spawn(scene: PackedScene, kind: Enemy.Kind, pos: Vector3) -> Enemy:
	var e: Enemy = scene.instantiate()
	e.kind = kind
	main.add_child(e)
	e.global_position = pos
	e.set_physics_process(false)
	return e
