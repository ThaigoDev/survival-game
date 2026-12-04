class_name ChunkManager
extends Node3D
## Cria os chunks de terreno e de recursos e controla quais estão ativos.
## - Visual: todos existem, mas cada um some além da distância de visão
##   (visibility range = LOD/culling barato e compatível com PCs modestos).
## - Física: apenas os chunks próximos ao jogador têm colisão no mundo.

const TERRAIN_ACTIVE_RADIUS := 2
const RESOURCE_ACTIVE_RADIUS := 1

var gen: WorldGenerator
var terrain_chunks: Dictionary = {}   # Vector2i -> TerrainChunk
var resource_chunks: Dictionary = {}  # Vector2i -> ResourceChunk
var _terrain_material: Material
var _last_center := Vector2i(-9999, -9999)


func build_all(p_gen: WorldGenerator, harvested: Dictionary, tree: SceneTree, progress: Callable) -> void:
	gen = p_gen
	_terrain_material = make_terrain_material()
	var n: int = WorldGenerator.CHUNKS_PER_SIDE
	var total := n * n
	var done := 0
	for cz in n:
		for cx in n:
			var key := Vector2i(cx, cz)
			var tc := TerrainChunk.new()
			add_child(tc)
			tc.build(gen, cx, cz, _terrain_material)
			terrain_chunks[key] = tc
			var spawns := ResourceSpawner.spawn_for_chunk(gen, cx, cz)
			var decor := ResourceSpawner.decor_for_chunk(gen, cx, cz)
			if not spawns.is_empty() or not decor.is_empty():
				var rc := ResourceChunk.new()
				add_child(rc)
				rc.build(key, spawns, decor, harvested)
				resource_chunks[key] = rc
			done += 1
			if done % 4 == 0:
				progress.call(float(done) / total)
				await tree.process_frame
	progress.call(1.0)


const TERRAIN_TEX := "res://assets/textures/terrain/"
const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")


static func make_terrain_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	# camada -> [textura preferida, textura reserva caso o arquivo falte]
	var layers := {
		"sand": ["coast_sand_01", "coast_sand_01"],
		"grass": ["leafy_grass", "leafy_grass"],
		"forest": ["brown_mud_leaves_01", "forrest_ground_01"],
		"rock": ["rock_face_03", "rock_face_03"],
		"dirt": ["forest_ground_04", "forrest_ground_01"],
		"gravel": ["rocky_trail", "rock_face_03"],
	}
	for key in layers:
		var names: Array = layers[key]
		var tex_name := str(names[0])
		if not ResourceLoader.exists(TERRAIN_TEX + tex_name + "_diff_1k.jpg"):
			tex_name = str(names[1])
		mat.set_shader_parameter(key + "_albedo", load(TERRAIN_TEX + tex_name + "_diff_1k.jpg"))
		mat.set_shader_parameter(key + "_normal", load(TERRAIN_TEX + tex_name + "_nor_gl_1k.jpg"))
	return mat


func chunk_coord_of(p: Vector3) -> Vector2i:
	return Vector2i(
		int(floor((p.x + WorldGenerator.HALF) / WorldGenerator.CHUNK_SIZE)),
		int(floor((p.z + WorldGenerator.HALF) / WorldGenerator.CHUNK_SIZE)))


## Liga a física dos chunks próximos e desliga a dos distantes.
## Só faz trabalho quando o jogador muda de chunk.
func update_active(player_pos: Vector3, force: bool = false) -> void:
	var c := chunk_coord_of(player_pos)
	if c == _last_center and not force:
		return
	_last_center = c
	for key in terrain_chunks:
		var k: Vector2i = key
		var d := maxi(absi(k.x - c.x), absi(k.y - c.y))
		(terrain_chunks[k] as TerrainChunk).set_physics_active(d <= TERRAIN_ACTIVE_RADIUS)
	for key in resource_chunks:
		var k: Vector2i = key
		var d := maxi(absi(k.x - c.x), absi(k.y - c.y))
		(resource_chunks[k] as ResourceChunk).set_physics_active(d <= RESOURCE_ACTIVE_RADIUS)


func apply_view_distance(distance: float, decor_distance: float) -> void:
	for key in terrain_chunks:
		(terrain_chunks[key] as TerrainChunk).set_view_distance(distance)
	for key in resource_chunks:
		(resource_chunks[key] as ResourceChunk).set_view_distance(distance, decor_distance)


func count_resources_alive() -> int:
	var total := 0
	for key in resource_chunks:
		for e in (resource_chunks[key] as ResourceChunk).entries:
			if bool(e["alive"]):
				total += 1
	return total
