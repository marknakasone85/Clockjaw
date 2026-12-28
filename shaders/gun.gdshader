shader_type spatial;
// Guns, tools and gloves, seen from very close: the colour comes from the mesh, the texture is worked out here.
// COLOR.a: 0.1 blued steel, 0.2 wood, 0.3 hard plastic, 0.4 leather, 0.5 cloth, 0.6 brass, 0.7 bare steel, 0.8 rope, 0.9 paint.
// CUSTOM0: roughness, metallic, how worn its edges are, glow.
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 opos;
varying vec3 onrm;
varying vec4 mat;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), u.x);
	float b = mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), u.x);
	float c = mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), u.x);
	float d = mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), u.x);
	return mix(mix(a, b, u.y), mix(c, d, u.y), u.z);
}
float fbm(vec3 p) {
	return vnoise(p) * 0.6 + vnoise(p * 2.13 + 7.31) * 0.28 + vnoise(p * 4.37 + 1.73) * 0.12;
}
vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	mat = CUSTOM0;
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 an = abs(n);
	vec3 p = opos;
	vec3 c = lin(COLOR.rgb);
	float rough = mat.r;
	float metal = mat.g;
	int k = int(COLOR.a * 10.0 + 0.5);
	// how much detail there's room for: far away (on the shop wall) the finest bits go, so they don't shimmer
	float px = length(fwidth(p));
	float near = 1.0 - smoothstep(0.0004, 0.0022, px);
	float edge = mat.b * smoothstep(0.96, 0.78, max(an.x, max(an.y, an.z)));      // the bevelled corners
	float dirt = fbm(p * 19.0 + 5.0);
	float h = 0.0;                                  // little bumps
	if (k == 1 || k == 7) {                         // steel: brushed along the barrel, scratched, bare on the corners
		float br = vnoise(vec3(p.x * 1100.0, p.y * 1100.0, p.z * 45.0));
		float blotch = fbm(p * 34.0);
		c *= 0.72 + 0.55 * blotch;
		rough += (br - 0.5) * 0.16 * near + (blotch - 0.5) * 0.3;
		float s1 = vnoise(vec3((p.y + p.z * 0.42) * 900.0, p.x * 60.0, p.z * 14.0));
		float s2 = vnoise(vec3((p.y - p.z * 0.23) * 1100.0, p.x * 60.0, p.z * 11.0 + 9.0));
		float scr = (smoothstep(0.86, 0.95, s1) + 0.7 * smoothstep(0.88, 0.96, s2)) * smoothstep(0.42, 0.6, fbm(p * 26.0 + 2.0)) * near;
		float bare = clamp(edge * (0.16 + 0.6 * smoothstep(0.42, 0.72, fbm(p * 130.0 + 3.0))) + scr * 0.5, 0.0, 1.0);
		c = mix(c, k == 7 ? vec3(0.66, 0.65, 0.62) : vec3(0.3, 0.295, 0.285), bare);
		rough = mix(rough, 0.3, bare);
		float rust = smoothstep(0.66, 0.78, fbm(p * 48.0 + 20.0)) * (1.0 - bare) * (k == 7 ? 0.35 : 0.6);
		c = mix(c, vec3(0.16, 0.062, 0.022), rust);
		rough = mix(rough, 0.85, rust);
		metal *= 1.0 - 0.8 * rust;
		h = br * 0.25 - scr * 0.8;
	} else if (k == 2) {                            // wood: rings, long grain, varnish worn off where hands go
		vec3 q = p + vec3(0.012 * vnoise(vec3(p.z * 9.0, 1.0, 0.0)), 0.012 * vnoise(vec3(p.z * 8.0, 7.0, 0.0)), 0.0);
		float rings = 0.5 + 0.5 * sin(length(vec2(q.x * 1.6 + 0.02, q.y + 0.05)) * 620.0 + 5.0 * fbm(p * vec3(40.0, 40.0, 7.0)));
		float grain = vnoise(vec3(p.x * 700.0, p.y * 700.0, p.z * 26.0));
		float pores = smoothstep(0.7, 0.9, vnoise(vec3(p.x * 1500.0, p.y * 1500.0, p.z * 70.0))) * near;
		c *= 0.5 + 0.55 * rings + 0.35 * grain;
		c *= 1.0 - 0.55 * pores;
		c = mix(c, c * vec3(1.5, 1.35, 1.1) + 0.02, edge * 0.7 * smoothstep(0.3, 0.6, dirt));
		rough = clamp(rough + 0.25 * grain + 0.3 * smoothstep(0.5, 0.7, dirt) - 0.1, 0.0, 1.0);
		float dent = smoothstep(0.74, 0.8, vnoise(p * 75.0));
		c *= 1.0 - 0.45 * dent;
		h = grain * 0.35 - pores * 0.7 - dent * 0.8;
	} else if (k == 3) {                            // hard plastic: fine bumps, shiny where it's rubbed
		float st = vnoise(p * 1700.0);
		c *= 0.88 + 0.2 * st * near + 0.15 * dirt;
		rough = mix(rough + 0.12, rough - 0.2, clamp(edge + smoothstep(0.6, 0.75, dirt) * 0.6, 0.0, 1.0));
		c = mix(c, c * 1.9 + 0.012, edge * 0.8);
		h = st * 0.7;
	} else if (k == 4) {                            // leather: creases and little cells
		float cells = vnoise(p * 520.0) * 0.6 + vnoise(p * 1150.0) * 0.4;
		float crease = 1.0 - smoothstep(0.0, 0.09, abs(vnoise(p * vec3(95.0, 60.0, 95.0)) - 0.5));
		c *= 0.62 + 0.6 * cells;
		c *= 1.0 - 0.5 * crease;
		c = mix(c, c * 1.8 + 0.01, smoothstep(0.55, 0.75, fbm(p * 55.0)) * 0.5);      // scuffed
		rough = clamp(rough + 0.2 * cells - 0.12, 0.0, 1.0);
		h = cells * 0.9 - crease * 1.1;
	} else if (k == 5) {                            // cloth: a weave, folds and mud
		float w = sin(p.y * 2100.0 + p.x * 900.0) * sin(p.z * 2100.0 - p.x * 900.0);
		c *= 0.86 + 0.16 * w * near;
		c *= 0.72 + 0.5 * fbm(p * vec3(26.0, 26.0, 16.0));
		c = mix(c, vec3(0.05, 0.036, 0.022), smoothstep(0.58, 0.78, fbm(p * 21.0 + 3.0)) * 0.6);
		h = w * 0.6;
	} else if (k == 6) {                            // brass
		c *= 0.7 + 0.5 * fbm(p * 60.0);
		rough += 0.3 * smoothstep(0.5, 0.75, fbm(p * 85.0));
	} else if (k == 8) {                            // rope: twisted strands
		float tw = sin((p.x * 3.0 + p.y) * 900.0 + p.z * 500.0);
		c *= 0.7 + 0.3 * tw * near + 0.25 * vnoise(p * 800.0);
		h = tw * 1.2;
	} else if (k == 9) {                            // paint, chipped down to the metal
		float chip = clamp(smoothstep(0.6, 0.66, fbm(p * 58.0 + 1.0)) * 0.9 + edge * smoothstep(0.25, 0.5, fbm(p * 80.0)), 0.0, 1.0);
		c *= 0.8 + 0.35 * fbm(p * 30.0);
		c = mix(c, vec3(0.2, 0.19, 0.18) * (0.7 + 0.6 * vnoise(p * 300.0)), chip);
		metal = mix(metal, 0.85, chip);
		rough = mix(rough, 0.4, chip);
		h = -chip * 1.2;
	}
	c *= 1.0 - 0.3 * smoothstep(0.45, 0.8, dirt);   // grease and dirt
	c *= 0.8 + 0.2 * clamp(n.y * 0.5 + 0.7, 0.0, 1.0);
	if (near > 0.01) {                              // the bumps catch the light
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		float hh = h * 0.00016 * near;
		vec3 g = sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2);
		NORMAL = normalize(abs(det) * NORMAL - g);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rough, 0.12, 1.0);
	METALLIC = metal;
	EMISSION = lin(COLOR.rgb) * mat.a * 9.0;
}
