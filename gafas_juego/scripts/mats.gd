extends Node
## Biblioteca de materiales compartidos (autoload "Mats").
## Compartir materiales reduce cambios de estado en la GPU de las Pico 4.

const TEX := "res://assets/textures/"

var _cache := {}


func _tex(name: String) -> Texture2D:
	for ext in [".png", ".jpg"]:
		var path: String = TEX + name + ext
		if ResourceLoader.exists(path):
			return load(path)
	return null


## Material texturizado con proyección triplanar en coordenadas de mundo.
func textured(id: String, tint := Color.WHITE, scale := 1.0, roughness := 0.9,
		metallic := 0.0, world := true) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s|%s" % [id, tint, scale, roughness, metallic, world]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(id + "_albedo")
	m.albedo_color = tint
	var n := _tex(id + "_normal")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m


func plain(color: Color, roughness := 0.8, metallic := 0.0, emission := 0.0) -> StandardMaterial3D:
	var key := "plain|%s|%s|%s|%s" % [color, roughness, metallic, emission]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_cache[key] = m
	return m


# --- atajos -------------------------------------------------------------------

func sand() -> StandardMaterial3D:
	return textured("ground054", Color(1.0, 0.92, 0.8), 0.25)

func plaster() -> StandardMaterial3D:
	return textured("plaster001", Color(0.95, 0.85, 0.7), 0.4)

func bricks() -> StandardMaterial3D:
	return textured("bricks076c", Color(0.9, 0.8, 0.7), 0.5)

func concrete() -> StandardMaterial3D:
	return textured("concrete034", Color(0.85, 0.83, 0.8), 0.6)

func wood() -> StandardMaterial3D:
	return textured("wood049", Color(0.85, 0.7, 0.55), 1.2)

func metal(tint := Color(0.35, 0.36, 0.37)) -> StandardMaterial3D:
	return textured("metal032", tint, 2.0, 0.45, 0.7)

## Tela con la textura en coordenadas locales (para ropa que se mueve).
func fabric(tint: Color) -> StandardMaterial3D:
	return textured("fabricgray", tint, 4.0, 1.0, 0.0, false)

func gun_metal() -> StandardMaterial3D:
	return textured("metal032", Color(0.3, 0.31, 0.32), 8.0, 0.35, 0.75, false)

func polymer() -> StandardMaterial3D:
	return plain(Color(0.13, 0.13, 0.12), 0.55)
