extends SceneTree
## Hornea los gladiadores a partir del modelo base CC0 "Universal Base Characters" de Quaternius
## (assets_src/ubc, fuera del proyecto exportado). Solo se ejecuta en el PC:
##   godot --headless --xr-mode off --path . --script tools/bake_ubc.gd
## Pasos: pone el esqueleto en pose (brazos abajo, puños cerrados), aplica el skinning en CPU,
## corta la malla en las 6 partes del gladiador (cabeza, torso, brazos, piernas), añade el equipo
## (casco, faldón, cinturón, brazales, sandalias, arma) y guarda cada parte en res://assets/meshes/.
## Cada malla guarda en metadatos su pivote ("pivot"), la inclinación del brazo ("splay")
## y la posición del puño ("grip").

const B := preload("res://scripts/enemy/body_builder.gd")
const A := preload("res://scripts/enemy/gladiator_anatomy.gd")
const SRC := "res://assets_src/ubc/"
const TEX := "res://assets/models/ubc/"
const OUT := "res://assets/meshes/"

const ARM_DROP := 76.0  # grados que bajan los brazos desde la pose en T
const FINGER_CURL := 80.0
const FLIP := Basis(Vector3.UP, PI)  # el modelo mira a +Z; los enemigos miran a -Z

var _mats := {}
var _arm_drop := ARM_DROP


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_make_materials()
	var body := _pose_file("Superhero_Male_FullBody.gltf")
	var extras := [_pose_file("Hair_Buzzed.gltf"), _pose_file("Hair_Beard.gltf")]
	var bones: Dictionary = body.bones
	var frames := _frames(bones)
	var total := 0
	for kind in [0, 1, 2, 3]:
		var sources: Array = [body]
		if kind == 1 or kind == 3:
			sources.append_array(extras)  # pelo y barba
		elif kind == 2:
			sources.append(extras[0])  # solo pelo
		for part in A.PARTS:
			var fr: Dictionary = frames[part]
			var mesh := ArrayMesh.new()
			var local_verts := PackedVector3Array()
			for mat_name in ["skin", "hair", "eyes"]:
				var arrays := _collect(sources, part, mat_name, fr.xf)
				if arrays.is_empty():
					continue
				local_verts.append_array(arrays[Mesh.ARRAY_VERTEX])
				var st := SurfaceTool.new()
				st.create_from_arrays(arrays)
				st.generate_tangents()
				st.commit(mesh)
				mesh.surface_set_material(mesh.get_surface_count() - 1, _mats["%s_%d" % [mat_name, kind]] if mat_name == "skin" else _mats[mat_name])
			var gear := _gear(kind, part, local_verts, fr, bones)
			for g in ["cloth", "metal"]:
				if gear[g].is_empty():
					continue
				var gm := B.merge(gear[g])
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, gm.surface_get_arrays(0))
				mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[g])
			mesh.set_meta("pivot", fr.pivot)
			mesh.set_meta("splay", fr.splay)
			if fr.has("grip"):
				mesh.set_meta("grip", fr.grip)
			var tris := 0
			for s in mesh.get_surface_count():
				tris += mesh.surface_get_array_index_len(s) / 3
			total += tris
			var err := ResourceSaver.save(mesh, A.mesh_path(kind, part), ResourceSaver.FLAG_COMPRESS)
			print("%s tipo %d %-6s %6d tri  pivote %s  aabb %s" % ["OK  " if err == OK else "FAIL", kind, part, tris, fr.pivot, mesh.get_aabb()])
	print("total: %d triángulos (cuatro tipos de gladiador)" % total)
	_bake_spectators()
	quit()


