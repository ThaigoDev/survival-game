shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Folhagem de árvores e arbustos (cartões com cachos de folhas, textura com alfa).
// COLOR.r = peso do vento (0 no tronco .. 1 nas pontas)
// COLOR.g = oclusão (interior da copa mais escuro)
// As normais apontam para fora da copa: luz suave e copa com volume.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.42;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wind_strength = 0.35;
uniform float wind_speed = 1.1;
uniform float flutter = 0.05;
uniform vec3 translucency : source_color = vec3(0.42, 0.52, 0.16);

varying float ao;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float w = COLOR.r;
	ao = COLOR.g;
	float phase = origin.x * 0.07 + origin.z * 0.09;
	float gust = sin(TIME * wind_speed + phase) * 0.65 + sin(TIME * wind_speed * 2.1 + phase * 1.3) * 0.35;
	VERTEX.x += gust * wind_strength * w * w;
	VERTEX.z += gust * wind_strength * 0.5 * w * w;
	// tremor das folhas
	VERTEX += NORMAL * sin(TIME * 6.5 + VERTEX.x * 3.0 + VERTEX.y * 2.0 + phase) * flutter * w;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;  // mantém a normal "para fora da copa" dos dois lados do cartão
	}
	vec4 t = texture(albedo_tex, UV);
	ALBEDO = t.rgb * tint * mix(0.55, 1.05, ao);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = translucency * t.rgb * 1.5;
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
}
