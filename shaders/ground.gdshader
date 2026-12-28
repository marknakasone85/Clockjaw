shader_type spatial;
// The forest floor: pine needles, moss, earth and roots, with the dirt track drawn on it.
render_mode diffuse_burley, specular_schlick_ggx;

// (two tiling pictures of noise, 64 m across, instead of working noise out for every dot: a big saving)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D fbm_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
varying float road_far;
varying float strip_far;
varying vec3 wpos;
varying vec3 wn;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	return texture(noise_tex, p / 64.0).r;
}
float fbm(vec2 p) {
	return (texture(fbm_tex, p / 32.0).r - 0.5) * 0.8 + 0.5;
}
// short straight needles lying every way
float needles(vec2 p) {
	float m = 0.0;
	for (int i = 0; i < 3; i++) {
		float a = float(i) * 1.13 + 0.4 + 2.6 * noise(floor(p * 1.7) + float(i) * 5.0);
		vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
		q += 0.05 * vec2(noise(p * 3.1 + float(i) * 9.0), noise(p * 2.7 + 4.0));
		q *= vec2(11.0, 150.0);
		vec2 c = floor(q);
		float h = hash12(c + float(i) * 17.0);
		vec2 f = fract(q) - 0.5;
		m = max(m, step(0.72, h) * (1.0 - smoothstep(0.1, 0.45, abs(f.y))) * (1.0 - smoothstep(0.3, 0.5, abs(f.x))));
	}
	return m;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	road_far = UV.x;
	strip_far = UV.y;
}

void fragment() {
	vec2 p = wpos.xz;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float close = 1.0 - smoothstep(6.0, 22.0, dist);
	float a = fbm(p * 0.09);
	float b = fbm(p * 0.8 + 20.0);
	float f = noise(p * 14.0);
	vec3 litter = mix(vec3(0.062, 0.036, 0.018), vec3(0.115, 0.066, 0.032), b);
	vec3 earth = mix(vec3(0.03, 0.022, 0.015), vec3(0.055, 0.04, 0.026), b);
	vec3 moss = mix(vec3(0.022, 0.04, 0.01), vec3(0.055, 0.085, 0.02), fbm(p * 2.2));
	vec3 c = mix(litter, earth, smoothstep(0.5, 0.72, fbm(p * 0.35 + 9.0)));
	float mo = smoothstep(0.5, 0.64, a * 0.6 + b * 0.45);
	c = mix(c, moss, mo * 0.9);
	c *= 0.68 + 0.6 * f;
	float nd = needles(p) * close * (1.0 - mo * 0.8);
	c = mix(c, vec3(0.19, 0.105, 0.045) * (0.6 + 0.8 * noise(p * 5.0)), nd * 0.4);
	float bump = b * 0.5 + f * 0.1;
	float rough = 0.97;
	float wob = (noise(p * 0.35) - 0.5) * 1.1;
	float rd = road_far;
	// a dirt track: two ruts with grass and moss in the middle
	float road = 1.0 - smoothstep(1.9 + wob, 2.7 + wob, rd);
	float rut = 1.0 - smoothstep(0.28, 0.62, abs(rd - 0.95 + wob * 0.15));
	vec3 mud = mix(vec3(0.075, 0.056, 0.038), vec3(0.045, 0.034, 0.024), rut) * (0.7 + 0.5 * f) * (0.8 + 0.4 * b);
	c = mix(c, mud, road * mix(0.72, 1.0, rut));
	float wet = rut * road * smoothstep(0.55, 0.68, fbm(p * 0.4 + 50.0));
	c = mix(c, vec3(0.016, 0.015, 0.012), wet * 0.85);
	rough = mix(rough, 0.12, wet);
	// the old airstrip: dry earth and gravel, worn bare where the wheels go, with grass creeping in from the sides
	if (strip_far < 14.0) {
		float edge = strip_far + (fbm(p * 0.22 + 31.0) - 0.5) * 9.0;
		float bare = 1.0 - smoothstep(5.0, 9.5, edge);
		float worn = 1.0 - smoothstep(0.5, 1.5, abs(strip_far - 1.5 + wob * 0.3));
		vec3 dry = mix(vec3(0.115, 0.082, 0.05), vec3(0.17, 0.128, 0.08), b) * (0.72 + 0.5 * f);
		dry = mix(dry, vec3(0.09, 0.066, 0.043) * (0.8 + 0.4 * f), worn * 0.6);
		dry = mix(dry, vec3(0.2, 0.18, 0.15), smoothstep(0.8, 0.9, noise(p * 31.0 + 3.0)) * close * 0.5);
		c = mix(mix(c, moss * 1.5, (1.0 - smoothstep(9.0, 13.0, strip_far)) * 0.5), dry, bare * 0.93);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.55, wet);
	float e = 0.07;
	float bx = fbm((p + vec2(e, 0.0)) * 0.8 + 20.0) - b + (noise((p + vec2(e, 0.0)) * 14.0) - f) * 0.05;
	float bz = fbm((p + vec2(0.0, e)) * 0.8 + 20.0) - b + (noise((p + vec2(0.0, e)) * 14.0) - f) * 0.05;
	float fade = (1.0 - smoothstep(10.0, 34.0, dist)) * (1.0 - wet);
	vec3 nn = normalize(normalize(wn) + vec3(-bx, 0.0, -bz) * 3.6 * fade);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