## Espectadores de cuerpo entero (para renderizar los impostores del público con tools/bake_crowd.gd):
## pose 0 brazos abajo, pose 1 brazos en alto; con y sin barba. La túnica sale en blanco para teñirla.
func _bake_spectators() -> void:
	for pose in [0, 1]:
		_arm_drop = ARM_DROP if pose == 0 else -76.0
		var body := _pose_file("Superhero_Male_FullBody.gltf")
		var buzz := _pose_file("Hair_Buzzed.gltf")
		var beard := _pose_file("Hair_Beard.gltf")
		for with_beard in [false, true]:
			var sources: Array = [body, buzz]
			if with_beard:
				sources.append(beard)
			var mesh := ArrayMesh.new()
			for mat_name in ["skin", "hair", "eyes"]:
				var arrays := _collect(sources, "", mat_name, Transform3D())
				if arrays.is_empty():
					continue
				var st := SurfaceTool.new()
				st.create_from_arrays(arrays)
				st.generate_tangents()
				st.commit(mesh)
				mesh.surface_set_material(mesh.get_surface_count() - 1, _mats["skin_0"] if mat_name == "skin" else _mats[mat_name])
			var torso: PackedVector3Array = _collect([body], "torso", "skin", Transform3D())[Mesh.ARRAY_VERTEX]
			var hip := _band(torso, 0.86, 0.98)
			var chest := _band(torso, 1.2, 1.4)
			var white := Color(0.92, 0.92, 0.92)
			var tunic := [
				[B.cylinder(1.0, 0.45, 20), B.at(Vector3(hip.c.x, 0.86, hip.c.z), Vector3.ZERO, Vector3(hip.h.x * 1.18, 1, hip.h.y * 1.25)), white],
				[B.cylinder(1.0, 0.3, 20), B.at(Vector3(chest.c.x, 1.23, chest.c.z), Vector3.ZERO, Vector3(chest.h.x * 1.04, 1, chest.h.y * 1.1)), white],
				# pliegue de toga sobre el hombro izquierdo
				[B.box(Vector3(0.13, 0.62, chest.h.y * 2.3)), B.at(Vector3(-0.06, 1.3, chest.c.z), Vector3(0, 0, -0.55)), white.darkened(0.08)],
			]
			var tm := B.merge(tunic)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tm.surface_get_arrays(0))
			mesh.surface_set_material(mesh.get_surface_count() - 1, _mats["cloth"])
			var path := OUT + "spectator_%d_%d.res" % [pose, int(with_beard)]
			print("espectador ", path, " ", ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS))
	_arm_drop = ARM_DROP


# ================================================================ materiales

func _tex(f: String) -> Texture2D:
	return load(TEX + f)


