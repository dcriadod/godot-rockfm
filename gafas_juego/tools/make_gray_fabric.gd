extends SceneTree
## Crea una versión gris y de bajo contraste de la textura de tela, para teñirla por código.
## Uso: godot --headless --path . --script tools/make_gray_fabric.gd

func _initialize() -> void:
	var src := ProjectSettings.globalize_path("res://assets/textures/fabric026_albedo.jpg")
	var img := Image.load_from_file(src)
	if img == null:
		push_error("No se pudo cargar " + src)
		quit(1)
		return
	img.convert(Image.FORMAT_RGB8)
	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var w := img.get_width()
	var h := img.get_height()
	var total := 0.0
	for y in h:
		for x in w:
			total += img.get_pixel(x, y).get_luminance()
	var mean := total / (w * h)
	for y in h:
		for x in w:
			var l := clampf(0.82 + (img.get_pixel(x, y).get_luminance() - mean) * 0.7, 0.0, 1.0)
			img.set_pixel(x, y, Color(l, l, l))
	var out := ProjectSettings.globalize_path("res://assets/textures/fabricgray_albedo.png")
	print("guardado: ", img.save_png(out) == OK)
	var n := Image.load_from_file(ProjectSettings.globalize_path("res://assets/textures/fabric026_normal.jpg"))
	n.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	n.save_png(ProjectSettings.globalize_path("res://assets/textures/fabricgray_normal.png"))
	quit()
