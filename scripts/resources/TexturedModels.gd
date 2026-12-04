class_name TexturedModels
## Modelos realistas (OBJ + texturas, pacotes CC0 do Nobiax/Yughues) e grama procedural.
## Cada modelo é carregado uma vez, recebe a escala certa (os arquivos estão em cm)
## e o material do jogo (shader de vegetação com vento, ou PBR padrão para rochas).

const MODELS_DIR := "res://assets/models/"
const FOLIAGE_SHADER := preload("res://shaders/foliage.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")

## sway = altura (m) em que o balanço do vento chega ao máximo; wind = intensidade.
const MATERIALS := {
	"palm": {"albedo": "palms/diffuse.tga", "normal": "palms/normal.tga", "kind": "foliage", "sway": 8.0, "wind": 0.07},
	"shrub_01": {"albedo": "shrubs/diffuse_01.tga", "normal": "shrubs/normal_01.tga", "kind": "foliage", "sway": 2.0, "wind": 0.12},
	"shrub_02": {"albedo": "shrubs/diffuse_02.tga", "normal": "shrubs/normal_02.tga", "kind": "foliage", "sway": 1.2, "wind": 0.12},
	"shrub_03": {"albedo": "shrubs/diffuse_03.tga", "normal": "shrubs/normal_03.tga", "kind": "foliage", "sway": 2.3, "wind": 0.12},
	"shrub_04": {"albedo": "shrubs/diffuse_04.tga", "normal": "shrubs/normal_04.tga", "kind": "foliage", "sway": 2.0, "wind": 0.12},
	"shrub_05": {"albedo": "shrubs/diffuse_05.tga", "normal": "shrubs/normal_05.tga", "kind": "foliage", "sway": 1.4, "wind": 0.12},
	"plant": {"albedo": "plant/diffuse.tga", "normal": "plant/normal.tga", "kind": "foliage", "sway": 1.3, "wind": 0.14},
	"rock": {"albedo": "rocks/diffuse.tga", "normal": "rocks/normal.tga", "kind": "standard"},
}

static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}
static var _grass_material: ShaderMaterial


static func get_material(key: String) -> Material:
	if _materials.has(key):
		return _materials[key]
	var def: Dictionary = MATERIALS[key]
	var albedo := load(MODELS_DIR + str(def["albedo"])) as Texture2D
	var normal := load(MODELS_DIR + str(def["normal"])) as Texture2D
	var mat: Material
	if str(def["kind"]) == "foliage":
		var sm := ShaderMaterial.new()
		sm.shader = FOLIAGE_SHADER
		sm.set_shader_parameter("albedo_tex", albedo)
		sm.set_shader_parameter("normal_tex", normal)
		sm.set_shader_parameter("sway_height", float(def["sway"]))
		sm.set_shader_parameter("wind_strength", float(def["wind"]))
		mat = sm
	else:
		var std := StandardMaterial3D.new()
		std.albedo_texture = albedo
		std.normal_enabled = true
		std.normal_texture = normal
		std.roughness = 0.88
		std.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat = std
	_materials[key] = mat
	return mat


## Malha do OBJ com escala aplicada e o material do jogo. null se o arquivo faltar.
static func get_mesh(path: String, scale: Vector3, mat_key: String) -> ArrayMesh:
	var key := "%s|%s|%s" % [path, scale, mat_key]
	if _meshes.has(key):
		return _meshes[key]
	var src := load(MODELS_DIR + path) as Mesh
	if src == null:
		push_error("Modelo não encontrado: " + MODELS_DIR + path)
		return null
	var out := ArrayMesh.new()
	var inv := Vector3(1.0 / scale.x, 1.0 / scale.y, 1.0 / scale.z)
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			verts[i] = verts[i] * scale
		arrays[Mesh.ARRAY_VERTEX] = verts
		if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in normals.size():
				normals[i] = (normals[i] * inv).normalized()
			arrays[Mesh.ARRAY_NORMAL] = normals
		if arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
			var tan: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			for i in range(0, tan.size(), 4):
				var t := (Vector3(tan[i], tan[i + 1], tan[i + 2]) * scale).normalized()
				tan[i] = t.x
				tan[i + 1] = t.y
				tan[i + 2] = t.z
			arrays[Mesh.ARRAY_TANGENT] = tan
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, get_material(mat_key))
	_meshes[key] = out
	return out


# --- Grama procedural -------------------------------------------------------------

static func get_grass_material() -> ShaderMaterial:
	if _grass_material == null:
		_grass_material = ShaderMaterial.new()
		_grass_material.shader = GRASS_SHADER
	return _grass_material


## Tufo de grama: ~16 lâminas afinando até a ponta, 2 segmentos (levemente curvadas).
## Variantes 0–2: grama (verde, viçosa, um pouco seca). 3–4: grama com flores (amarelas/brancas).
## COLOR.r = altura relativa; COLOR.g = secura (ou tipo de flor); COLOR.b = 1 nas flores.
static func get_grass_mesh(variant: int) -> ArrayMesh:
	var key := "grass|%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9137 + variant * 101
	var dryness: float = [0.0, 0.2, 0.75, 0.1, 0.1][variant % 5]
	var flowers := variant >= 3
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var blades := 16
	for b in blades:
		var ang := rng.randf_range(0.0, TAU)
		var dist := sqrt(rng.randf()) * 0.38
		var root := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var facing := rng.randf_range(0.0, TAU)
		var side := Vector3(cos(facing), 0.0, sin(facing))
		var outward := Vector3(root.x, 0.0, root.z).normalized() if dist > 0.01 else Vector3.ZERO
		var height := rng.randf_range(0.22, 0.6) * (0.7 + 0.6 * (1.0 - dist / 0.38))
		var width := rng.randf_range(0.03, 0.055)
		var lean := outward * height * rng.randf_range(0.15, 0.45)
		var mid := root + Vector3(0.0, height * 0.55, 0.0) + lean * 0.35
		var tip := root + Vector3(0.0, height, 0.0) + lean
		var n := side.cross(Vector3.UP).normalized()
		var g := dryness * rng.randf_range(0.5, 1.0)
		var bl := root - side * width
		var br := root + side * width
		var ml := mid - side * width * 0.65
		var mr := mid + side * width * 0.65
		for v in [bl, br, mr, bl, mr, ml, ml, mr, tip]:
			verts.append(v)
			normals.append(n)
			var hgt: float = clampf((v as Vector3).y / height, 0.0, 1.0)
			colors.append(Color(hgt, g, 0.0, 1.0))
		# flores: duas pequenas pétalas cruzadas na ponta de algumas lâminas
		if flowers and b % 3 == 0:
			var kind := 0.0 if variant == 3 else 1.0
			var c := tip + Vector3(0.0, 0.02, 0.0)
			var r := 0.045
			for axis in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
				var ax: Vector3 = axis
				var p0 := c - ax * r - Vector3(0, r, 0)
				var p1 := c + ax * r - Vector3(0, r, 0)
				var p2 := c + ax * r + Vector3(0, r, 0)
				var p3 := c - ax * r + Vector3(0, r, 0)
				for v in [p0, p1, p2, p0, p2, p3]:
					verts.append(v)
					normals.append(Vector3.UP)
					colors.append(Color(1.0, kind, 1.0, 1.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, get_grass_material())
	_meshes[key] = mesh
	return mesh
