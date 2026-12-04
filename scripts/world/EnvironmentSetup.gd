class_name EnvironmentSetup
extends Node3D
## Céu procedural com nuvens em movimento, sol, névoa leve e pós-processamento.
## Visual "realismo estilizado": cores vivas, céu azul limpo, sombras nítidas.
## A qualidade (baixa/média/alta) liga ou desliga os efeitos mais caros.
## Na Fase 4 vira o TimeSystem/WeatherSystem.

const SKY_SHADER := preload("res://shaders/sky.gdshader")
const FOG_COLOR := Color(0.60, 0.75, 0.92)

var world_env: WorldEnvironment
var sun: DirectionalLight3D
var environment: Environment


func _ready() -> void:
	# céu procedural com nuvens em movimento (shaders/sky.gdshader)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.008
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.55
	var clouds := NoiseTexture2D.new()
	clouds.width = 512
	clouds.height = 512
	clouds.seamless = true
	clouds.generate_mipmaps = true
	clouds.normalize = true
	clouds.noise = noise
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("cloud_noise", clouds)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.85
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.95
	environment.tonemap_white = 6.0

	environment.ssao_radius = 1.0
	environment.ssao_intensity = 1.4
	environment.glow_intensity = 0.3
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 1.3
	# névoa bem leve, azulada, só para dar profundidade no horizonte
	environment.fog_enabled = true
	environment.fog_light_color = FOG_COLOR
	environment.fog_sun_scatter = 0.15
	environment.fog_sky_affect = 0.0
	environment.fog_density = 0.003
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.06
	environment.adjustment_contrast = 1.06

	world_env = WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.0
	add_child(sun)


## quality: 0 = baixa, 1 = média, 2 = alta
func apply_settings(view_distance: float, shadows: bool, quality: int) -> void:
	# névoa: ~55% de opacidade na distância de visão (o horizonte continua nítido)
	environment.fog_density = 0.8 / maxf(view_distance, 50.0)
	sun.shadow_enabled = shadows and quality > 0
	environment.ssao_enabled = quality >= 2
	environment.glow_enabled = quality >= 1
	match quality:
		0:
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
		1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 60.0
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		_:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_max_distance = 110.0
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
	get_viewport().msaa_3d = Viewport.MSAA_2X if quality >= 2 else Viewport.MSAA_DISABLED


## Distância até onde a grama aparece, por qualidade.
static func grass_distance(quality: int) -> float:
	return [28.0, 42.0, 60.0][clampi(quality, 0, 2)]
