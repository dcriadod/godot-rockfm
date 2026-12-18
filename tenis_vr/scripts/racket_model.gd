class_name RacketModel
extends RefCounted
## Modelo de raqueta hecho por código (diseño propio). Lo usan el jugador y los rivales.
## Mango hacia +Z, cabeza hacia -Z, cuerdas en el plano YZ.

static var _strings_tex: Texture2D


static func build(frame_color := Color(0.12, 0.12, 0.14), accent := Color(0.85, 0.15, 0.1)) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var B := BodyBuilder
	var W := Color.WHITE
	var X90 := Vector3(PI / 2, 0, 0)
	# marco: aro elíptico (toro escalado) en el plano YZ
	var ring := TorusMesh.new()
	ring.inner_radius = 0.94
	ring.outer_radius = 1.0
	ring.rings = 40
	ring.ring_segments = 6
	var head := Racket.HEAD_CENTER
	var hx := Racket.HEAD_HALF.x + 0.012
	var hz := Racket.HEAD_HALF.y + 0.012
	var frame := [
		# el toro está en XZ: se gira 90° en Z para ponerlo en YZ y se escala
		[ring, Transform3D(Basis(Vector3(0, 0, 1), PI / 2).scaled(Vector3(1.0, 1.0, 1.0)), Vector3.ZERO).scaled_local(Vector3(hx, 0.35, hz)).translated(head), W],
		# garganta en V
		[B.box(Vector3(0.016, 0.016, 0.16)), Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0, 0.035, head.z + hz + 0.06)), W],
		[B.box(Vector3(0.016, 0.016, 0.16)), Transform3D(Basis(Vector3.RIGHT, -0.32), Vector3(0, -0.035, head.z + hz + 0.06)), W],
		[B.cylinder(0.014, 0.06, 8), B.at(Vector3(0, 0, -0.15), X90), W],
	]
	var grip := [
		[B.cylinder(0.016, 0.26, 8), B.at(Vector3(0, 0, -0.01), X90), W],
		[B.cylinder(0.018, 0.02, 8), B.at(Vector3(0, 0, 0.125), X90), W],  # tapón
	]
	_add(root, frame, Mats.plain(frame_color, 0.35, 0.2))
	_add(root, grip, Mats.plain(Color(0.92, 0.92, 0.88), 0.9))
	var band := MeshInstance3D.new()
	band.mesh = B.cylinder(0.0175, 0.03, 8)
	band.rotation = X90
	band.position = Vector3(0, 0, -0.13)
	band.material_override = Mats.plain(accent, 0.5)
	root.add_child(band)
	# cuerdas: rejilla con transparencia
	var strings := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(Racket.HEAD_HALF.y * 2.0, Racket.HEAD_HALF.x * 2.0)
	strings.mesh = q
	strings.rotation = Vector3(0, PI / 2, 0)
	strings.position = head
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _strings()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sm.alpha_scissor_threshold = 0.5
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.roughness = 0.6
	strings.material_override = sm
	strings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(strings)
	return root


static func _add(root: Node3D, pieces: Array, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = BodyBuilder.merge(pieces)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)


## Textura de cordaje: óvalo de cuerdas cruzadas, fuera del óvalo transparente.
static func _strings() -> Texture2D:
	if _strings_tex:
		return _strings_tex
	var w := 128
	var h := 100
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var v := (y + 0.5) / h * 2.0 - 1.0
			var inside := u * u + v * v <= 1.0
			var line := (x % 7 == 0) or (y % 6 == 0)
			img.set_pixel(x, y, Color(0.95, 0.95, 0.85, 1.0) if inside and line else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	_strings_tex = ImageTexture.create_from_image(img)
	return _strings_tex
