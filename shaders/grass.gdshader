shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

// Grama e flores em cartões cruzados com textura (lâminas finas e naturais).
// COLOR.r = altura relativa (vento); COLOR.g = oclusão na base.
// Some suavemente com a distância e varia o tom de tufo para tufo.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut = 0.35;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.7;
uniform float fade_start = 30.0;
uniform float fade_end = 42.0;
uniform vec3 tint_a : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 tint_b : source_color = vec3(0.86, 0.95, 0.70);

varying float ao;
varying float shade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	ao = COLOR.g;
	shade = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float dist = distance(origin, INV_VIEW_MATRIX[3].xyz);
	VERTEX *= 1.0 - smoothstep(fade_start, fade_end, dist);
	float h = COLOR.r;
	float phase = origin.x * 0.25 + origin.z * 0.31;
	float w = sin(TIME * wind_speed + phase) * 0.6 + sin(TIME * wind_speed * 2.7 + phase * 2.1) * 0.4;
	VERTEX.x += w * wind_strength * h * h;
	VERTEX.z += w * wind_strength * 0.5 * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALBEDO = t.rgb * mix(tint_a, tint_b, shade);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.9;
	AO = mix(0.5, 1.0, ao);
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = vec3(0.25, 0.3, 0.1) * t.rgb;
}
