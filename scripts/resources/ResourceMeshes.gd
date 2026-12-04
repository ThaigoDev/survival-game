class_name ResourceMeshes
## Malhas low poly dos recursos, geradas por código a partir de primitivas
## (sem arquivos de modelo). Cada tipo vira UMA malha com UMA superfície e cor
## por vértice -> um único draw call por MultiMesh.

static var _cache: Dictionary = {}
static var _material: StandardMaterial3D


static func get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.95
	return _material


static func get_mesh(type: String) -> Mesh:
	if _cache.has(type):
		return _cache[type]
	var b := _Builder.new()
	match type:
		"tree":
			_tree(b)
		"palm":
			_palm(b)
		"boulder":
			_rock(b, 1.0, 1.3, 0.35, 0.25)
		"stone":
			_rock(b, 0.2, 0.22, 0.07, 0.3)
		"branch":
			_branch(b)
		"bush":
			_bush(b)
		"coconut":
			_coconut(b, Vector3(0.0, 0.12, 0.0))
	var mesh := b.build()
	mesh.surface_set_material(0, get_material())
	_cache[type] = mesh
	return mesh


static func _cyl(top: float, bottom: float, height: float, segments: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = segments
	c.rings = 0
	return c


static func _sphere(radius: float, height: float, segments: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = height
	s.radial_segments = segments
	s.rings = rings
	return s


static func _tree(b: _Builder) -> void:
	b.add_prim(_cyl(0.16, 0.28, 3.2, 6), Transform3D(Basis(), Vector3(0.0, 1.6, 0.0)), Color(0.40, 0.28, 0.18))
	b.add_prim(_sphere(1.7, 2.6, 7, 3), Transform3D(Basis(), Vector3(0.0, 3.9, 0.0)), Color(0.22, 0.46, 0.18), 0.2)
	b.add_prim(_sphere(1.15, 1.8, 6, 3), Transform3D(Basis(), Vector3(0.35, 5.0, -0.2)), Color(0.29, 0.55, 0.21), 0.2)


static func _palm(b: _Builder) -> void:
	var top := Vector3.ZERO
	for s in 4:
		var basis := Basis(Vector3(0.0, 0.0, 1.0), -0.07 * s)
		var center := top + basis * Vector3(0.0, 0.7, 0.0)
		var col := Color(0.56, 0.43, 0.29) if s % 2 == 0 else Color(0.48, 0.36, 0.24)
		b.add_prim(_cyl(0.15, 0.2, 1.42, 5), Transform3D(basis, center), col)
		top += basis * Vector3(0.0, 1.4, 0.0)
	for k in 7:
		var leaf := BoxMesh.new()
		leaf.size = Vector3(0.5, 0.05, 2.7)
		var yaw := TAU * k / 7.0
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.38)
		var center := top + basis * Vector3(0.0, 0.0, 1.25)
		var col := Color(0.24, 0.55, 0.20) if k % 2 == 0 else Color(0.30, 0.60, 0.22)
		b.add_prim(leaf, Transform3D(basis, center), col)
	_coconut(b, top + Vector3(0.15, -0.2, 0.1))
	_coconut(b, top + Vector3(-0.15, -0.22, 0.05))


static func _rock(b: _Builder, radius: float, height: float, y: float, jitter: float) -> void:
	var segs := 7 if radius > 0.5 else 5
	b.add_prim(_sphere(radius, height, segs, 3), Transform3D(Basis(), Vector3(0.0, y, 0.0)), Color(0.52, 0.51, 0.48), jitter)


static func _branch(b: _Builder) -> void:
	var lying := Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)
	b.add_prim(_cyl(0.035, 0.05, 1.3, 4), Transform3D(lying, Vector3(0.0, 0.05, 0.0)), Color(0.46, 0.33, 0.21))
	var twig := Basis(Vector3.UP, 0.6) * lying
	b.add_prim(_cyl(0.02, 0.03, 0.5, 4), Transform3D(twig, Vector3(0.25, 0.05, 0.12)), Color(0.50, 0.37, 0.24))


static func _bush(b: _Builder) -> void:
	b.add_prim(_sphere(0.5, 0.7, 6, 2), Transform3D(Basis(), Vector3(0.0, 0.3, 0.0)), Color(0.38, 0.56, 0.22), 0.15)
	b.add_prim(_sphere(0.38, 0.55, 6, 2), Transform3D(Basis(), Vector3(0.4, 0.25, 0.2)), Color(0.44, 0.60, 0.24), 0.15)
	b.add_prim(_sphere(0.34, 0.5, 6, 2), Transform3D(Basis(), Vector3(-0.3, 0.22, -0.3)), Color(0.40, 0.58, 0.22), 0.15)
	for k in 5:
		var blade := BoxMesh.new()
		blade.size = Vector3(0.05, 0.9, 0.05)
		var basis := Basis(Vector3.UP, TAU * k / 5.0) * Basis(Vector3.RIGHT, 0.35)
		b.add_prim(blade, Transform3D(basis, Vector3(0.0, 0.45, 0.0) + basis * Vector3(0.0, 0.1, 0.0)), Color(0.72, 0.74, 0.40))


static func _coconut(b: _Builder, pos: Vector3) -> void:
	b.add_prim(_sphere(0.14, 0.26, 6, 3), Transform3D(Basis(), pos), Color(0.38, 0.25, 0.12))


## Junta várias primitivas numa malha única, com normais de face (visual flat/low poly).
class _Builder:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func add_prim(prim: PrimitiveMesh, xf: Transform3D, color: Color, jitter: float = 0.0) -> void:
		var arrays := prim.get_mesh_arrays()
		var pv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for k in range(0, idx.size(), 3):
			var ia := idx[k]
			var ib := idx[k + 1]
			var ic := idx[k + 2]
			var a := xf * _jit(pv[ia], jitter)
			var b := xf * _jit(pv[ib], jitter)
			var c := xf * _jit(pv[ic], jitter)
			var n := (c - a).cross(b - a)
			var reference := xf.basis * (pn[ia] + pn[ib] + pn[ic])
			if n.dot(reference) < 0.0:
				n = -n
			n = n.normalized()
			verts.append(a)
			verts.append(b)
			verts.append(c)
			for q in 3:
				normals.append(n)
				colors.append(color)

	## Deformação determinística pela posição (vértices repetidos na costura
	## recebem o mesmo deslocamento, então a malha não abre buracos).
	func _jit(v: Vector3, amount: float) -> Vector3:
		if amount <= 0.0:
			return v
		var h := sin(v.x * 12.9898 + v.y * 78.233 + v.z * 37.719) * 43758.5453
		var f := h - floorf(h)
		return v * (1.0 + (f - 0.5) * amount)

	func build() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
