class_name ModelLibrary
## Carrega modelos .glb (Kenney Nature Kit) e os "assa" numa malha única:
## - todas as partes do modelo são juntadas numa só superfície;
## - a cor de cada material vira cor de vértice (repintada com a paleta do jogo).
## Resultado: 1 draw call por variante de modelo por chunk no MultiMesh,
## mesmo que o modelo original tenha 2–3 materiais.

const MODEL_DIR := "res://assets/models/nature/"

## Paleta tropical aplicada pelo nome do material do Kenney.
const PALETTE := {
	"leafsGreen": Color(0.27, 0.55, 0.20),
	"grass": Color(0.38, 0.60, 0.22),
	"woodBark": Color(0.47, 0.32, 0.20),
	"woodInner": Color(0.80, 0.65, 0.44),
	"dirt": Color(0.50, 0.46, 0.40),
	"stone": Color(0.60, 0.60, 0.57),
	"_defaultMat": Color(0.86, 0.82, 0.72),
	"colorRed": Color(0.82, 0.24, 0.22),
	"colorYellow": Color(0.95, 0.78, 0.22),
	"colorPurple": Color(0.58, 0.36, 0.74),
	"colorTan": Color(0.78, 0.64, 0.46),
}

static var _cache: Dictionary = {}


## Malha assada do arquivo, com escala aplicada. Retorna null se o arquivo não existir.
static func get_mesh(file: String, scale: Vector3) -> ArrayMesh:
	var key := "%s|%s" % [file, scale]
	if _cache.has(key):
		return _cache[key]
	var packed := load(MODEL_DIR + file) as PackedScene
	if packed == null:
		push_error("Modelo não encontrado: " + MODEL_DIR + file)
		return null
	var root := packed.instantiate()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	_collect(root, Transform3D(Basis.from_scale(scale), Vector3.ZERO), verts, normals, colors)
	root.free()

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, ResourceMeshes.get_material())
	_cache[key] = mesh
	return mesh


static func _collect(node: Node, parent_xf: Transform3D, verts: PackedVector3Array,
		normals: PackedVector3Array, colors: PackedColorArray) -> void:
	var xf := parent_xf
	var n3 := node as Node3D
	if n3 != null:
		xf = parent_xf * n3.transform
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		var normal_basis := xf.basis.inverse().transposed()
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var pv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var pn := PackedVector3Array()
			if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
				pn = arrays[Mesh.ARRAY_NORMAL]
			var idx := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
				idx = arrays[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx.resize(pv.size())
				for k in pv.size():
					idx[k] = k
			var col := _surface_color(mi, s)
			var has_normals := pn.size() == pv.size()
			for k in range(0, idx.size() - 2, 3):
				var ia := idx[k]
				var ib := idx[k + 1]
				var ic := idx[k + 2]
				var a := xf * pv[ia]
				var b := xf * pv[ib]
				var c := xf * pv[ic]
				var face := (c - a).cross(b - a).normalized()
				verts.append(a)
				verts.append(b)
				verts.append(c)
				for v in [ia, ib, ic]:
					if has_normals:
						normals.append((normal_basis * pn[v]).normalized())
					else:
						normals.append(face)
					colors.append(col)
	for child in node.get_children():
		_collect(child, xf, verts, normals, colors)


static func _surface_color(mi: MeshInstance3D, surface: int) -> Color:
	var mat := mi.get_active_material(surface)
	if mat == null:
		return PALETTE["_defaultMat"]
	var mat_name := mat.resource_name
	for key in PALETTE.keys():
		if mat_name.begins_with(key):
			return PALETTE[key]
	var base := mat as BaseMaterial3D
	if base != null:
		return base.albedo_color
	return Color.WHITE
