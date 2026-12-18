class_name BodyBuilder
extends RefCounted
## Fusiona varias primitivas en una sola malla con color por vértice.
## Así cada parte del cuerpo es una única llamada de dibujo.


## pieces: Array de [PrimitiveMesh, Transform3D, Color]
## base: geometría previa opcional {"v", "n", "c", "i"} (p. ej. la piel generada por SDF).
static func merge(pieces: Array, base: Dictionary = {}) -> ArrayMesh:
	var verts: PackedVector3Array = base.get("v", PackedVector3Array())
	var normals: PackedVector3Array = base.get("n", PackedVector3Array())
	var colors: PackedColorArray = base.get("c", PackedColorArray())
	var indices: PackedInt32Array = base.get("i", PackedInt32Array())
	var uvs := PackedVector2Array()
	uvs.resize(verts.size())
	for p in pieces:
		var mesh: PrimitiveMesh = p[0]
		var xf: Transform3D = p[1]
		var col: Color = p[2]
		var arr := mesh.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var start := verts.size()
		var nb := xf.basis.inverse().transposed()
		for i in v.size():
			verts.append(xf * v[i])
			normals.append((nb * n[i]).normalized())
			uvs.append(uv[i] if i < uv.size() else Vector2.ZERO)
			colors.append(col)
		for i in idx:
			indices.append(start + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func capsule(r: float, h: float, segs := 10) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = segs
	m.rings = 4
	return m


static func sphere(r: float, segs := 12, hemi := false) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r if hemi else r * 2.0
	m.is_hemisphere = hemi
	m.radial_segments = segs
	m.rings = 6
	return m


static func cylinder(r: float, h: float, segs := 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return m


static func at(pos: Vector3, rot := Vector3.ZERO, scale := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(scale), pos)