func _make_materials() -> void:
	var tints := [Color(0.86, 0.74, 0.64), Color(0.78, 0.7, 0.64), Color(0.92, 0.8, 0.7), Color(0.74, 0.64, 0.56)]
	for kind in 4:
		var m := StandardMaterial3D.new()
		m.resource_name = "skin_%d" % kind
		m.albedo_texture = _tex("T_Superhero_Male_Dark.png")
		m.albedo_color = tints[kind]
		m.normal_enabled = true
		m.normal_texture = _tex("T_Superhero_Male_Normal.png")
		m.roughness_texture = _tex("T_Superhero_Male_Roughness.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = 1.0
		m.rim_enabled = true
		m.rim = 0.12
		m.rim_tint = 0.6
		_mats["skin_%d" % kind] = _save(m)
	var hair := StandardMaterial3D.new()
	hair.resource_name = "hair"
	hair.albedo_texture = _tex("T_Hair_1_BaseColor.png")
	hair.albedo_color = Color(0.22, 0.15, 0.1)
	hair.normal_enabled = true
	hair.normal_texture = _tex("T_Hair_1_Normal.png")
	hair.roughness = 0.85
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["hair"] = _save(hair)
	var eyes := StandardMaterial3D.new()
	eyes.resource_name = "eyes"
	eyes.albedo_texture = _tex("T_Eye_Brown.png")
	eyes.roughness = 0.25
	_mats["eyes"] = _save(eyes)
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "cloth"
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = 0.85
	_mats["cloth"] = _save(cloth)
	var metal := StandardMaterial3D.new()
	metal.resource_name = "metal"
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.metallic = 0.75
	metal.roughness = 0.35
	_mats["metal"] = _save(metal)


func _save(m: Material) -> Material:
	var path := OUT + "mat_%s.tres" % m.resource_name
	ResourceSaver.save(m, path)
	return load(path)


# ===================================================================== pose

func _part_of(bone: String) -> String:
	if bone == "Head" or bone.begins_with("neck"):
		return "head"
	if bone.begins_with("clavicle"):
		return "torso"
	var side := ""
	if bone.ends_with("_l"):
		side = "l"
	elif bone.ends_with("_r"):
		side = "r"
	if side == "":
		return "torso"
	for k in ["thigh", "calf", "foot", "ball"]:
		if bone.begins_with(k):
			return "leg_" + side
	return "arm_" + side


## Giro local que se añade a cada hueso (en el espacio del modelo original: mira a +Z, izquierda en +X).
func _adjust(bone: String, rest_global: Transform3D) -> Basis:
	var side := 1.0 if bone.ends_with("_l") else -1.0
	var angle := 0.0
	if bone.begins_with("upperarm"):
		angle = -_arm_drop * side
	elif bone.begins_with("index") or bone.begins_with("middle") or bone.begins_with("ring") or bone.begins_with("pinky"):
		if not bone.contains("leaf"):
			angle = -FINGER_CURL * side
	elif bone.begins_with("thumb_02") or bone.begins_with("thumb_03"):
		angle = -40.0 * side
	if angle == 0.0:
		return Basis()
	var axis := (rest_global.basis.inverse() * Vector3(0, 0, 1)).normalized()
	return Basis(axis, deg_to_rad(angle))


func _posed(sk: Skeleton3D, b: int, cache: Dictionary) -> Transform3D:
	if cache.has(b):
		return cache[b]
	var l := sk.get_bone_rest(b)
	l = Transform3D(l.basis * _adjust(sk.get_bone_name(b), sk.get_bone_global_rest(b)), l.origin)
	var parent := sk.get_bone_parent(b)
	var g := l if parent < 0 else _posed(sk, parent, cache) * l
	cache[b] = g
	return g


## Carga un glTF, lo pone en pose y devuelve sus superficies ya deformadas en espacio de juego.
func _pose_file(file: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(SRC + file), state)
	assert(err == OK, "no se pudo leer " + file)
	var scene := doc.generate_scene(state)
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var skx := _rel(sk, scene)
	var cache := {}
	var bones := {}
	for b in sk.get_bone_count():
		bones[sk.get_bone_name(b)] = FLIP * (skx * _posed(sk, b, cache)).origin
	var surfaces := []
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var skin := mi.skin
		var bind_xf: Array[Transform3D] = []
		var bind_part := PackedStringArray()
		for i in skin.get_bind_count():
			var bone := skin.get_bind_bone(i)
			if bone < 0:
				bone = sk.find_bone(skin.get_bind_name(i))
			bind_xf.append(skx * _posed(sk, bone, cache) * skin.get_bind_pose(i))
			bind_part.append(_part_of(sk.get_bone_name(bone)))
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bi.size() / v.size()
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			var parts := PackedStringArray()
			for i in v.size():
				var p := Vector3.ZERO
				var nn := Vector3.ZERO
				var wsum := 0.0
				var score := {}
				for k in per:
					var w := bw[i * per + k]
					if w <= 0.0:
						continue
					var xf := bind_xf[bi[i * per + k]]
					p += (xf * v[i]) * w
					nn += (xf.basis * n[i]) * w
					wsum += w
					var pname := bind_part[bi[i * per + k]]
					score[pname] = float(score.get(pname, 0.0)) + w
				var best := "torso"
				var best_w := -1.0
				for key in score:
					if float(score[key]) > best_w:
						best_w = score[key]
						best = key
				pv.append(FLIP * (p / maxf(wsum, 1e-6)))
				pn.append((FLIP * nn).normalized())
				parts.append(best)
			var mat_name := "skin"
			var src_mat := mi.mesh.surface_get_material(s)
			if src_mat and src_mat.resource_name.contains("Hair"):
				mat_name = "hair"
			elif src_mat and src_mat.resource_name.contains("Eye"):
				mat_name = "eyes"
			surfaces.append({"mat": mat_name, "v": pv, "n": pn, "uv": arr[Mesh.ARRAY_TEX_UV],
				"i": arr[Mesh.ARRAY_INDEX], "part": parts})
	scene.free()
	return {"bones": bones, "surfaces": surfaces}


## Transformación de un nodo relativa a la raíz de la escena (sin necesidad de estar en el árbol).
func _rel(n: Node3D, top: Node) -> Transform3D:
	var xf := Transform3D()
	var cur: Node = n
	while cur != top and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Marco local de cada parte: pivote de giro y orientación (los brazos quedan apuntando a -Y).
func _frames(bones: Dictionary) -> Dictionary:
	var out := {}
	out["torso"] = {"pivot": Vector3.ZERO, "splay": 0.0, "xf": Transform3D()}
	var neck: Vector3 = bones["neck_01"]
	out["head"] = {"pivot": neck, "splay": 0.0, "xf": Transform3D(Basis(), -neck)}
	for s in ["l", "r"]:
		var thigh: Vector3 = bones["thigh_" + s]
		out["leg_" + s] = {"pivot": thigh, "splay": 0.0, "xf": Transform3D(Basis(), -thigh)}
		var sh: Vector3 = bones["upperarm_" + s]
		var hand: Vector3 = bones["hand_" + s]
		var d := (hand - sh).normalized()
		var splay := atan2(d.x, -d.y)
		var basis := Basis(Vector3(0, 0, 1), splay)  # basis * (0,-1,0) = d
		var xf := Transform3D(basis.inverse(), Vector3.ZERO) * Transform3D(Basis(), -sh)
		out["arm_" + s] = {"pivot": sh, "splay": splay, "xf": xf,
			"grip": xf * hand + Vector3(0, -0.075, 0)}
	return out


## Junta los triángulos de una parte y material, ya en el marco local de la parte.
func _collect(sources: Array, part: String, mat_name: String, xf: Transform3D) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for src in sources:
		for surf in src.surfaces:
			if surf.mat != mat_name:
				continue
			var parts: PackedStringArray = surf.part
			var idx: PackedInt32Array = surf.i
			var v: PackedVector3Array = surf.v
			var n: PackedVector3Array = surf.n
			var uv: PackedVector2Array = surf.uv
			var remap := {}
			for t in range(0, idx.size(), 3):
				var a := parts[idx[t]]
				var b := parts[idx[t + 1]]
				var c := parts[idx[t + 2]]
				var tri_part := a if (a == b or a == c) else (b if b == c else a)
				if part != "" and tri_part != part:
					continue
				for k in 3:
					var vi := idx[t + k]
					if not remap.has(vi):
						remap[vi] = verts.size()
						verts.append(xf * v[vi])
						normals.append((xf.basis * n[vi]).normalized())
						uvs.append(uv[vi])
					indices.append(remap[vi])
	if indices.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


# ==================================================================== equipo

## Sección de la malla entre dos alturas (eje Y local): centro y semiejes en X/Z.
func _band(verts: PackedVector3Array, y0: float, y1: float) -> Dictionary:
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for p in verts:
		if p.y >= y0 and p.y <= y1:
			mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.z))
			mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.z))
	if mn.x > mx.x:
		push_warning("sección vacía entre %.2f y %.2f" % [y0, y1])
		return {"c": Vector3(0, (y0 + y1) * 0.5, 0), "h": Vector2(0.08, 0.08)}
	var c2 := (mn + mx) * 0.5
	return {"c": Vector3(c2.x, (y0 + y1) * 0.5, c2.y), "h": (mx - mn) * 0.5}


