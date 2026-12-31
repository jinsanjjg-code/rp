shader_type sky;

uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform float cloud = 0.3;
uniform float stars = 0.0;
uniform float flash = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(up, 0.5));
	if (LIGHT0_ENABLED) {
		float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * (smoothstep(0.9993, 0.9996, s) + pow(s, 200.0) * 0.3) * (1.0 - cloud);
	}
	vec2 uv = EYEDIR.xz / (up + 0.15);
	col += vec3(step(0.996, hash(floor(uv * 120.0)))) * stars * up;
	vec2 q = uv * 1.6 + vec2(TIME * 0.02, TIME * 0.008);
	float n = vnoise(q) * 0.55 + vnoise(q * 2.3) * 0.3 + vnoise(q * 5.1) * 0.15;
	float c = smoothstep(1.0 - cloud - 0.15, 1.15 - cloud, n) * smoothstep(0.0, 0.15, up);
	col = mix(col, horizon_color * (1.15 - cloud * 0.45), c);
	COLOR = col + vec3(flash);
}
