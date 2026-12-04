shader_type sky;
render_mode use_debanding;

// Céu procedural: degradê, sol com halo e nuvens que se movem.
// As nuvens não entram na passada de cubemap (iluminação ambiente), só na visível.

uniform vec3 zenith_color : source_color = vec3(0.16, 0.40, 0.82);
uniform vec3 horizon_color : source_color = vec3(0.64, 0.80, 0.95);
uniform vec3 ground_color : source_color = vec3(0.30, 0.38, 0.42);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float cloud_coverage = 0.48;
uniform float cloud_speed = 0.0035;
uniform float sun_size = 900.0;

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, zenith_color, pow(up, 0.55));
	if (d.y < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-d.y * 4.0, 0.0, 1.0));
	}
	float sd = max(dot(d, LIGHT0_DIRECTION), 0.0);
	vec3 sun = LIGHT0_COLOR * LIGHT0_ENERGY;
	col += sun * (pow(sd, sun_size) * 6.0 + pow(sd, 10.0) * 0.18);

	if (!AT_CUBEMAP_PASS && d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.12) * 0.22;
		float n = texture(cloud_noise, uv * 0.5 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4)).r * 0.65
				+ texture(cloud_noise, uv * 1.6 - vec2(TIME * cloud_speed * 1.4, 0.0)).r * 0.35;
		float c = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + 0.22, n);
		c *= smoothstep(0.0, 0.15, d.y);
		float lit = smoothstep(0.35, 0.95, n);
		vec3 cloud = mix(vec3(0.66, 0.70, 0.77), vec3(1.0, 0.99, 0.96), lit);
		cloud += sun * pow(sd, 6.0) * 0.15;
		col = mix(col, cloud, c * 0.92);
	}
	COLOR = col;
}
