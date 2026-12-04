shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Casca de árvore: textura PBR (Poly Haven) + o mesmo vento das folhas
// (COLOR.r = peso do vento), para galhos e folhagem balançarem juntos.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float desaturate = 0.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float wind_strength = 0.35;
uniform float wind_speed = 1.1;

varying float ao;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float w = COLOR.r;
	ao = COLOR.g;
	float phase = origin.x * 0.07 + origin.z * 0.09;
	float gust = sin(TIME * wind_speed + phase) * 0.65 + sin(TIME * wind_speed * 2.1 + phase * 1.3) * 0.35;
	VERTEX.x += gust * wind_strength * w * w;
	VERTEX.z += gust * wind_strength * 0.5 * w * w;
	UV *= uv_scale;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), desaturate);
	ALBEDO = clamp(c * tint, vec3(0.0), vec3(1.0));
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	AO = mix(0.5, 1.0, ao);
	AO_LIGHT_AFFECT = 0.4;
}
