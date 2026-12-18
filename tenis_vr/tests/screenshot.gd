extends Node
## Capturas para revisar el aspecto sin visor.
## godot --xr-mode off --path . --resolution 1280x720 res://tests/screenshot.tscn
## Salida: %TEMP%/tenis_shot_1..4.png

var main: Node
var frame := 0
var cam: Camera3D
var out := OS.get_environment("TEMP") + "/tenis_shot"


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.get_node("Player/XRCamera3D/Vignette").free()
	cam = Camera3D.new()
	cam.fov = 80
	add_child(cam)
	cam.current = true


func _process(_delta: float) -> void:
	frame += 1
	if frame == 5:
		main.menu.close()
		var rival: Rival = main.rival
		rival.position = Vector3(-1.0, 0, -11.5)
		rival.target = rival.position
		# rival a mitad de un golpe de derecha y bola en el aire
		rival.state = "swing"
		rival._swing_side = "fh"
		rival._swing_t0 = rival._time + 0.05
		rival.set_physics_process(false)
		for i in 40:
			rival._time += 1.0 / 60.0
			if rival._time > rival._swing_t0 - 0.02:
				rival._time = rival._swing_t0 - 0.02
			rival._animate(1.0 / 60.0)
		main.ball.launch(Vector3(-1.6, 1.0, -10.6), Vector3.ZERO)
		main.ball.set_physics_process(false)
		main.ball.global_position = Vector3(0.4, 1.3, 2.0)
		main.ball._update_shadow()
		main.stadium.update_scoreboard(main.match_node, 168.0)
	if frame == 40:
		cam.global_position = Vector3(0.6, 1.7, 12.4)
		cam.look_at(Vector3(0, 1.0, 0))
	if frame == 50:
		_save(out + "_1.png")
		# primer plano del rival
		cam.global_position = Vector3(1.2, 1.6, -8.4)
		cam.look_at(Vector3(-1.0, 1.1, -11.5))
	if frame == 62:
		_save(out + "_2.png")
		# vista lateral: red, juez y gradas
		cam.global_position = Vector3(-8.5, 3.2, 6.0)
		cam.look_at(Vector3(3, 1, -2))
	if frame == 74:
		_save(out + "_3.png")
		# tu mano con la raqueta (en el PC el mando está delante a la derecha)
		cam.global_position = Vector3(0.0, 1.65, 12.75)
		cam.look_at(main.racket.global_transform * Racket.HEAD_CENTER)
	if frame == 86:
		_save(out + "_4.png")
		get_tree().quit()


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("guardado ", path)
