class_name TerrainChunk
extends Node3D
## Um pedaço (chunk) de 64 x 64 m do terreno.
## Malha suave (normais calculadas pelo gradiente do relevo) com pesos de textura
## por vértice: r = areia, g = grama, b = chão de floresta, a = rocha.
## O shader terrain.gdshader mistura as texturas PBR a partir desses pesos.
## A colisão só entra na física quando o jogador está por perto.

var coord := Vector2i.ZERO
var mesh_instance: MeshInstance3D
var is_land := false
var _body: StaticBody3D
var _physics_active := false


func build(gen: WorldGenerator, cx: int, cz: int, material: Material) -> void:
	coord = Vector2i(cx, cz)
	var cells: int = WorldGenerator.CHUNK_CELLS
	var cell: float = WorldGenerator.CELL
	var grid: int = WorldGenerator.GRID
	var gx0 := cx * cells
	var gz0 := cz * cells
	position = Vector3(gx0 * cell - WorldGenerator.HALF, 0.0, gz0 * cell - WorldGenerator.HALF)

	var max_h := -INF
	for j in cells + 1:
		for i in cells + 1:
			max_h = maxf(max_h, gen.heights[(gz0 + j) * grid + gx0 + i])
	is_land = max_h > -0.5
	# chunks de mar profundo usam resolução 4x menor
	var step := 1 if max_h > -5.0 else 4
	var n := cells / step + 1

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv2 := PackedVector2Array()
	verts.resize(n * n)
	normals.resize(n * n)
	colors.resize(n * n)
	uv2.resize(n * n)
	for j in n:
		for i in n:
			var ga := gx0 + i * step
			var gb := gz0 + j * step
			var h := gen.grid_height(ga, gb)
			var k := j * n + i
			verts[k] = Vector3(i * step * cell, h, j * step * cell)
			var dx := (gen.grid_height(ga + 1, gb) - gen.grid_height(ga - 1, gb)) / (2.0 * cell)
			var dz := (gen.grid_height(ga, gb + 1) - gen.grid_height(ga, gb - 1)) / (2.0 * cell)
			var nrm := Vector3(-dx, 1.0, -dz).normalized()
			normals[k] = nrm
			var layers := terrain_layers(gen, ga, gb, h, nrm.y)
			colors[k] = Color(layers[0], layers[1], layers[2], layers[3])
			uv2[k] = Vector2(layers[4], layers[5])

	var indices := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			# mesma triangulação usada em WorldGenerator.height_at()
			indices.append_array(PackedInt32Array([a, b, d, a, d, c]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_land else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)

	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for k in indices.size():
		faces[k] = verts[indices[k]]
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = shape
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_child(col)


## Pesos dos 6 materiais num ponto da grade:
## [areia, grama, solo de floresta, rocha, terra, cascalho].
## Considera altura, inclinação, umidade, bioma e manchas de clareira (contínuo, sem bordas duras).
static func terrain_layers(gen: WorldGenerator, gx: int, gz: int, h: float, up: float) -> PackedFloat32Array:
	var cgx := clampi(gx, 0, WorldGenerator.GRID - 1)
	var cgz := clampi(gz, 0, WorldGenerator.GRID - 1)
	var idx := cgz * WorldGenerator.GRID + cgx
	var m: float = gen.moisture[idx]
	var biome: int = gen.biomes[idx]
	var x := cgx * WorldGenerator.CELL - WorldGenerator.HALF
	var z := cgz * WorldGenerator.CELL - WorldGenerator.HALF
	var meadow := gen.meadow_at(x, z)

	var sand := 1.0 - smoothstep(1.4, 2.6, h)
	if biome == WorldGenerator.Biome.LAKE_SHORE and h > 1.0:
		sand *= 0.15
	var rock := 1.0 - smoothstep(0.66, 0.84, up)
	if biome == WorldGenerator.Biome.MOUNTAIN:
		rock = maxf(rock, 0.55)
	rock *= 1.0 - sand * 0.7
	# cascalho: encostas moderadas, áreas rochosas e o pé das montanhas
	var gravel := (1.0 - smoothstep(0.8, 0.92, up)) * (1.0 - rock) * 0.8
	if biome == WorldGenerator.Biome.ROCKY:
		gravel = maxf(gravel, 0.6)
	gravel *= 1.0 - sand
	var land := (1.0 - sand) * (1.0 - rock) * (1.0 - gravel)
	# chão de floresta onde é úmido; terra batida em clareiras secas
	var forest := smoothstep(-0.15, 0.3, m)
	var dirt := (1.0 - smoothstep(0.12, 0.32, meadow)) * (1.0 - forest * 0.6) * 0.8
	var grass := land * (1.0 - forest) * (1.0 - dirt)
	var floor_w := land * forest * (1.0 - dirt * 0.5)
	return PackedFloat32Array([sand, grass, floor_w, rock, land * dirt, gravel])


## Pesos no formato antigo (areia, grama, floresta, rocha) — usado pela decoração.
static func terrain_weights(gen: WorldGenerator, gx: int, gz: int, h: float, up: float) -> Color:
	var l := terrain_layers(gen, gx, gz, h, up)
	return Color(l[0], l[1], l[2], l[3])


func set_physics_active(active: bool) -> void:
	if active == _physics_active:
		return
	_physics_active = active
	if active:
		add_child(_body)
	else:
		remove_child(_body)


func set_view_distance(distance: float) -> void:
	if mesh_instance:
		mesh_instance.visibility_range_end = distance + WorldGenerator.CHUNK_SIZE
		mesh_instance.visibility_range_end_margin = 16.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if is_instance_valid(_body) and _body.get_parent() == null:
			_body.free()
