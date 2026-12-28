shader_type spatial;
// The walls of the dead city: brick, plaster or concrete, with windows that are broken, boarded up or just dirty.
// UV: metres along the wall and up it. UV2.x: how high this bit of wall is. COLOR: r = which house, g = what it's made of, b = 1: a ruin
// (its windows are holes, and its top's broken off).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
varying vec3 along_v;
varying vec3 wp;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) { return texture(noise_tex, p / 64.0).r; }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along_v = (VIEW_MATRIX * vec4(cross(vec3(0.0, 1.0, 0.0), NORMAL), 0.0)).xyz;
}

void fragment() {
	vec2 p = UV;
	float house = floor(COLOR.r * 251.0);
	float n1 = noise(p * 1.3 + house * 7.0);
	float n2 = noise(p * 7.0 + house * 3.0);
	bool ruin = COLOR.b > 0.5;
	if (ruin) {
		float jag = (noise(vec2(p.x * 2.2, house)) - 0.5) * 2.0 + (hash(vec2(floor(p.x * 1.7 + floor(p.y * 2.0) * 0.5), house + floor(p.y * 2.0))) - 0.5) * 0.7;
		if (p.y > UV2.x - 0.9 + jag) {
			discard;
		}
	}
	vec2 g = vec2(p.x / 2.6 + 0.02, p.y / 3.4);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float h = hash(cell + house * 1.7);
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(14.0, 40.0, dist);
	// what the wall's made of
	float brick = step(COLOR.g, 0.5);
	vec3 base = brick > 0.5 ? mix(vec3(0.2, 0.085, 0.055), vec3(0.24, 0.15, 0.11), hash(vec2(house, 3.0))) : mix(vec3(0.24, 0.235, 0.22), vec3(0.29, 0.25, 0.19), hash(vec2(house, 5.0)));
	vec2 b = vec2(p.x / 0.24, p.y / 0.085);
	b.x += 0.5 * mod(floor(b.y), 2.0);
	vec2 bf = fract(b);
	float mortar = max(step(bf.x, 0.06), step(bf.y, 0.14));
	float tone = hash(floor(b) + house);
	float low = 1.0 - smoothstep(0.5, 5.0, p.y);
	float bare = smoothstep(0.72, 0.76, n1 + 0.1 * n2 + 0.1 * low);                // (where the plaster's come off you see the bricks)
	vec3 bricks = mix(vec3(0.2, 0.09, 0.06) * (0.75 + 0.5 * tone), vec3(0.17, 0.16, 0.15), mortar * 0.8);
	vec3 c = brick > 0.5 ? mix(base, mix(base * (0.72 + 0.5 * tone), vec3(0.2, 0.19, 0.175), mortar * 0.8), close) : mix(base, bricks, bare * 0.95);
	c *= 0.72 + 0.5 * n2;
	c *= mix(0.5, 1.0, smoothstep(0.0, 2.4, p.y + n1 * 1.6));            // dirt from the street
	c *= 1.0 - 0.45 * smoothstep(0.35, 0.75, noise(vec2(p.x * 4.0, p.y * 0.35) + house));          // streaks of rain
	float crack = smoothstep(0.03, 0.0, abs(noise(p * 2.2 + 40.0 + house) - 0.5)) * close;
	c *= 1.0 - 0.55 * crack;
	float rough = 0.93;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	float line = step(f.y, 0.045) * step(0.5, cell.y);                    // a ledge at every floor
	c = mix(c, c * 1.35, line);
	// the windows
	vec2 lo = cell.y < 0.5 ? vec2(0.12, 0.0) : vec2(0.24, 0.27);
	vec2 hi = cell.y < 0.5 ? vec2(0.88, 0.72) : vec2(0.76, 0.8);
	float skip = step(0.93, hash(cell * 3.1 + house)) + (p.y > UV2.x - 0.5 && !ruin ? 1.0 : 0.0);
	if (f.x > lo.x && f.x < hi.x && f.y > lo.y && f.y < hi.y && skip < 0.5) {
		vec2 w = (f - lo) / (hi - lo);
		vec2 m = (w - 0.5) * (hi - lo) * vec2(2.6, 3.4);
		float edge = min(min(w.x, 1.0 - w.x) * (hi.x - lo.x) * 2.6, min(w.y, 1.0 - w.y) * (hi.y - lo.y) * 3.4);
		vec3 v = normalize(-VERTEX);
		vec2 t = vec2(dot(v, normalize(along_v)), v.y) / max(abs(dot(v, NORMAL)), 0.12);
		vec2 q = p - t * 1.3;                                               // the back wall of the room behind it
		vec3 room = vec3(0.022, 0.02, 0.018) * (0.4 + 1.3 * noise(q * 2.0 + house)) * (0.6 + 0.6 * smoothstep(0.0, 0.5, fract(q.y / 3.4)));
		if (cell.y < 0.5) {                                                  // the ground floor: shutters down, painted on
			float slat = 0.5 + 0.5 * sin(p.y * 42.0);
			c = mix(vec3(0.085, 0.1, 0.105), vec3(0.16, 0.085, 0.045), smoothstep(0.45, 0.7, n1)) * (0.6 + 0.5 * slat);
			vec3 paint = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + h * 20.0);
			c = mix(c, paint * 0.3, smoothstep(0.045, 0.02, abs(noise(p * 3.2 + h * 90.0) - 0.52)) * step(0.45, h) * smoothstep(0.1, 0.3, w.y) * smoothstep(0.95, 0.75, w.y));
			rough = 0.6;
			metal = 0.35;
		} else if (ruin && h < 0.82) {
			discard;
		} else if (h < 0.4) {                                                // broken: black, with teeth of glass left in the frame
			float tooth = edge - 0.05 - 0.3 * noise(p * 9.0 + h * 31.0) * step(0.35, hash(floor(p * 3.0)));
			c = tooth < 0.0 ? vec3(0.09, 0.11, 0.115) : room;
			rough = tooth < 0.0 ? 0.12 : 1.0;
		} else if (h < 0.6) {                                                // boarded up
			float k = m.y * 3.6 + m.x * 0.5 * (h - 0.5);
			float plank = step(0.12, fract(k));
			c = mix(room, vec3(0.17, 0.115, 0.068) * (0.6 + 0.7 * hash(vec2(floor(k), h * 90.0))) * (0.8 + 0.4 * noise(vec2(p.x * 3.0, p.y * 40.0))), plank);
		} else {                                                             // still whole, and filthy
			float dirt = smoothstep(0.3, 0.8, noise(p * 3.0 + h * 50.0));
			c = mix(vec3(0.03, 0.04, 0.045) + room, vec3(0.13, 0.125, 0.105), dirt * 0.75);
			rough = mix(0.1, 0.8, dirt);
			float bars = step(abs(m.x), 0.035) + step(abs(m.y - 0.25), 0.03);
			c = mix(c, vec3(0.12, 0.11, 0.1), clamp(bars, 0.0, 1.0));
		}
		c = mix(c, vec3(0.13, 0.12, 0.105) * (0.7 + 0.5 * n2), step(edge, 0.055) * step(0.5, cell.y) * (ruin ? 0.0 : 1.0));
		c *= mix(0.45, 1.0, smoothstep(0.0, 0.16, (hi.y - f.y) * 3.4));
	} else if (cell.y > 0.5 && f.x > lo.x && f.x < hi.x && f.y >= hi.y && h < 0.4) {
		c *= mix(0.25, 1.0, smoothstep(0.0, 0.2, f.y - hi.y) + 0.4 * n2);      // it burnt in there
	}
	// ivy: it hangs down from the roof and climbs up from the street, in strands
	float strand = noise(vec2(p.x * 1.6 + house * 5.0, p.y * 0.22)) + 0.22 * (n2 - 0.5);
	float reach = max(smoothstep(6.0, 0.0, UV2.x - p.y) * 0.16, smoothstep(5.0, 0.0, p.y) * 0.13);
	float ivy = smoothstep(0.67, 0.71, strand + reach);
	c = mix(c, vec3(0.035, 0.05, 0.018) * (0.4 + 1.3 * noise(p * 17.0)), ivy * 0.88);
	rough = mix(rough, 0.95, ivy);
	ALBEDO = c * 1.65;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = rough < 0.3 ? 0.6 : 0.2;
	EMISSION = glow;
}
