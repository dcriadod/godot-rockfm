class_name BodyParts
extends RefCounted
## Partes del cuerpo de los tenistas (mallas horneadas con tools/bake_players.gd) y su ropa.

const MESH_DIR := "res://assets/meshes/"
const PARTS := ["head", "torso", "arm_l", "arm_r", "leg_l", "leg_r"]

## 0-2: rivales; 3: juez de silla.
static func palette(kind: int) -> Dictionary:
	match kind:
		0:
			return {"shirt": Color(0.85, 0.2, 0.15), "shorts": Color(0.95, 0.95, 0.95), "socks": Color(0.97, 0.97, 0.97),
				"shoes": Color(0.95, 0.95, 0.95), "band": Color(0.85, 0.2, 0.15), "trim": Color(0.95, 0.95, 0.95)}
		1:
			return {"shirt": Color(0.15, 0.35, 0.8), "shorts": Color(0.1, 0.14, 0.3), "socks": Color(0.97, 0.97, 0.97),
				"shoes": Color(0.2, 0.2, 0.25), "band": Color(0.97, 0.97, 0.97), "trim": Color(0.95, 0.8, 0.2)}
		2:
			return {"shirt": Color(0.1, 0.1, 0.11), "shorts": Color(0.1, 0.1, 0.11), "socks": Color(0.12, 0.12, 0.12),
				"shoes": Color(0.92, 0.6, 0.1), "band": Color(0.92, 0.6, 0.1), "trim": Color(0.92, 0.6, 0.1)}
	return {"shirt": Color(0.1, 0.13, 0.25), "shorts": Color(0.75, 0.72, 0.66), "socks": Color(0.2, 0.2, 0.2),
		"shoes": Color(0.12, 0.1, 0.08), "band": Color(0.1, 0.13, 0.25), "trim": Color(0.85, 0.85, 0.85)}


static func mesh_path(kind: int, part: String) -> String:
	return "%splayer_%d_%s.res" % [MESH_DIR, kind, part]


static func get_mesh(kind: int, part: String) -> ArrayMesh:
	var path := mesh_path(kind, part)
	if ResourceLoader.exists(path):
		return load(path)
	push_warning("Malla sin hornear: %s (ejecuta tools/bake_players.gd)" % path)
	var m := ArrayMesh.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 0.3, 0.2)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	return m
