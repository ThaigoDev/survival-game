class_name WorldGenerator
extends RefCounted
## Gera a ilha proceduralmente a partir de uma Seed.
##
## Pipeline (tudo determinístico pela Seed):
##   1. Forma da ilha: falloff radial, com rotação/alongamento aleatórios e borda
##      distorcida por ruído -> cada ilha tem contorno, tamanho e proporção próprios.
##   2. Elevação: ruído FBM (colinas) + 1 a 3 montanhas com ruído "ridged".
##   3. Lagos: bacias escavadas em pontos planos do interior, com borda elevada.
##   4. Umidade: ruído independente que define a densidade das florestas.
##   5. Biomas: combinação de altura, inclinação e umidade.
##   6. Ponto de nascimento: uma praia, olhando para o interior da ilha.
##
## Os dados ficam numa grade (heights/moisture/biomes) com uma célula a cada CELL metros.

enum Biome { OCEAN, BEACH, GRASS, FOREST, DENSE_FOREST, ROCKY, MOUNTAIN, LAKE_SHORE }

const CELL := 2.0
const CHUNK_CELLS := 32
const CHUNKS_PER_SIDE := 12
const CHUNK_SIZE := CELL * CHUNK_CELLS
const WORLD_SIZE := CHUNK_SIZE * CHUNKS_PER_SIDE
const HALF := WORLD_SIZE * 0.5
const GRID := CHUNK_CELLS * CHUNKS_PER_SIDE + 1
const WATER_LEVEL := 0.0
const SEA_FLOOR := -16.0

const BIOME_NAMES := ["Oceano", "Praia", "Campo", "Floresta", "Floresta densa", "Área rochosa", "Montanha", "Margem de lago"]

var world_seed := 0
var island_radius := 220.0
var heights := PackedFloat32Array()
var moisture := PackedFloat32Array()
var biomes := PackedByteArray()
var lakes: Array[Dictionary] = []
var mountains: Array[Dictionary] = []
var spawn_point := Vector3.ZERO
var spawn_yaw := 0.0

var _rng := RandomNumberGenerator.new()
var _shape_noise: FastNoiseLite
var _base_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _ridge_noise: FastNoiseLite
var _moist_noise: FastNoiseLite
var _hill_noise: FastNoiseLite
var _cluster_noise: FastNoiseLite
var _rotation := 0.0
var _stretch := 1.0


# --- Configuração ----------------------------------------------------------

func setup(p_seed: int) -> void:
	world_seed = p_seed
	_rng.seed = p_seed
	island_radius = _rng.randf_range(165.0, 285.0)
	_rotation = _rng.randf_range(0.0, TAU)
	_stretch = _rng.randf_range(0.75, 1.3)
	_shape_noise = _make_noise(p_seed + 11, 0.006, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3, FastNoiseLite.FRACTAL_FBM)
	_base_noise = _make_noise(p_seed + 23, 0.008, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 4, FastNoiseLite.FRACTAL_FBM)
	_detail_noise = _make_noise(p_seed + 37, 0.05, FastNoiseLite.TYPE_SIMPLEX, 2, FastNoiseLite.FRACTAL_FBM)
	_ridge_noise = _make_noise(p_seed + 41, 0.012, FastNoiseLite.TYPE_SIMPLEX, 3, FastNoiseLite.FRACTAL_RIDGED)
	_moist_noise = _make_noise(p_seed + 53, 0.01, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3, FastNoiseLite.FRACTAL_FBM)
	# colinas suaves/ondulações no interior e agrupamento natural da vegetação
	_hill_noise = _make_noise(p_seed + 67, 0.022, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3, FastNoiseLite.FRACTAL_FBM)
	_cluster_noise = _make_noise(p_seed + 71, 0.018, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 2, FastNoiseLite.FRACTAL_FBM)
	_setup_mountains()
	_setup_lakes()


