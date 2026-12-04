class_name WaterSystem
extends Node3D
## Oceano ao redor da ilha e superfície dos lagos de água doce.

const WATER_SHADER := preload("res://shaders/water.gdshader")


func setup(gen: WorldGenerator) -> void:
	var ripple_a := _ripple_texture(gen.world_seed + 3, 0.012)
	var ripple_b := _ripple_texture(gen.world_seed + 9, 0.02)
	var ocean_mat := ShaderMaterial.new()
	ocean_mat.set_shader_parameter("wave_normal_a", ripple_a)
	ocean_mat.set_shader_parameter("wave_normal_b", ripple_b)
	ocean_mat.shader = WATER_SHADER
	ocean_mat.set_shader_parameter("height_map", gen.make_height_texture())
	ocean_mat.set_shader_parameter("world_half", WorldGenerator.HALF)
	ocean_mat.set_shader_parameter("water_level", WorldGenerator.WATER_LEVEL)

	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * WorldGenerator.WORLD_SIZE * 2.4
	plane.subdivide_width = 160
	plane.subdivide_depth = 160
	var ocean := MeshInstance3D.new()
	ocean.mesh = plane
	ocean.material_override = ocean_mat
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean.position.y = WorldGenerator.WATER_LEVEL
	add_child(ocean)

	for lake in gen.lakes:
		var r: float = lake["radius"]
		var c: Vector2 = lake["center"]
		var lake_mat := ShaderMaterial.new()
		lake_mat.set_shader_parameter("wave_normal_a", ripple_a)
		lake_mat.set_shader_parameter("wave_normal_b", ripple_b)
		lake_mat.set_shader_parameter("ripple_strength", 0.25)
		lake_mat.shader = WATER_SHADER
		lake_mat.set_shader_parameter("use_height_map", false)
		lake_mat.set_shader_parameter("flat_depth", 1.6)
		lake_mat.set_shader_parameter("wave_height", 0.03)
		lake_mat.set_shader_parameter("foam_amount", 0.0)
		lake_mat.set_shader_parameter("shallow_color", Color(0.30, 0.62, 0.52))
		lake_mat.set_shader_parameter("mid_color", Color(0.14, 0.42, 0.42))
		var disc := PlaneMesh.new()
		disc.size = Vector2.ONE * r * 2.0
		disc.subdivide_width = 6
		disc.subdivide_depth = 6
		var mi := MeshInstance3D.new()
		mi.mesh = disc
		mi.material_override = lake_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(c.x, float(lake["level"]) - 0.05, c.y)
		add_child(mi)


## Normal map de ondulações gerado por ruído (sem arquivo de textura).
func _ripple_texture(s: int, freq: float) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = s
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 6.0
	tex.generate_mipmaps = true
	tex.noise = noise
	return tex
