class_name ResourceSpawner
## Distribui recursos de forma procedural e determinística.
## Cada chunk tem seu próprio gerador aleatório derivado da Seed do mundo e da
## coordenada do chunk; assim o mesmo mundo sempre produz as mesmas árvores,
## pedras etc., e cada recurso tem um ID estável (usado pelo save).

const SPACING := 4.0
const IDS_PER_CHUNK := 4096


static func chunk_seed(world_seed: int, cx: int, cz: int) -> int:
	return absi((world_seed * 73856093) ^ (cx * 19349663) ^ (cz * 83492791))


## Tabela de probabilidades por bioma: [[tipo, chance], ...] (chances acumulam).
## Floresta temperada: folhosas nas áreas baixas e úmidas, coníferas nas altas e rochosas.
static func table_for(biome: int, height: float) -> Array:
	var high := height > 13.0
	if biome == WorldGenerator.Biome.BEACH:
		return [["stone", 0.035], ["branch", 0.03], ["bush", 0.02], ["fern", 0.01]]
	if biome == WorldGenerator.Biome.GRASS:
		return [["conifer" if high else "tree", 0.045], ["bush", 0.05], ["berry_bush", 0.035], ["fern", 0.03],
			["stone", 0.03], ["branch", 0.03], ["boulder", 0.015]]
	if biome == WorldGenerator.Biome.FOREST:
		return [["conifer" if high else "tree", 0.2], ["tree" if high else "conifer", 0.05], ["bush", 0.07],
			["berry_bush", 0.025], ["fern", 0.09], ["mushroom", 0.03], ["branch", 0.08], ["stone", 0.02],
			["boulder", 0.012], ["log", 0.008]]
	if biome == WorldGenerator.Biome.DENSE_FOREST:
		return [["tree", 0.2], ["conifer", 0.14], ["fern", 0.14], ["bush", 0.06], ["mushroom", 0.045],
			["branch", 0.09], ["stone", 0.015], ["log", 0.012]]
	if biome == WorldGenerator.Biome.ROCKY:
		return [["boulder", 0.08], ["stone", 0.1], ["conifer", 0.05], ["bush", 0.04], ["branch", 0.02]]
	if biome == WorldGenerator.Biome.MOUNTAIN:
		return [["conifer", 0.06], ["boulder", 0.05], ["stone", 0.06]]
	if biome == WorldGenerator.Biome.LAKE_SHORE:
		return [["fern", 0.14], ["berry_bush", 0.06], ["bush", 0.06], ["tree", 0.06], ["stone", 0.03]]
	return []


