shader_type spatial;
// The streets of the dead city: cracked asphalt, pavements round the blocks, faded lines, puddles, ash, and the giant's muddy hole.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float clean = 0.0;
varying vec3 wp;

float noise(vec2 p) { return texture(noise_tex, p / 64.0).r; }
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wp.xz - vec2(1600.0, 0.0);
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(8.0, 30.0, dist);
	float n1 = noise(p * 0.5);
	float n2 = noise(p * 4.0 + 9.0);
	float n3 = noise(p * 19.0);
	// how far outside the nearest block this is
	vec2 a = abs(p);
	float cx = a.x < 53.0 ? 30.0 : 76.0;
	float cz = a.y < 23.0 ? 0.0 : (a.y < 69.0 ? 46.0 : 92.0);
	vec2 d = abs(vec2(a.x - cx, a.y - cz)) - 17.0;
	float out_ = max(d.x, d.y);
	vec3 c = mix(vec3(0.075, 0.073, 0.07), vec3(0.115, 0.11, 0.1), n2) * (0.75 + 0.45 * n3);
	float rough = 0.94;
	// lines on the road
	bool avenue = a.x < 13.0;
	float worn = smoothstep(0.42, 0.6, noise(p * 1.7 + 60.0));
	float line = 0.0;
	if (avenue) {
		line = max(step(abs(a.x - 0.14), 0.07), step(abs(a.x - 6.6), 0.07) * step(fract(p.y / 7.0), 0.45));
	} else if (out_ > 0.0) {
		float mx = a.x > 40.0 && a.x < 66.0 ? 53.0 : 99.0;
		float mz = a.y < 46.0 ? 23.0 : (a.y < 92.0 ? 69.0 : 115.0);
		line = d.x > 0.0 && d.y <= 0.0 ? step(abs(a.x - mx), 0.07) * step(fract(p.y / 4.0), 0.5) : (d.y > 0.0 && d.x <= 0.0 ? step(abs(a.y - mz), 0.07) * step(fract(p.x / 4.0), 0.5) : 0.0);
	}
	if (out_ > 0.0 && ((avenue && d.y > 1.0 && d.y < 3.6 && fract(p.x / 1.1) < 0.5))) {
		line = 1.0;                                                            // where people used to cross
	}
	c = mix(c, vec3(0.34, 0.33, 0.29) * (0.7 + 0.4 * n3), line * worn * 0.75);
	// the pavement
	if (out_ < 0.0 && a.x < 93.5 && a.y < 109.5) {
		vec2 t = p / 1.15;
		vec2 tf = fract(t);
		float gap = max(step(tf.x, 0.025), step(tf.y, 0.025));
		vec3 slab = mix(vec3(0.15, 0.145, 0.135), vec3(0.2, 0.19, 0.17), hash(floor(t))) * (0.65 + 0.55 * n2);
		c = mix(slab, vec3(0.045, 0.05, 0.03), gap * 0.8);
		c = mix(c, vec3(0.2, 0.19, 0.175), step(-0.26, out_));                // the kerb
		c *= mix(0.6, 1.0, smoothstep(0.0, 0.05, abs(out_ + 0.27)));
	}
	float crack = smoothstep(0.022, 0.0, abs(noise(p * 1.4 + 20.0) - 0.5)) + 0.7 * smoothstep(0.02, 0.0, abs(noise(p * 3.3 + 70.0) - 0.52));
	c *= 1.0 - 0.7 * clamp(crack, 0.0, 1.0) * close;
	c = mix(c, vec3(0.05, 0.075, 0.022) * (0.6 + 0.9 * n3), smoothstep(0.62, 0.8, noise(p * 0.8 + 90.0) * 0.62 + 0.25 * n2 + 0.22 * crack) * 0.55);          // weeds and moss
	c = mix(c, vec3(0.12, 0.09, 0.062) * (0.7 + 0.5 * n2), smoothstep(0.42, 0.85, noise(p * 0.33 + 5.0) * 0.7 + 0.3 * n2) * 0.7);          // dust
	float paper = step(0.9905, hash(floor(p * 3.0))) * close;                // rubbish
	c = mix(c, vec3(0.32, 0.31, 0.28) * (0.5 + 0.5 * hash(floor(p * 3.0) + 3.0)), paper * step(0.3, n3));
	// the giant's hole: mud, and slime all round where he lies
	float sq = length(p - vec2(-30.0, -46.0)) + (n1 - 0.5) * 9.0;
	float mud = 1.0 - smoothstep(12.0, 17.0, sq);
	c = mix(c, mix(vec3(0.05, 0.036, 0.024), vec3(0.09, 0.066, 0.042), n2) * (0.7 + 0.5 * n3), mud);
	float slime = (1.0 - smoothstep(6.0, 11.0, sq)) * smoothstep(0.45, 0.6, noise(p * 1.6 + 33.0)) * (1.0 - clean);
	c = mix(c, vec3(0.1, 0.13, 0.02), slime);
	float wet = smoothstep(0.68, 0.74, noise(p * 0.62 + 44.0) * 0.8 + 0.2 * noise(p * 2.6 + 3.0)) * (1.0 - mud) * (1.0 - clean * 0.6);
	c = mix(c, vec3(0.02, 0.02, 0.02), wet * 0.8);
	float shiny = max(smoothstep(0.7, 1.0, wet), slime * 0.8);              // (only right in the puddle: a half-wet edge glares in the sun)
	rough = mix(rough, 0.07, shiny);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.12, 0.5, shiny);
	float e = 0.06;
	vec3 nn = normalize(vec3((noise(p * 4.0 + 9.0 + vec2(e * 4.0, 0.0)) - n2) * -1.6, 1.0, (noise(p * 4.0 + 9.0 + vec2(0.0, e * 4.0)) - n2) * -1.6) * vec3(close * (1.0 - wet), 1.0, close * (1.0 - wet)));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
