class_name PropLibrary
## Modelos de objetos e de primeira pessoa (braço, ferramentas, fogueira, arbusto de
## frutas, cogumelos), gerados por tools/props.py. Cada superfície do .glb tem o nome
## do material (skin, sleeve, wood, stone, rope, ash, berries, cap, stem, leaves, bark)
## e recebe aqui o material do jogo.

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
	var mi := _find_mesh_instance(root)
	if mi == null or mi.mesh == null:
		root.free()
		return null
	var src: Mesh = mi.mesh
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
		var mat_name := ""
		var src_mat := src.surface_get_material(s)
		if src_mat != null:
			mat_name = src_mat.resource_name
		var base_src := src_mat as BaseMaterial3D
		if mat_name == "skin" and base_src != null and base_src.albedo_texture != null:
			# a mão modelada no Blender já traz a textura de pele assada
			var skin := base_src.duplicate() as StandardMaterial3D
			skin.roughness = 0.55
			skin.rim_enabled = true
			skin.rim = 0.15
			out.surface_set_material(s, skin)
		else:
			out.surface_set_material(s, material_for(mat_name, species))
	root.free()
	_meshes[key] = out
	return out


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


static func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null
