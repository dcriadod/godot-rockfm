class_name Stadium
extends Node3D
## Estadio de tenis (diseño propio): pista de tierra batida con las medidas de la ITF, líneas,
## red con la cinta que cuelga, postes, muros, gradas con público animado, silla del juez con el
## juez (que sigue la bola con la cabeza), banquillos, marcador grande y marcas de bote en la arcilla.

const CLAY := Color(0.78, 0.42, 0.26)
const MAX_MARKS := 10

var _crowd_mat: ShaderMaterial
var _excite := 0.0
var _murmur: AudioStreamPlayer
var _quiet := false
var _marks: Array[MeshInstance3D] = []
var _umpire_head: Node3D
var _umpire_call: Label3D
var _board: Dictionary = {}
var _hawk: Label3D
var ball: TennisBall


func _ready() -> void:
	_build_ground()
	_build_lines()
	_build_net()
	_build_walls()
	_build_stands()
	_build_umpire()
	_build_benches()
	_build_scoreboard()
	_build_murmur()
	_hawk = Label3D.new()
	_hawk.font_size = 72
	_hawk.pixel_size = 0.004
	_hawk.outline_size = 16
	_hawk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hawk.no_depth_test = true
	_hawk.visible = false
	add_child(_hawk)


func _process(delta: float) -> void:
	_excite = move_toward(_excite, 0.0, delta * 0.4)
	if _crowd_mat:
		_crowd_mat.set_shader_parameter("excite", _excite)
	if _murmur:
		var target := -30.0 if _quiet else lerpf(-20.0, -12.0, _excite)
		_murmur.volume_db = move_toward(_murmur.volume_db, target, delta * 20.0)
	if _umpire_head and ball and ball.visible:
		var to := ball.global_position - _umpire_head.global_position
		var yaw := atan2(-to.x, -to.z) - _umpire_head.get_parent_node_3d().global_rotation.y
		_umpire_head.rotation.y = lerp_angle(_umpire_head.rotation.y, clampf(wrapf(yaw, -PI, PI), -1.3, 1.3), minf(delta * 6.0, 1.0))


# =================================================================== público

## Silencio antes del saque (como en un partido de verdad).
func set_quiet(q: bool) -> void:
	_quiet = q


func applause(amount := 0.6) -> void:
	_excite = clampf(_excite + amount, 0.0, 1.0)
	Sfx.play_2d("applause", linear_to_db(clampf(amount, 0.3, 1.2)))
	if amount > 0.9:
		Sfx.play_2d("cheer", -2.0)


func gasp() -> void:
	Sfx.play_2d("gasp", 0.0)


## Marca del bote en la arcilla (como en Roland Garros).
func mark(p: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D
	if _marks.size() >= MAX_MARKS:
		mi = _marks.pop_front()
	else:
		mi = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.075, 0.12)
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = TennisBall._shadow_texture()
		m.albedo_color = Color(0.45, 0.2, 0.1, 0.8)
		m.roughness = 1.0
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_marks.append(mi)
	mi.position = Vector3(p.x, 0.004, p.z)
	return mi


## "Ojo de halcón": enseña la marca de una bola dudosa y cuánto ha faltado.
func hawk_eye(p: Vector3) -> void:
	if not p.is_finite():
		return
	var dx := absf(p.x) - Court.SINGLES_HALF - Court.BALL_R
	var dz := absf(p.z) - Court.HALF_LENGTH - Court.BALL_R
	var d := maxf(dx, dz)
	if d > 0.5:
		return  # muy fuera: no hace falta
	_hawk.text = "FUERA  %d cm" % maxi(1, int(d * 100.0)) if d > 0.0 else "DENTRO"
	_hawk.modulate = Color(1, 0.35, 0.3) if d > 0.0 else Color(0.5, 1, 0.5)
	_hawk.position = Vector3(p.x, 0.6, p.z)
	_hawk.visible = true
	var m := mark(p)
	(m.material_override as StandardMaterial3D).albedo_color = Color(1, 0.9, 0.2, 0.95)
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		_hawk.visible = false
		(m.material_override as StandardMaterial3D).albedo_color = Color(0.45, 0.2, 0.1, 0.8))


