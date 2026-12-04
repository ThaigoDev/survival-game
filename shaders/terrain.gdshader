shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Terreno com 6 materiais PBR (Poly Haven, CC0) misturados por pesos de vértice:
//   COLOR.r = areia   COLOR.g = grama   COLOR.b = solo úmido de floresta   COLOR.a = rocha
//   UV2.x   = terra   UV2.y   = cascalho
// - Projeção de cima (XZ) para o chão e triplanar para a rocha das encostas.
// - Anti-repetição: cada textura é amostrada em duas escalas.
// - Mistura por altura: pedrinhas e torrões "aparecem" por cima da grama na transição.
// - Areia molhada perto da água.

uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float sand_scale = 0.22;
uniform float grass_scale = 0.16;
uniform float forest_scale = 0.2;
uniform float rock_scale = 0.09;
uniform float dirt_scale = 0.2;
uniform float gravel_scale = 0.25;
// a grama usa a textura como detalhe e recebe cor viva (estilo Rising World)
uniform vec3 grass_color_a : source_color = vec3(0.27, 0.45, 0.10);
uniform vec3 grass_color_b : source_color = vec3(0.38, 0.53, 0.13);
uniform float normal_strength = 0.7;
uniform float wet_height = 0.7;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

vec4 top(sampler2D tex, float scale) {
	vec2 uv = world_pos.xz * scale;
	return mix(texture(tex, uv), texture(tex, uv * 0.23 + vec2(0.37, 0.71)), 0.35);
}

vec4 tri(sampler2D tex, float scale, vec3 w) {
	return texture(tex, world_pos.zy * scale) * w.x
		+ texture(tex, world_pos.xz * scale) * w.y
		+ texture(tex, world_pos.xy * scale) * w.z;
}

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.55, 0.15));
}

void fragment() {
	float w[6];
	w[0] = COLOR.r; w[1] = COLOR.g; w[2] = COLOR.b; w[3] = COLOR.a; w[4] = UV2.x; w[5] = UV2.y;

	vec3 tw = pow(abs(world_normal), vec3(4.0));
	tw /= (tw.x + tw.y + tw.z);
	float macro = sin(world_pos.x * 0.031 + sin(world_pos.z * 0.023) * 2.0) * 0.5 + 0.5;

	vec3 alb[6];
	vec3 nrm[6];
	float hgt[6];
	for (int i = 0; i < 6; i++) {
		alb[i] = vec3(0.0);
		nrm[i] = vec3(0.5, 0.5, 1.0);
		hgt[i] = 0.0;
	}
	if (w[0] > 0.01) {
		vec4 a = top(sand_albedo, sand_scale);
		alb[0] = a.rgb * vec3(1.03, 0.98, 0.9);
		nrm[0] = top(sand_normal, sand_scale).rgb;
		hgt[0] = luma(a.rgb);
	}
	if (w[1] > 0.01) {
		vec4 a = top(grass_albedo, grass_scale);
		alb[1] = mix(grass_color_a, grass_color_b, macro) * (0.55 + luma(a.rgb) * 1.1);
		nrm[1] = top(grass_normal, grass_scale).rgb;
		hgt[1] = 0.45;
	}
	if (w[2] > 0.01) {
		vec4 a = top(forest_albedo, forest_scale);
		alb[2] = a.rgb * 0.95;
		nrm[2] = top(forest_normal, forest_scale).rgb;
		hgt[2] = luma(a.rgb);
	}
	if (w[3] > 0.01) {
		vec4 a = tri(rock_albedo, rock_scale, tw);
		alb[3] = a.rgb;
		nrm[3] = tri(rock_normal, rock_scale, tw).rgb;
		hgt[3] = luma(a.rgb) + 0.2;
	}
	if (w[4] > 0.01) {
		vec4 a = top(dirt_albedo, dirt_scale);
		alb[4] = a.rgb;
		nrm[4] = top(dirt_normal, dirt_scale).rgb;
		hgt[4] = luma(a.rgb) + 0.1;
	}
	if (w[5] > 0.01) {
		vec4 a = top(gravel_albedo, gravel_scale);
		alb[5] = a.rgb;
		nrm[5] = top(gravel_normal, gravel_scale).rgb;
		hgt[5] = luma(a.rgb) + 0.15;
	}

	// mistura por altura: transições irregulares e naturais em vez de degradês lisos
	float best = 0.0;
	for (int i = 0; i < 6; i++) {
		best = max(best, w[i] + hgt[i] * 0.5);
	}
	vec3 albedo = vec3(0.0);
	vec3 normal_map = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < 6; i++) {
		float k = max(w[i] + hgt[i] * 0.5 - best + 0.22, 0.0) * step(0.01, w[i]);
		albedo += alb[i] * k;
		normal_map += nrm[i] * k;
		total += k;
	}
	albedo /= max(total, 0.0001);
	normal_map /= max(total, 0.0001);

	float wet = (1.0 - smoothstep(0.0, wet_height, world_pos.y)) * w[0];
	albedo *= mix(1.0, 0.62, wet);

	ALBEDO = albedo;
	NORMAL_MAP = normal_map;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(0.93, 0.35, wet);
	SPECULAR = 0.3;
}
