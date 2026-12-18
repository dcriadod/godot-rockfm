extends SceneTree
## Renderiza el atlas de impostores del público (res://assets/textures/crowd_atlas.png).
## Necesita ventana (no --headless) porque usa la GPU:
##   godot --xr-mode off --path . --script tools/bake_crowd.gd
## Fila 0: brazos abajo. Fila 1: brazos en alto (cuando el público se anima). 8 variantes por fila.

const CELL := Vector2i(128, 256)
const COLS := 8
const OUT := "res://assets/textures/crowd_atlas.png"
## túnica, tono de piel y barba de cada columna
const VARIANTS := [
	[Color(0.85, 0.82, 0.74), 1.0, false], [Color(0.62, 0.12, 0.1), 0.8, true],
	[Color(0.2, 0.3, 0.55), 0.95, false], [Color(0.75, 0.6, 0.25), 0.7, true],
	[Color(0.35, 0.45, 0.25), 0.9, true], [Color(0.55, 0.3, 0.5), 1.05, false],
	[Color(0.9, 0.9, 0.88), 0.75, true], [Color(0.45, 0.3, 0.18), 0.95, false],
]

var _vp: SubViewport
var _mi: MeshInstance3D
var _atlas: Image
var _cell := 0
var _wait := 0


func _initialize() -> void:
	_atlas = Image.create(CELL.x * COLS, CELL.y * 2, false, Image.FORMAT_RGBA8)
	_vp = SubViewport.new()
	_vp.size = CELL * 2  # se renderiza al doble y se reduce: bordes más limpios
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.7, 0.65)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1, 0.92, 0.82)
	sun.light_energy = 1.0
	_vp.add_child(sun)
	sun.look_at_from_position(Vector3(1.5, 3, -3), Vector3(0, 1, 0))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.1
	_vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.05, -4), Vector3(0, 1.05, 0))
	_mi = MeshInstance3D.new()
	_vp.add_child(_mi)
	_setup(0)


func _setup(i: int) -> void:
	var pose := i / COLS
	var v: Array = VARIANTS[i % COLS]
	var mesh: ArrayMesh = load("res://assets/meshes/spectator_%d_%d.res" % [pose, int(v[2])])
	_mi.mesh = mesh
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s).duplicate() as StandardMaterial3D
		if m.resource_name == "cloth":
			m.albedo_color = v[0]
		elif m.resource_name.begins_with("skin"):
			m.albedo_color = Color(0.86, 0.74, 0.64) * float(v[1])
			m.albedo_color.a = 1.0
		_mi.set_surface_override_material(s, m)
	_wait = 0


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	var col := _cell % COLS
	var row := _cell / COLS
	_atlas.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
	_cell += 1
	if _cell >= COLS * 2:
		# rellena el color de los píxeles transparentes con el vecino opaco (evita halos al filtrar)
		_atlas.fix_alpha_edges()
		print("atlas guardado: ", _atlas.save_png(ProjectSettings.globalize_path(OUT)))
		return true
	_setup(_cell)
	return false