func umpire_say(text: String) -> void:
	if _umpire_call:
		_umpire_call.text = text
		Sfx.play("chime", _umpire_call.global_position, -4.0)


# ==================================================================== marcador

func update_scoreboard(m: TennisMatch, speed_kmh := 0.0) -> void:
	if _board.is_empty():
		return
	for i in 2:
		var line := "%s %s" % ["●" if m.server == i else "  ", m.names[i]]
		var sets_txt := ""
		for s in m.set_scores:
			sets_txt += "  %d" % s[i]
		var pts := ""
		if m.tiebreak:
			pts = str(m.points[i])
		elif m.points[0] >= 3 and m.points[1] >= 3:
			pts = "AD" if m.points[i] > m.points[1 - i] else ("40" if m.points[0] == m.points[1] else "")
		else:
			pts = TennisMatch.POINT_WORDS[mini(m.points[i], 3)]
		(_board.names[i] as Label3D).text = line
		(_board.games[i] as Label3D).text = "%s   %d" % [sets_txt, m.games[i]]
		(_board.points[i] as Label3D).text = pts
	(_board.speed as Label3D).text = ("SAQUE  %d km/h" % int(speed_kmh)) if speed_kmh > 0.0 else ""


# ================================================================ construcción

func _body(pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.collision_layer = 1
	b.collision_mask = 0
	add_child(b)
	return b


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide := false, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BodyBuilder.box(size)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var b := _body(pos)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		b.add_child(cs)
	return mi


func _build_ground() -> void:
	# suelo general (para que el jugador pise) y la arcilla de la zona de juego
	var b := _body(Vector3(0, -0.1, 0))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(80, 0.2, 80)
	cs.shape = bs
	b.add_child(cs)
	_box(self, Vector3(80, 0.2, 80), Vector3(0, -0.11, 0), Mats.plain(Color(0.18, 0.3, 0.2), 1.0), false, false)
	var clay := Mats.textured("arenafloor", CLAY, 0.35, 1.0)
	_box(self, Vector3(Court.WALL_X * 2, 0.2, Court.WALL_Z * 2), Vector3(0, -0.1, 0), clay, false, false)


func _build_lines() -> void:
	var white := Mats.plain(Color(0.96, 0.96, 0.94), 0.9)
	var w := Court.LINE_W
	var y := 0.002
	var lines := []
	for s in [-1.0, 1.0]:
		lines.append([Vector3(Court.DOUBLES_HALF * 2 + w, 0.004, 0.1), Vector3(0, y, s * (Court.HALF_LENGTH + 0.05))])  # fondo (10 cm)
		lines.append([Vector3(w, 0.004, Court.HALF_LENGTH * 2), Vector3(s * Court.DOUBLES_HALF, y, 0)])  # dobles
		lines.append([Vector3(w, 0.004, Court.HALF_LENGTH * 2), Vector3(s * Court.SINGLES_HALF, y, 0)])  # individuales
		lines.append([Vector3(Court.SINGLES_HALF * 2, 0.004, w), Vector3(0, y, s * Court.SERVICE)])  # saque
		lines.append([Vector3(w, 0.004, 0.1), Vector3(0, y, s * (Court.HALF_LENGTH - 0.05))])  # marca central
	lines.append([Vector3(w, 0.004, Court.SERVICE * 2), Vector3(0, y, 0)])  # línea central de saque
	var pieces := []
	for l in lines:
		pieces.append([BodyBuilder.box(l[0]), BodyBuilder.at(l[1]), Color.WHITE])
	var mi := MeshInstance3D.new()
	mi.mesh = BodyBuilder.merge(pieces)
	mi.material_override = white
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Red: malla con la parte de arriba siguiendo la caída real (0,914 m en el centro, 1,07 m en los postes).
func _build_net() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 32
	for i in n:
		var x0 := lerpf(-Court.POST_X, Court.POST_X, float(i) / n)
		var x1 := lerpf(-Court.POST_X, Court.POST_X, float(i + 1) / n)
		var h0 := Court.net_height(x0)
		var h1 := Court.net_height(x1)
		var u0 := (x0 + Court.POST_X) / 0.05
		var u1 := (x1 + Court.POST_X) / 0.05
		st.set_normal(Vector3.BACK)
		for v in [[x0, 0.0, u0, 0.0], [x1, 0.0, u1, 0.0], [x1, h1, u1, h1 / 0.05], [x0, 0.0, u0, 0.0], [x1, h1, u1, h1 / 0.05], [x0, h0, u0, h0 / 0.05]]:
			st.set_uv(Vector2(v[2], v[3]))
			st.add_vertex(Vector3(v[0], v[1], 0))
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_texture = _net_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	mi.material_override = m
	add_child(mi)
	# cinta blanca de arriba
	var tape := []
	for i in n:
		var x0 := lerpf(-Court.POST_X, Court.POST_X, float(i) / n)
		var x1 := lerpf(-Court.POST_X, Court.POST_X, float(i + 1) / n)
		var c := Vector3((x0 + x1) / 2, (Court.net_height(x0) + Court.net_height(x1)) / 2 - 0.03, 0)
		var ang := atan2(Court.net_height(x1) - Court.net_height(x0), x1 - x0)
		tape.append([BodyBuilder.box(Vector3(x1 - x0 + 0.01, 0.06, 0.012)), BodyBuilder.at(c, Vector3(0, 0, ang)), Color.WHITE])
	tape.append([BodyBuilder.box(Vector3(0.05, Court.NET_CENTER, 0.014)), BodyBuilder.at(Vector3(0, Court.NET_CENTER / 2, 0)), Color.WHITE])  # cinta central
	var tm := MeshInstance3D.new()
	tm.mesh = BodyBuilder.merge(tape)
	tm.material_override = Mats.plain(Color(0.97, 0.97, 0.97), 0.8)
	add_child(tm)
	# postes
	var post_mat := Mats.plain(Color(0.12, 0.3, 0.18), 0.5, 0.3)
	for s in [-1.0, 1.0]:
		var p := MeshInstance3D.new()
		p.mesh = BodyBuilder.cylinder(0.04, Court.NET_POST + 0.04, 12)
		p.position = Vector3(s * Court.POST_X, (Court.NET_POST + 0.04) / 2, 0)
		p.material_override = post_mat
		add_child(p)
	# el jugador no puede cruzar la red (pared invisible a lo ancho del recinto)
	var wall := _body(Vector3(0, 1.0, 0))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(Court.WALL_X * 2, 2.0, 0.3)
	cs.shape = bs
	wall.add_child(cs)


static func _net_texture() -> Texture2D:
	var img := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var on := x < 3 or y < 3
			img.set_pixel(x, y, Color(0.08, 0.08, 0.08, 1.0) if on else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_walls() -> void:
	var green := Mats.textured("fabricgray", Color(0.12, 0.32, 0.2), 1.5, 1.0)
	var board := Mats.plain(Color(0.1, 0.28, 0.17), 0.8)
	for s in [-1.0, 1.0]:
		# fondos: lona verde alta
		_box(self, Vector3(Court.WALL_X * 2, 3.2, 0.12), Vector3(0, 1.6, s * (Court.WALL_Z + 0.06)), green, true)
		# laterales: vallas bajas delante de las gradas
		_box(self, Vector3(0.12, 1.1, Court.WALL_Z * 2), Vector3(s * (Court.WALL_X + 0.06), 0.55, 0), board, true)
		var l := Label3D.new()
		l.text = "TENIS VR"
		l.font_size = 220
		l.pixel_size = 0.01
		l.modulate = Color(0.95, 0.95, 0.9)
		l.position = Vector3(0, 1.7, s * Court.WALL_Z - s * 0.02)
		l.rotation.y = 0.0 if s < 0 else PI
		add_child(l)


func _build_stands() -> void:
	var concrete := Mats.textured("concrete034", Color(0.85, 0.84, 0.82), 0.5, 1.0)
	var people_xf: Array[Transform3D] = []
	var colors: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tiers := 8
	# laterales (a lo largo de X) y fondos (a lo largo de Z)
	for side in [[Vector3(1, 0, 0), Court.WALL_X + 0.6, Court.WALL_Z], [Vector3(-1, 0, 0), Court.WALL_X + 0.6, Court.WALL_Z],
			[Vector3(0, 0, 1), Court.WALL_Z + 0.8, Court.WALL_X], [Vector3(0, 0, -1), Court.WALL_Z + 0.8, Court.WALL_X]]:
		var out: Vector3 = side[0]
		var start: float = side[1]
		var half_len: float = side[2]
		var along := Vector3(out.z, 0, out.x).abs()
		for t in tiers:
			var d := start + t * 0.85
			var y := 0.5 + t * 0.55
			var c := out * (d + 0.42) + Vector3.UP * (y / 2.0)
			var size := along * (half_len * 2 + t * 1.7) + out.abs() * 0.85 + Vector3.UP * y
			_box(self, size, c, concrete, false, t == tiers - 1)
			# espectadores en esta fila
			var count := int((half_len * 2 + t * 1.7) / 0.62)
			for k in count:
				if rng.randf() < 0.12:
					continue
				var a := -half_len - t * 0.85 + (k + 0.5) * 0.62
				var h := rng.randf_range(0.92, 1.04)
				var pp := out * (d + 0.4) + along * a + Vector3.UP * (y + 0.9 * h)
				people_xf.append(Transform3D(Basis.looking_at(out).scaled(Vector3.ONE * h * 0.85), pp))
				colors.append(Color((rng.randi() % 8 + 0.5) / 8.0, rng.randf_range(0.05, 0.95), rng.randf_range(0.75, 1.0), rng.randf()))
	_crowd_mat = ShaderMaterial.new()
	_crowd_mat.shader = _crowd_shader()
	_crowd_mat.set_shader_parameter("atlas", load("res://assets/textures/crowd_atlas.png"))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.05, 2.1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = people_xf.size()
	for i in people_xf.size():
		mm.set_instance_transform(i, people_xf[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _crowd_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Público con impostores (atlas del proyecto de gladiadores, mismo modelo base). Se anima en la GPU.
func _crowd_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float excite = 0.0;
varying vec2 cell;
varying float shade;
void vertex() {
	float phase = COLOR.a * 6.2831;
	float idle = sin(TIME * 1.3 + phase) * 0.012;
	float jump = abs(sin(TIME * 8.0 + phase)) * 0.12 * excite;
	VERTEX.y += idle + jump;
	float up = step(COLOR.g, excite * 0.7);
	cell = vec2(floor(COLOR.r * 8.0), min(up, 1.0));
	shade = COLOR.b;
}
void fragment() {
	vec4 t = texture(atlas, (UV + cell) / vec2(8.0, 2.0));
	if (t.a < 0.5) {
		discard;
	}
	ALBEDO = t.rgb * shade * 0.95;
}
"""
	return s


## Silla del juez junto a la red y el juez sentado (sigue la bola con la cabeza).
func _build_umpire() -> void:
	var x := Court.POST_X + 1.1
	var wood := Mats.plain(Color(0.15, 0.32, 0.2), 0.6, 0.1)
	var chair := Node3D.new()
	chair.position = Vector3(x, 0, 0)
	chair.rotation.y = PI / 2  # mira hacia la pista (-X)
	add_child(chair)
	for lx in [-0.35, 0.35]:
		for lz in [-0.35, 0.35]:
			_box(chair, Vector3(0.06, 1.9, 0.06), Vector3(lx, 0.95, lz), wood)
	_box(chair, Vector3(0.8, 0.08, 0.8), Vector3(0, 1.9, 0), wood)
	_box(chair, Vector3(0.8, 0.6, 0.06), Vector3(0, 2.2, 0.38), wood)
	_box(chair, Vector3(0.5, 1.8, 0.06), Vector3(0.62, 0.9, 0.1), wood)  # escalera
	var ump := Node3D.new()
	ump.position = Vector3(0, 1.94 - 0.92, 0.05)
	chair.add_child(ump)
	for pname in BodyParts.PARTS:
		var mesh := BodyParts.get_mesh(3, pname)
		var pivot := Node3D.new()
		pivot.position = mesh.get_meta("pivot", Vector3.ZERO)
		ump.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		pivot.add_child(mi)
		match pname:
			"leg_l", "leg_r":
				pivot.rotation.x = 1.45  # sentado
			"arm_l", "arm_r":
				pivot.rotation = Vector3(0.5, 0, float(mesh.get_meta("splay", 0.0)) * 0.6)
			"head":
				_umpire_head = pivot
	_umpire_call = Label3D.new()
	_umpire_call.font_size = 64
	_umpire_call.pixel_size = 0.005
	_umpire_call.outline_size = 14
	_umpire_call.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_umpire_call.position = Vector3(x, 3.4, 0)
	add_child(_umpire_call)


func _build_benches() -> void:
	var bench := Mats.textured("tablewood", Color(0.9, 0.8, 0.7), 1.0, 1.0)
	for z in [-2.2, 2.2]:
		_box(self, Vector3(0.5, 0.45, 1.6), Vector3(Court.WALL_X - 0.6, 0.225, z), bench)
		_box(self, Vector3(0.08, 0.6, 1.6), Vector3(Court.WALL_X - 0.38, 0.75, z), bench)
	# toallas y botellas para dar vida
	_box(self, Vector3(0.3, 0.03, 0.45), Vector3(Court.WALL_X - 0.6, 0.465, 2.0), Mats.plain(Color(0.95, 0.95, 0.95), 1.0))
	var bottle := MeshInstance3D.new()
	bottle.mesh = BodyBuilder.cylinder(0.035, 0.22, 10)
	bottle.position = Vector3(Court.WALL_X - 0.6, 0.56, 2.6)
	bottle.material_override = Mats.plain(Color(0.3, 0.6, 0.95), 0.2)
	add_child(bottle)


## Marcador grande al fondo, detrás del rival, visible desde tu lado de la pista.
func _build_scoreboard() -> void:
	var z := -(Court.WALL_Z + 3.5)
	var y := 6.6
	_box(self, Vector3(7.5, 3.0, 0.3), Vector3(0, y, z - 0.2), Mats.plain(Color(0.05, 0.08, 0.06), 0.6))
	_box(self, Vector3(0.25, y, 0.25), Vector3(-3.0, y / 2, z - 0.4), Mats.metal())
	_box(self, Vector3(0.25, y, 0.25), Vector3(3.0, y / 2, z - 0.4), Mats.metal())
	_board = {"names": [], "games": [], "points": []}
	for i in 2:
		var row_y := y + 0.6 - i * 0.9
		_board.names.append(_board_label(Vector3(-3.4, row_y, z), 0))
		_board.games.append(_board_label(Vector3(1.0, row_y, z), 0))
		_board.points.append(_board_label(Vector3(2.8, row_y, z), 1, Color(1, 0.85, 0.2)))
	_board.speed = _board_label(Vector3(0, y - 1.15, z), 1, Color(0.5, 0.9, 1.0), 48)


func _board_label(pos: Vector3, align: int, color := Color(0.95, 0.95, 0.95), size := 80) -> Label3D:
	var l := Label3D.new()
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if align == 0 else HORIZONTAL_ALIGNMENT_CENTER
	l.modulate = color
	l.position = pos + Vector3(0, 0, 0.01)
	add_child(l)
	return l


## Murmullo del público (ruido filtrado generado). Baja antes del saque.
func _build_murmur() -> void:
	const RATE := 22050
	var n := RATE * 4
	var data := PackedByteArray()
	data.resize(n * 2)
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		y1 += (randf_range(-1, 1) - y1) * 0.08
		y2 += (y1 - y2) * 0.3
		var t := float(i) / RATE
		var swell := 0.8 + 0.2 * sin(t * TAU * 0.5)
		data.encode_s16(i * 2, int(clampf(y2 * 3.0 * swell, -1, 1) * 18000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	_murmur = AudioStreamPlayer.new()
	_murmur.stream = w
	_murmur.volume_db = -20.0
	_murmur.autoplay = true
	add_child(_murmur)
