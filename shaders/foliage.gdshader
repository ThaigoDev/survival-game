shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Vegetação texturizada (palmeiras, arbustos, plantas):
// - recorte de alfa nas folhas (alpha scissor + alpha to coverage com MSAA);
// - balanço com o vento proporcional à altura do vértice (o tronco fica parado);
// - luz atravessando as folhas (backlight) para o visual tropical.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float alpha_cut = 0.45;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.2;
uniform float sway_height = 6.0;
uniform vec3 backlight_color : source_color = vec3(0.35, 0.45, 0.12);
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 1.35;
uniform float brightness = 1.12;

void vertex() {
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	float sway = h * h;
	float phase = world_origin.x * 0.13 + world_origin.z * 0.17;
	float gust = sin(TIME * wind_speed + phase) * 0.7 + sin(TIME * wind_speed * 2.3 + phase * 1.7) * 0.3;
	// tremor fino das folhas
	float flutter = sin(TIME * 6.0 + VERTEX.x * 2.0 + VERTEX.z * 2.0) * 0.04 * h;
	VERTEX.x += (gust * wind_strength * sway_height * 0.12) * sway + flutter;
	VERTEX.z += (gust * wind_strength * sway_height * 0.06) * sway + flutter * 0.5;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec3 c = tex.rgb * tint * COLOR.rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(vec3(l), c, saturation) * brightness;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ALPHA_ANTIALIASING_EDGE = alpha_cut;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	BACKLIGHT = backlight_color * tex.rgb * 2.0;
}
