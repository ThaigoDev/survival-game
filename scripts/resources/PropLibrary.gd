class_name PropLibrary
## Modelos de objetos e de primeira pessoa (braço, ferramentas, fogueira, arbusto de
## frutas, cogumelos), gerados por tools/props.py. Cada superfície do .glb tem o nome
## do material (skin, sleeve, wood, stone, rope, ash, berries, cap, stem, leaves, bark)
## e recebe aqui o material do jogo — exceto quando o modelo veio do Blender com
## texturas assadas (mão, ferramentas, fogueira), que mantém o material importado.

const DIR := "res://assets/models/props/"

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


static func get_mesh(file: String, species: String = "bush") -> ArrayMesh:
	var key := file + "|" + species
	if _meshes.has(key):
		return _meshes[key]
	var packed := load(DIR + file) as PackedScene
	if packed == null:
		push_error("Modelo não encontrado: " + DIR + file)
		return null
	var root := packed.instantiate()
	var found: Array[MeshInstance3D] = []
	_collect_mesh_instances(root, found)
	if found.is_empty():
		root.free()
		return null
	var out := ArrayMesh.new()
	for mi in found:
		if mi.mesh == null:
			continue
		var xf := _relative_transform(mi, root)
		var src: Mesh = mi.mesh
		for s in src.get_surface_count():
			var arrays := src.surface_get_arrays(s)
			if not xf.is_equal_approx(Transform3D.IDENTITY):
				_transform_arrays(arrays, xf)
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var src_mat := src.surface_get_material(s)
			if src_mat == null:
				src_mat = mi.get_surface_override_material(s)
			var mat_name: String = src_mat.resource_name if src_mat != null else ""
			out.surface_set_material(out.get_surface_count() - 1, _surface_material(src_mat, mat_name, species))
	root.free()
	_meshes[key] = out
	return out


## Modelos feitos no Blender já trazem cor e normal map assadas: usa o material importado
## (ajustado); superfícies sem textura recebem o material do jogo pelo nome.
static func _surface_material(src_mat: Material, mat_name: String, species: String) -> Material:
	var base_src := src_mat as BaseMaterial3D
	if base_src == null or base_src.albedo_texture == null:
		return material_for(mat_name, species)
	var cache_key := "baked:" + mat_name
	if _materials.has(cache_key):
		return _materials[cache_key]
	var m := base_src.duplicate() as StandardMaterial3D
	m.metallic = 0.0
	m.metallic_specular = 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if mat_name == "skin":
		m.roughness = 0.55
		m.rim_enabled = true
		m.rim = 0.15
		m.rim_tint = 0.6
	else:
		m.roughness = 0.88
	_materials[cache_key] = m
	return m


static func _collect_mesh_instances(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_mesh_instances(child, out)


static func _relative_transform(node: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


static func _transform_arrays(arrays: Array, xf: Transform3D) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] = xf * verts[i]
	arrays[Mesh.ARRAY_VERTEX] = verts
	var nb := xf.basis.inverse().transposed()
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in normals.size():
			normals[i] = (nb * normals[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0, tangents.size(), 4):
			var t := (xf.basis * Vector3(tangents[i], tangents[i + 1], tangents[i + 2])).normalized()
			tangents[i] = t.x
			tangents[i + 1] = t.y
			tangents[i + 2] = t.z
		arrays[Mesh.ARRAY_TANGENT] = tangents


## Material do jogo para um nome de superfície.
static func material_for(mat_name: String, species: String = "bush") -> Material:
	if mat_name.begins_with("leaves"):
		return PlantLibrary.leaf_material(species)
	if mat_name.begins_with("bark"):
		return PlantLibrary.bark_material(species)
	if _materials.has(mat_name):
		return _materials[mat_name]
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	match mat_name:
		"skin":
			m.albedo_color = Color(0.80, 0.58, 0.45)
			m.roughness = 0.6
			m.rim_enabled = true
			m.rim = 0.2
		"sleeve":
			m.albedo_color = Color(0.32, 0.37, 0.40)
			m.roughness = 1.0
		"wood":
			m.albedo_texture = load("res://assets/textures/bark/bark_brown_02_diff_1k.jpg")
			m.albedo_color = Color(1.15, 1.05, 0.95)
			m.uv1_scale = Vector3(1.0, 2.0, 1.0)
		"stone":
			m.albedo_texture = load("res://assets/textures/terrain/rock_face_03_diff_1k.jpg")
			m.normal_enabled = true
			m.normal_texture = load("res://assets/textures/terrain/rock_face_03_nor_gl_1k.jpg")
			m.uv1_scale = Vector3(0.6, 0.6, 0.6)
			m.albedo_color = Color(1.15, 1.15, 1.12)
		"rope":
			m.albedo_color = Color(0.70, 0.58, 0.36)
			m.roughness = 1.0
		"ash":
			m.albedo_color = Color(0.10, 0.08, 0.07)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.35, 0.08)
			m.emission_energy_multiplier = 0.6
		"berries":
			m.albedo_color = Color(0.62, 0.04, 0.10)
			m.roughness = 0.3
		"cap":
			m.albedo_color = Color(0.55, 0.36, 0.22)
		"stem":
			m.albedo_color = Color(0.90, 0.86, 0.78)
		_:
			m.albedo_color = Color(0.7, 0.7, 0.7)
	_materials[mat_name] = m
	return m