func _make_noise(s: int, freq: float, type: FastNoiseLite.NoiseType, octaves: int, fractal: FastNoiseLite.FractalType) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = type
	n.frequency = freq
	n.fractal_type = fractal
	n.fractal_octaves = octaves
	return n


func _setup_mountains() -> void:
	mountains.clear()
	var count := _rng.randi_range(1, 3)
	for i in count:
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(0.0, 0.45) * island_radius
		mountains.append({
			"pos": Vector2(cos(ang), sin(ang)) * dist,
			"radius": _rng.randf_range(0.25, 0.45) * island_radius,
			"height": _rng.randf_range(14.0, 34.0) / (1.0 + i * 0.5),
		})


func _setup_lakes() -> void:
	lakes.clear()
	var wanted := _rng.randi_range(1, 3)
	var attempts := 0
	while lakes.size() < wanted and attempts < 80:
		attempts += 1
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(0.1, 0.6) * island_radius
		var c := Vector2(cos(ang), sin(ang)) * dist
		var r := _rng.randf_range(7.0, 15.0)
		var depth := _rng.randf_range(1.5, 3.0)
		var h := _raw_height(c.x, c.y)
		if h < 3.0 or h > 22.0:
			continue
		var ok := true
		# o entorno precisa ser razoavelmente plano para o lago fazer sentido
		for k in 8:
			var a := TAU * k / 8.0
			var hh := _raw_height(c.x + cos(a) * r * 1.6, c.y + sin(a) * r * 1.6)
			if absf(hh - h) > 4.0 or hh < 1.5:
				ok = false
				break
		for other in lakes:
			var oc: Vector2 = other["center"]
			if c.distance_to(oc) < float(other["radius"]) + r + 40.0:
				ok = false
		if ok:
			lakes.append({"center": c, "radius": r, "level": h, "depth": depth})


# --- Funções de altura ------------------------------------------------------

## 0 = oceano aberto, 1 = interior da ilha.
func _island_factor(x: float, z: float) -> float:
	var p := Vector2(x, z).rotated(_rotation)
	p.x *= _stretch
	var d := p.length() / island_radius
	d += _shape_noise.get_noise_2d(x, z) * 0.32
	return 1.0 - smoothstep(0.5, 1.0, d)


func _raw_height(x: float, z: float) -> float:
	var land := _island_factor(x, z)
	var base := _base_noise.get_noise_2d(x, z) * 0.5 + 0.5
	var detail := _detail_noise.get_noise_2d(x, z)
	var h := 1.5 + base * 9.0 + detail * 0.8
	if not mountains.is_empty():
		var ridge := _ridge_noise.get_noise_2d(x, z) * 0.5 + 0.5
		for m in mountains:
			var mp: Vector2 = m["pos"]
			var md := Vector2(x, z).distance_to(mp) / float(m["radius"])
			if md < 1.0:
				var f := 1.0 - md * md
				h += f * f * float(m["height"]) * (0.55 + 0.45 * ridge)
	h = lerpf(SEA_FLOOR, h, land)
	# ondulações e pequenas depressões no interior (a praia continua lisa)
	if h > 2.0:
		h += _hill_noise.get_noise_2d(x, z) * 3.4 * smoothstep(2.0, 7.0, h)
	# achata a faixa logo acima do mar para formar praias suaves
	if h > 0.0 and h < 3.0:
		h = h * (0.55 + 0.15 * h)
	return h


