shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Água leve: ondas no vértice, cor pela profundidade lida de um mapa de alturas
// (sem depth texture, funciona no renderizador Compatibility) e espuma na costa.

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform bool use_height_map = true;
uniform float world_half = 384.0;
uniform float water_level = 0.0;
uniform float flat_depth = 2.0;
uniform vec3 shallow_color : source_color = vec3(0.26, 0.58, 0.56);
uniform vec3 mid_color : source_color = vec3(0.06, 0.34, 0.46);
uniform vec3 deep_color : source_color = vec3(0.02, 0.12, 0.24);
uniform vec3 foam_color : source_color = vec3(0.95, 0.97, 1.0);
uniform float wave_height = 0.18;
uniform float foam_amount = 1.0;
uniform sampler2D wave_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float ripple_scale = 0.05;
uniform float ripple_strength = 0.6;

varying vec3 world_pos;

float terrain_depth(vec2 xz) {
	if (!use_height_map) {
		return flat_depth;
	}
	vec2 uv = (xz + vec2(world_half)) / (world_half * 2.0);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 20.0;
	}
	return water_level - texture(height_map, uv).r;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = world_pos.x * 0.15 + TIME * 1.1;
	float b = world_pos.z * 0.11 - TIME * 0.8;
	VERTEX.y += (sin(a) * 0.6 + sin(b) * 0.4) * wave_height;
	float dx = cos(a) * 0.6 * 0.15 * wave_height;
	float dz = cos(b) * 0.4 * 0.11 * wave_height;
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
	float depth = clamp(terrain_depth(world_pos.xz), 0.0, 30.0);
	vec3 col = mix(shallow_color, mid_color, smoothstep(0.0, 4.0, depth));
	col = mix(col, deep_color, smoothstep(4.0, 16.0, depth));
	float foam = 1.0 - smoothstep(0.0, 0.7, depth);
	foam *= 0.65 + 0.35 * sin(TIME * 2.0 + world_pos.x * 0.8 + world_pos.z * 0.6);
	col = mix(col, foam_color, clamp(foam * foam_amount, 0.0, 1.0) * 0.75);
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
	vec2 uv = world_pos.xz * ripple_scale;
	vec3 na = texture(wave_normal_a, uv + vec2(TIME * 0.012, TIME * 0.007)).rgb;
	vec3 nb = texture(wave_normal_b, uv * 1.9 - vec2(TIME * 0.009, -TIME * 0.013)).rgb;
	vec3 ripple = normalize((na * 2.0 - 1.0) + (nb * 2.0 - 1.0));
	NORMAL_MAP = ripple * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = ripple_strength;
	ALBEDO = col;
	ALPHA = clamp(mix(0.6, 0.95, smoothstep(0.0, 5.0, depth)) + fres * 0.2, 0.0, 1.0);
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
}
