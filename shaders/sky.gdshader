shader_type sky;
// The sky over the forest: thin torn clouds by day, a red edge at sunrise and sunset, a moon and stars at night.
render_mode use_quarter_res_pass;

uniform vec3 top : source_color = vec3(0.3, 0.38, 0.42);
uniform vec3 edge : source_color = vec3(0.5, 0.55, 0.55);
uniform vec3 glow : source_color = vec3(1.0, 0.8, 0.6);
uniform float glow_much = 0.3;
uniform float night = 0.0;
uniform float drift = 0.0;
uniform vec3 sun_at = vec3(0.0, 0.5, -0.8);
uniform vec3 moon_at = vec3(0.35, 0.62, -0.7);

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float a = 0.0;
	float k = 0.5;
	for (int i = 0; i < 5; i++) {
		a += noise(p) * k;
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.07 + 3.1;
		k *= 0.5;
	}
	return a;
}

void sky() {
	if (AT_QUARTER_RES_PASS) {
		vec3 d = EYEDIR;
		float up = max(d.y, 0.0);
		vec2 q = d.xz / (up + 0.16) * 1.15 + vec2(drift, drift * 0.4);
		float c = fbm(q + 0.7 * fbm(q * 1.7 + 9.0));
		float cloud = smoothstep(0.36, 0.72, c);
		float thick = smoothstep(0.42, 0.85, fbm(q * 1.3 + 4.0));
		COLOR = vec3(cloud, thick, 0.0);
	} else {
		vec3 d = EYEDIR;
		float up = max(d.y, 0.0);
		vec2 cl = QUARTER_RES_COLOR.rg;
		vec3 c = mix(edge, top, pow(smoothstep(0.0, 0.75, up), 0.75));
		float s = max(dot(d, normalize(sun_at)), 0.0);
		vec3 lit = mix(edge * 1.22, top * 0.72, cl.g * 0.85) + glow * glow_much * pow(s, 5.0) * 0.8;
		if (night > 0.02) {
			vec2 g = d.xz / (up + 0.35) * 95.0;
			float st = hash(floor(g));
			float dotty = 1.0 - smoothstep(0.02, 0.16, length(fract(g) - 0.5));
			c += vec3(0.75, 0.85, 1.0) * dotty * step(0.985, st) * night * smoothstep(0.08, 0.4, up) * 0.55;
			vec3 m = normalize(moon_at);
			float a = dot(d, m);
			float disc = smoothstep(0.99925, 0.99945, a);
			float spots = 0.72 + 0.45 * noise((d - m).xy * 130.0 + 7.0);
			c = mix(c, vec3(0.8, 0.86, 0.95) * spots, disc * night);
			c += vec3(0.26, 0.36, 0.52) * pow(max(a, 0.0), 160.0) * night * 0.34;
			lit += vec3(0.24, 0.33, 0.48) * pow(max(a, 0.0), 26.0) * night * 0.4;
		}
		c += glow * glow_much * (pow(s, 90.0) * 1.6 + pow(s, 9.0) * 0.5);
		float have = cl.r * smoothstep(0.02, 0.3, up);
		c = mix(c, lit, have * 0.86);
		COLOR = mix(edge, c, smoothstep(-0.02, 0.16, d.y));
	}
}
