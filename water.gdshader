shader_type spatial;
render_mode cull_disabled, blend_mix;

uniform float wave = 0.06;
varying vec3 wp;

float h(vec2 p, float t) {
	return sin(p.y * 1.7 - t * 2.6) * 0.6 + sin(p.x * 2.3 + p.y * 0.9 - t * 1.9) * 0.4;
}

void vertex() {
	wp = VERTEX;
	VERTEX.y += h(VERTEX.xz, TIME) * wave;
}

void fragment() {
	vec2 p = wp.xz;
	float e = 0.1;
	float dx = (h(p + vec2(e, 0.0), TIME) - h(p - vec2(e, 0.0), TIME)) * wave;
	float dz = (h(p + vec2(0.0, e), TIME) - h(p - vec2(0.0, e), TIME)) * wave;
	vec3 n = normalize(vec3(-dx / e, 2.0, -dz / e));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float edge = smoothstep(0.7, 1.0, abs(UV.x * 2.0 - 1.0));
	float streak = smoothstep(0.85, 1.0, sin(p.y * 3.1 + sin(p.x * 4.0) * 2.0 - TIME * 4.0));
	float foam = max(edge * (0.6 + 0.4 * sin(p.y * 5.0 - TIME * 3.0)), streak * 0.35);
	ALBEDO = mix(vec3(0.05, 0.28, 0.42), vec3(0.85, 0.93, 0.95), foam);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = 0.75 + foam * 0.2;
}