static func spawn_for_chunk(gen: WorldGenerator, cx: int, cz: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = chunk_seed(gen.world_seed, cx, cz)
	var origin_x := cx * WorldGenerator.CHUNK_SIZE - WorldGenerator.HALF
	var origin_z := cz * WorldGenerator.CHUNK_SIZE - WorldGenerator.HALF
	var per_side := int(WorldGenerator.CHUNK_SIZE / SPACING)
	var base_id := (cz * WorldGenerator.CHUNKS_PER_SIDE + cx) * IDS_PER_CHUNK
	for j in per_side:
		for i in per_side:
			# todos os sorteios acontecem antes de qualquer "continue" para manter
			# a sequência aleatória idêntica entre execuções
			var x := origin_x + (i + rng.randf()) * SPACING
			var z := origin_z + (j + rng.randf()) * SPACING
			var roll := rng.randf()
			var rot := rng.randf_range(0.0, TAU)
			var scl := rng.randf_range(0.8, 1.25)
			var extra := rng.randf()
			var keep := rng.randf()
			var h := gen.height_at(x, z)
			if h < 0.35 or gen.is_in_lake(x, z):
				continue
			var type := _pick(table_for(gen.biome_at(x, z), h), roll)
			if type == "":
				continue
			# agrupamento natural: bosques densos e clareiras abertas
			if type == "tree" or type == "conifer" or type == "bush" or type == "berry_bush":
				var cluster := gen.cluster_at(x, z)
				if keep > clampf(cluster * 1.8 - 0.35, 0.06, 1.0):
					continue
			if (type == "tree" or type == "conifer" or type == "boulder" or type == "log") and gen.slope_at(x, z) > (0.35 if type == "log" else 0.75):
				continue
			# árvores jovens e antigas: escala bem variada
			if type == "tree" or type == "conifer":
				scl = 0.45 + extra * 0.25 if extra < 0.22 else 0.85 + extra * 0.4
			out.append({"id": base_id + out.size(), "type": type, "pos": Vector3(x, h, z), "rot": rot, "scale": scl})
	return out


## Decoração: grama procedural densa e arbustos tropicais grandes.
## Usa um gerador separado para não alterar a distribuição (e os IDs) dos recursos.
static func decor_for_chunk(gen: WorldGenerator, cx: int, cz: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = chunk_seed(gen.world_seed + 7919, cx, cz)
	var origin_x := cx * WorldGenerator.CHUNK_SIZE - WorldGenerator.HALF
	var origin_z := cz * WorldGenerator.CHUNK_SIZE - WorldGenerator.HALF
	# chunk sem terra firme: nada a fazer
	var center_h := gen.height_at(origin_x + WorldGenerator.CHUNK_SIZE * 0.5, origin_z + WorldGenerator.CHUNK_SIZE * 0.5)
	var any_land := center_h > 1.0
	if not any_land:
		for k in 9:
			var px := origin_x + (k % 3 + 0.5) * WorldGenerator.CHUNK_SIZE / 3.0
			var pz := origin_z + (k / 3 + 0.5) * WorldGenerator.CHUNK_SIZE / 3.0
			if gen.height_at(px, pz) > 1.0:
				any_land = true
				break
	if not any_land:
		return out

	var step := 1.15
	var per_side := int(WorldGenerator.CHUNK_SIZE / step)
	for j in per_side:
		for i in per_side:
			var x := origin_x + (i + rng.randf()) * step
			var z := origin_z + (j + rng.randf()) * step
			var roll := rng.randf()
			var rot := rng.randf_range(0.0, TAU)
			var scl := rng.randf_range(0.7, 1.35)
			var pick := rng.randi()
			var h := gen.height_at(x, z)
			if h < 1.3 or gen.is_in_lake(x, z):
				continue
			var gx := roundi((x + WorldGenerator.HALF) / WorldGenerator.CELL)
			var gz := roundi((z + WorldGenerator.HALF) / WorldGenerator.CELL)
			var up := 1.0 / sqrt(1.0 + pow(gen.slope_at(x, z), 2.0))
			var w := TerrainChunk.terrain_weights(gen, gx, gz, h, up)
			var vegetation := w.g + w.b * 0.8
			var meadow := gen.meadow_at(x, z)
			var cluster := gen.cluster_at(x, z)
			var type := ""
			# camada do solo: grama (mais densa em campos), flores em clareiras ensolaradas
			if roll < vegetation * (0.3 + 0.65 * meadow) * (1.0 - w.b * 0.45):
				type = "grass"
				if w.g > 0.45 and (pick % 100) < int(3.0 + meadow * 14.0):
					type = "flowers"
			# camada intermediária: samambaias e arbustos sob os bosques
			elif roll > 0.97 - cluster * 0.05 * w.b and w.b + w.g > 0.4 and cluster > 0.35:
				type = "undergrowth"
			if type == "":
				continue
			out.append({"type": type, "variant": pick % ResourceDefs.variant_count(type),
				"pos": Vector3(x, h - 0.03, z), "rot": rot, "scale": scl})
	return out


static func _pick(table: Array, roll: float) -> String:
	var acc := 0.0
	for entry in table:
		acc += float(entry[1])
		if roll < acc:
			return str(entry[0])
	return ""