## Cilindro elíptico ajustado a una sección del cuerpo.
func _ring(verts: PackedVector3Array, y0: float, y1: float, grow: float, col: Color, height := -1.0) -> Array:
	var band := _band(verts, y0, y1)
	var h: Vector2 = band.h * grow
	var hh := (y1 - y0) if height < 0.0 else height
	return [B.cylinder(1.0, 1.0, 20), B.at(band.c, Vector3.ZERO, Vector3(h.x, hh, h.y)), col]


func _gear(kind: int, part: String, verts: PackedVector3Array, fr: Dictionary, bones: Dictionary) -> Dictionary:
	var c := A.palette(kind)
	var cloth := []
	var metal := []
	var piv: Vector3 = fr.pivot
	match part:
		"head":
			if kind == 2:
				# gorro de cuero
				var sk := _band(verts, 0.2, 0.29)
				var tp := -1e9
				for p in verts:
					tp = maxf(tp, p.y)
				cloth.append([B.sphere(1.0, 16, true), B.at(Vector3(sk.c.x, 0.215, sk.c.z), Vector3.ZERO, Vector3(sk.h.x * 1.12, (tp - 0.215) * 1.12, sk.h.y * 1.1)), c.leather])
			if kind == 0:
				# casco: cúpula ajustada al cráneo, aro, carrilleras, cubrenuca y cimera
				var skull := _band(verts, 0.2, 0.29)
				var top := -1e9
				for p in verts:
					top = maxf(top, p.y)
				var base_y := 0.195
				var cen := Vector3(skull.c.x, base_y, skull.c.z)
				var hx: float = skull.h.x * 1.18
				var hz: float = skull.h.y * 1.16
				var hy: float = (top - base_y) * 1.25
				metal.append([B.sphere(1.0, 20, true), B.at(cen, Vector3.ZERO, Vector3(hx, hy, hz)), c.metal])
				metal.append([B.cylinder(1.0, 0.028, 20), B.at(cen, Vector3.ZERO, Vector3(hx * 1.04, 1, hz * 1.04)), c.metal.darkened(0.2)])
				for s in [-1.0, 1.0]:
					metal.append([B.box(Vector3(0.018, 0.09, 0.07)), B.at(cen + Vector3(s * hx * 0.97, -0.05, -hz * 0.25), Vector3(0, 0, s * 0.1)), c.metal])
				metal.append([B.box(Vector3(hx * 1.6, 0.025, 0.05)), B.at(cen + Vector3(0, -0.012, hz * 0.95), Vector3(0.5, 0, 0)), c.metal])
				cloth.append([B.box(Vector3(0.03, 0.09, hz * 2.2)), B.at(cen + Vector3(0, hy + 0.035, 0.0)), c.crest])
				metal.append([B.box(Vector3(0.02, 0.04, hz * 1.9)), B.at(cen + Vector3(0, hy - 0.005, 0.0)), c.metal])
		"torso":
			var hip := _band(verts, 0.86, 0.98)
			var hh: Vector2 = hip.h
			# faldón y cinturón
			cloth.append([B.cylinder(1.0, 0.26, 24), B.at(Vector3(hip.c.x, 0.85, hip.c.z), Vector3.ZERO, Vector3(hh.x * 1.12, 1, hh.y * 1.2)), c.tunic])
			cloth.append(_ring(verts, 0.98, 1.06, 1.1, c.leather))
			var belt := _band(verts, 0.98, 1.06)
			metal.append([B.box(Vector3(0.075, 0.07, 0.02)), B.at(Vector3(0, 1.02, belt.c.z - belt.h.y * 1.1)), c.metal])
			cloth.append([B.box(Vector3(0.13, 0.24, 0.02)), B.at(Vector3(0, 0.84, hip.c.z - hh.y * 1.22)), c.tunic.darkened(0.25)])
			# correa cruzada
			var chest := _band(verts, 1.25, 1.38)
			cloth.append([B.box(Vector3(0.04, 0.5, chest.h.y * 2.06)), B.at(Vector3(0, 1.24, chest.c.z), Vector3(0, 0, 0.7)), c.leather])
			# hombrera en el hombro del arma
			if kind == 2:
				# arquero: carcaj a la espalda con flechas, sin hombrera
				var back := Vector3(0.08, 1.3, chest.c.z + chest.h.y * 1.25)
				cloth.append([B.cylinder(0.055, 0.5, 10), B.at(back, Vector3(0, 0, -0.35)), c.leather])
				for i in 4:
					cloth.append([B.cylinder(0.006, 0.2, 4), B.at(back + Vector3(-0.1 + i * 0.02, 0.3, (i % 2) * 0.02 - 0.01), Vector3(0, 0, -0.35)), Color(0.85, 0.8, 0.7)])
			else:
				# hombrera; el reciario la lleva en el hombro izquierdo
				var s := -1.0 if kind == 3 else 1.0
				var sh: Vector3 = bones["upperarm_l" if kind == 3 else "upperarm_r"]
				metal.append([B.sphere(0.12, 16, true), B.at(sh + Vector3(-0.01 * s, 0.045, 0), Vector3(0, 0, -0.45 * s), Vector3(1.0, 0.9, 1.15)), c.metal])
		"arm_l", "arm_r":
			cloth.append(_ring(verts, -0.47, -0.36, 1.12, c.leather))
			metal.append(_ring(verts, -0.37, -0.35, 1.18, c.metal, 0.02))
			if part == "arm_r":
				for y in [-0.08, -0.15, -0.22]:
					metal.append(_ring(verts, y - 0.02, y + 0.02, 1.15, c.metal, 0.04))
				var grip: Vector3 = fr.grip
				var off := grip - Vector3(0, -0.66, 0)
				for pc in A.weapon(kind):
					var xf: Transform3D = pc[1]
					var piece := [pc[0], Transform3D(xf.basis, xf.origin + off), pc[2]]
					if (pc[2] as Color).is_equal_approx(Color(0.8, 0.82, 0.85)) or (pc[2] as Color).is_equal_approx(Color(0.5, 0.5, 0.5)) or (pc[2] as Color).is_equal_approx(c.metal):
						metal.append(piece)
					else:
						cloth.append(piece)
		"leg_l", "leg_r":
			var ground := -piv.y
			var foot := _band(verts, ground, ground + 0.035)
			cloth.append([B.box(Vector3(foot.h.x * 2.2, 0.022, foot.h.y * 2.1)), B.at(Vector3(foot.c.x, ground + 0.006, foot.c.z)), c.leather])
			cloth.append(_ring(verts, ground + 0.1, ground + 0.13, 1.1, c.leather))
			cloth.append(_ring(verts, ground + 0.17, ground + 0.19, 1.1, c.leather))
			if part == "leg_l" and kind <= 1:
				metal.append(_ring(verts, ground + 0.24, ground + 0.5, 1.15, c.metal))
	return {"cloth": cloth, "metal": metal}