func _final_height(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	for lake in lakes:
		var c: Vector2 = lake["center"]
		var r: float = lake["radius"]
		var t := Vector2(x, z).distance_to(c) / r
		if t >= 2.2:
			continue
		var level: float = lake["level"]
		if t < 1.0:
			h = level - float(lake["depth"]) * (1.0 - t * t)
		else:
			# margem elevada até 1.5x o raio (cobre os cantos da superfície da água)
			var rim := lerpf(level + 0.35, h, smoothstep(1.5, 2.2, t))
			h = maxf(h, rim)
	return h


func _lake_at(x: float, z: float, margin: float) -> Dictionary:
	for lake in lakes:
		var c: Vector2 = lake["center"]
		if Vector2(x, z).distance_to(c) < float(lake["radius"]) * margin:
			return lake
	return {}


func _classify(x: float, z: float, h: float, slope: float, m: float) -> int:
	if h < -0.4:
		return Biome.OCEAN
	if not _lake_at(x, z, 1.35).is_empty():
		return Biome.LAKE_SHORE
	if h < 2.2:
		return Biome.BEACH
	if slope > 0.85 or h > 27.0:
		return Biome.MOUNTAIN
	if m < -0.42:
		return Biome.ROCKY
	if m > 0.22:
		return Biome.DENSE_FOREST
	if m > -0.12:
		return Biome.FOREST
	return Biome.GRASS


# --- Geração completa -------------------------------------------------------

## Gera todas as grades. Distribui o trabalho em vários frames para a tela de
## carregamento continuar responsiva. progress recebe valores de 0 a 1.
func generate_async(tree: SceneTree, progress: Callable) -> void:
	var total := GRID * GRID
	heights.resize(total)
	moisture.resize(total)
	biomes.resize(total)
	for gz in GRID:
		var z := gz * CELL - HALF
		for gx in GRID:
			var x := gx * CELL - HALF
			var idx := gz * GRID + gx
			heights[idx] = _final_height(x, z)
			moisture[idx] = _moist_noise.get_noise_2d(x, z)
		if gz % 12 == 0:
			progress.call(float(gz) / GRID * 0.85)
			await tree.process_frame
	for gz in GRID:
		for gx in GRID:
			var idx := gz * GRID + gx
			biomes[idx] = _classify(gx * CELL - HALF, gz * CELL - HALF, heights[idx], _slope_at(gx, gz), moisture[idx])
		if gz % 48 == 0:
			progress.call(0.85 + float(gz) / GRID * 0.15)
			await tree.process_frame
	_find_spawn()
	progress.call(1.0)


func _slope_at(gx: int, gz: int) -> float:
	var x0 := maxi(gx - 1, 0)
	var x1 := mini(gx + 1, GRID - 1)
	var z0 := maxi(gz - 1, 0)
	var z1 := mini(gz + 1, GRID - 1)
	var dx := (heights[gz * GRID + x1] - heights[gz * GRID + x0]) / ((x1 - x0) * CELL)
	var dz := (heights[z1 * GRID + gx] - heights[z0 * GRID + gx]) / ((z1 - z0) * CELL)
	return sqrt(dx * dx + dz * dz)


func _find_spawn() -> void:
	for attempt in 32:
		var ang := _rng.randf_range(0.0, TAU)
		var dir := Vector2(cos(ang), sin(ang))
		var r := HALF * 0.95
		while r > 0.0:
			var p := dir * r
			if height_at(p.x, p.y) > 0.6:
				var q := dir * (r - 5.0)
				var hq := height_at(q.x, q.y)
				if hq > 0.4 and hq < 4.0:
					spawn_point = Vector3(q.x, hq + 0.5, q.y)
					spawn_yaw = atan2(q.x, q.y)
					return
				break
			r -= 2.0
	spawn_point = Vector3(0.0, height_at(0.0, 0.0) + 1.0, 0.0)
	spawn_yaw = 0.0


# --- Consultas ---------------------------------------------------------------

func grid_height(gx: int, gz: int) -> float:
	return heights[clampi(gz, 0, GRID - 1) * GRID + clampi(gx, 0, GRID - 1)]


## Altura exata da superfície do terreno (mesma triangulação da malha).
func height_at(x: float, z: float) -> float:
	var gx := clampf((x + HALF) / CELL, 0.0, GRID - 1.001)
	var gz := clampf((z + HALF) / CELL, 0.0, GRID - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var h00 := heights[iz * GRID + ix]
	var h10 := heights[iz * GRID + ix + 1]
	var h01 := heights[(iz + 1) * GRID + ix]
	var h11 := heights[(iz + 1) * GRID + ix + 1]
	if fx > fz:
		return h00 + (h10 - h00) * fx + (h11 - h10) * fz
	return h00 + (h11 - h01) * fx + (h01 - h00) * fz


func biome_at(x: float, z: float) -> int:
	var gx := clampi(roundi((x + HALF) / CELL), 0, GRID - 1)
	var gz := clampi(roundi((z + HALF) / CELL), 0, GRID - 1)
	return biomes[gz * GRID + gx]


func slope_at(x: float, z: float) -> float:
	var gx := clampi(roundi((x + HALF) / CELL), 0, GRID - 1)
	var gz := clampi(roundi((z + HALF) / CELL), 0, GRID - 1)
	return _slope_at(gx, gz)


## Nível da água no ponto: o nível do lago, se estiver dentro de um, senão o mar.
## 0..1: onde a vegetação se agrupa (bosques) ou abre clareiras.
func cluster_at(x: float, z: float) -> float:
	return clampf(_cluster_noise.get_noise_2d(x, z) * 0.75 + 0.5, 0.0, 1.0)


## 0..1: manchas de gramado mais alto/denso.
func meadow_at(x: float, z: float) -> float:
	return clampf(_cluster_noise.get_noise_2d(x * 2.7 + 500.0, z * 2.7 - 300.0) * 0.8 + 0.5, 0.0, 1.0)


func water_level_at(x: float, z: float) -> float:
	var lake := _lake_at(x, z, 1.05)
	if lake.is_empty():
		return WATER_LEVEL
	return float(lake["level"])


func is_in_lake(x: float, z: float) -> bool:
	return not _lake_at(x, z, 1.05).is_empty()


## Textura de alturas usada pelo shader da água (cor por profundidade e espuma).
func make_height_texture() -> ImageTexture:
	var img := Image.create_from_data(GRID, GRID, false, Image.FORMAT_RF, heights.to_byte_array())
	return ImageTexture.create_from_image(img)


## Mapa visto de cima para pré-visualizar a Seed no menu (não precisa de generate()).
func make_preview(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var span := WORLD_SIZE / size
	for py in size:
		for px in size:
			var x := (px + 0.5) * span - HALF
			var z := (py + 0.5) * span - HALF
			var h := _final_height(x, z)
			var col: Color
			if not _lake_at(x, z, 1.0).is_empty():
				col = Color(0.25, 0.62, 0.66)
			elif h < 0.0:
				col = Color(0.16, 0.62, 0.7).lerp(Color(0.04, 0.2, 0.36), clampf(-h / 12.0, 0.0, 1.0))
			else:
				var b := _classify(x, z, h, 0.0, _moist_noise.get_noise_2d(x, z))
				col = biome_color(b).lightened(clampf(h / 60.0, 0.0, 0.35))
			img.set_pixel(px, py, col)
	return img


func land_area_estimate() -> float:
	return PI * island_radius * island_radius / _stretch


static func biome_color(b: int) -> Color:
	match b:
		Biome.OCEAN:
			return Color(0.70, 0.62, 0.44)
		Biome.BEACH:
			return Color(0.89, 0.80, 0.58)
		Biome.GRASS:
			return Color(0.45, 0.63, 0.26)
		Biome.FOREST:
			return Color(0.33, 0.52, 0.21)
		Biome.DENSE_FOREST:
			return Color(0.25, 0.43, 0.17)
		Biome.ROCKY:
			return Color(0.55, 0.52, 0.45)
		Biome.MOUNTAIN:
			return Color(0.52, 0.50, 0.46)
		Biome.LAKE_SHORE:
			return Color(0.40, 0.57, 0.27)
	return Color.MAGENTA
