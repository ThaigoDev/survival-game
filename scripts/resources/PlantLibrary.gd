class_name PlantLibrary
## Vegetação da floresta temperada:
## árvores do "Various Forest Assets Pack" (tools/blender/build_trees.py -> .glb, com LOD),
## arbustos e samambaias gerados proceduralmente (tools/plants.py -> .glb),
## folhagem em cartões com texturas próprias (tools/textures.py) e casca PBR da Poly Haven.
## Cada .glb tem a superfície "bark" (casca) e/ou "leaves" (folhagem); aqui recebem
## os materiais do jogo (shaders com vento) de acordo com a espécie.

const MODELS := "res://assets/models/trees/"
const FOLIAGE := "res://assets/textures/foliage/"
const BARK := "res://assets/textures/bark/"
const LEAF_SHADER := preload("res://shaders/tree_leaves.gdshader")
const BARK_SHADER := preload("res://shaders/bark.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")

## wind = deslocamento máximo (m) nas pontas.
## As árvores vêm do "Various Forest Assets Pack" (dariiiii, CC BY 4.0 — ver CREDITS.md),
## com texturas próprias em assets/textures/trees/ (caminhos começando com "trees/").
const SPECIES := {
	"oak": {"leaves": "trees/OakBranchAtlas_leaves.png", "bark": "trees/OakBark", "wind": 0.3},
	"maple": {"leaves": "trees/MapleBranchAtlas_leaves.png", "bark": "trees/MapleBark", "wind": 0.3},
	"ash": {"leaves": "trees/AshBranchAtlas_leaves.png", "bark": "trees/AshBark", "wind": 0.34},
	"birch": {"leaves": "trees/BirchBranchAtlas_leaves.png", "bark": "trees/BirchBark", "wind": 0.42},
	"fir": {"leaves": "trees/BranchMat_leaves.png", "bark": "trees/BarkMat", "wind": 0.2},
	"pine": {"leaves": "trees/BranchMat_leaves.png", "bark": "trees/BarkMat", "wind": 0.22, "leaf_tint": Color(1.05, 1.05, 0.97)},
	"beech": {"leaves": "leaves_beech.png", "bark": "bark_brown_02", "wind": 0.32, "leaf_tint": Color(1.0, 1.0, 0.95)},
	"bush": {"leaves": "leaves_bush.png", "bark": "bark_brown_02", "wind": 0.1, "leaf_tint": Color(1.0, 1.0, 1.0)},
	"fern": {"leaves": "fern.png", "bark": "bark_brown_02", "wind": 0.07, "leaf_tint": Color(1.0, 1.0, 1.0)},
}

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}
static var _grass_materials: Array[ShaderMaterial] = []


## Malha da planta com os materiais da espécie. null se o arquivo não existir.
static func get_mesh(file: String, species: String) -> ArrayMesh:
	var key := file + "|" + species
	if _meshes.has(key):
		return _meshes[key]
	var src := _load_mesh(MODELS + file)
	if src == null:
		return null
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
		var src_mat := src.surface_get_material(s)
		var mat_name := "leaves" if src.get_surface_count() == 1 else "bark"
		if src_mat != null and src_mat.resource_name != "":
			mat_name = src_mat.resource_name
		out.surface_set_material(s, PropLibrary.material_for(mat_name, species))
	_meshes[key] = out
	return out


## Tufo de grama/flores: a mesma malha cruzada com texturas diferentes.
static func get_grass_mesh(texture_file: String) -> ArrayMesh:
	var key := "grass|" + texture_file
	if _meshes.has(key):
		return _meshes[key]
	var src := _load_mesh(MODELS + "grass_cross.glb")
	if src == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	mat.set_shader_parameter("albedo_tex", load(FOLIAGE + texture_file))
	_grass_materials.append(mat)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(0))
	out.surface_set_material(0, mat)
	_meshes[key] = out
	return out


## Ajusta a distância em que a grama some (configuração de qualidade).
static func set_grass_distance(distance: float) -> void:
	for mat in _grass_materials:
		mat.set_shader_parameter("fade_start", distance * 0.7)
		mat.set_shader_parameter("fade_end", distance)


static func leaf_material(species: String) -> ShaderMaterial:
	var key := "leaves|" + species
	if _materials.has(key):
		return _materials[key]
	var def: Dictionary = SPECIES.get(species, SPECIES["oak"])
	var mat := ShaderMaterial.new()
	mat.shader = LEAF_SHADER
	mat.set_shader_parameter("albedo_tex", load(_tex_path(str(def["leaves"]), FOLIAGE)))
	mat.set_shader_parameter("wind_strength", float(def["wind"]))
	mat.set_shader_parameter("tint", def.get("leaf_tint", Color.WHITE))
	_materials[key] = mat
	return mat


static func bark_material(species: String) -> ShaderMaterial:
	var key := "bark|" + species
	if _materials.has(key):
		return _materials[key]
	var def: Dictionary = SPECIES.get(species, SPECIES["oak"])
	var mat := ShaderMaterial.new()
	mat.shader = BARK_SHADER
	var bark := str(def["bark"])
	if bark.begins_with("trees/"):
		var base := "res://assets/textures/" + bark
		mat.set_shader_parameter("albedo_tex", load(base + "_albedo.jpg"))
		var nor := base + "_normal.jpg"
		mat.set_shader_parameter("normal_tex", load(nor if ResourceLoader.exists(nor) else BARK + "bark_brown_02_nor_gl_1k.jpg"))
	else:
		var base := BARK + bark
		mat.set_shader_parameter("albedo_tex", load(base + "_diff_1k.jpg"))
		mat.set_shader_parameter("normal_tex", load(base + "_nor_gl_1k.jpg"))
	mat.set_shader_parameter("wind_strength", float(def["wind"]))
	mat.set_shader_parameter("tint", def.get("bark_tint", Color.WHITE))
	mat.set_shader_parameter("desaturate", float(def.get("bark_desat", 0.0)))
	_materials[key] = mat
	return mat


static func _tex_path(file: String, default_dir: String) -> String:
	return "res://assets/textures/" + file if file.begins_with("trees/") else default_dir + file


static func _load_mesh(path: String) -> Mesh:
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Modelo não encontrado: " + path)
		return null
	var root := packed.instantiate()
	var mi := _find_mesh_instance(root)
	var mesh: Mesh = mi.mesh if mi != null else null
	root.free()
	return mesh


static func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null
