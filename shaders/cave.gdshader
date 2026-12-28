shader_type spatial;
// Rock: the walls of the caves, and the rocks round their mouths in the forest. COLOR.rgb: tint (dark deep inside), COLOR.a: how wet.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D fbm_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float moss = 0.0;            // out in the forest there's moss on top
uniform float glitter = 1.0;         // little specks that catch your flashlight
varying vec3 wpos;
varying vec3 wn;

float fbm(vec2 p) {
	return (texture(fbm_tex, p / 32.0).r - 0.5) * 0.8 + 0.5;
}
float three(vec3 p, vec3 w) {
	return fbm(p.zy) * w.x + fbm(p.xz) * w.y + fbm(p.xy) * w.z;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float big = three(wpos * 0.45 + 7.0, w);
	float mid = three(wpos * 2.1, w);
	float fine = three(wpos * 8.0 + 3.0, w);
	float lines = 0.5 + 0.5 * sin((wpos.y + big * 2.6 + mid * 0.35) * 5.2);          // layers in the rock
	vec3 c = mix(vec3(0.13, 0.118, 0.108), vec3(0.29, 0.262, 0.235), smoothstep(0.3, 0.72, big));
	c = mix(c, vec3(0.25, 0.185, 0.135), smoothstep(0.55, 0.95, lines) * 0.45 * (1.0 - w.y));
	c *= 0.55 + 0.62 * mid + 0.3 * fine;
	float crack = smoothstep(0.022, 0.0, abs(mid - 0.5)) * smoothstep(0.5, 0.7, big) * (0.4 + 0.6 * fine);
	c *= 1.0 - 0.45 * crack;
	float down = smoothstep(0.55, 0.9, n.y);
	vec3 dirt = mix(vec3(0.095, 0.078, 0.062), vec3(0.175, 0.147, 0.118), mid) * (0.7 + 0.6 * fine);
	c = mix(c, dirt, down * 0.75 * (1.0 - moss));
	float wet = clamp(COLOR.a * (0.35 + 1.1 * smoothstep(0.42, 0.62, three(wpos * 0.8 + 40.0, w))), 0.0, 1.0);
	float pool = down * smoothstep(0.56, 0.62, fbm(wpos.xz * 0.9 + 13.0)) * COLOR.a;
	c *= 1.0 - 0.45 * wet;
	if (moss > 0.0) {
		float m = smoothstep(0.18, 0.62, n.y + (mid - 0.5) * 1.3 + (big - 0.5) * 0.7) * moss;
		c = mix(c, mix(vec3(0.024, 0.043, 0.011), vec3(0.066, 0.098, 0.024), fine) * (0.7 + 0.7 * mid), m * 0.93);
		wet *= 1.0 - m;
	}
	c = mix(c, vec3(0.012, 0.012, 0.012), pool * 0.8);
	// bumps, worked out from how the height changes from one dot of the screen to the next
	float near = 1.0 - smoothstep(9.0, 26.0, dist);
	float h = (big * 0.18 + mid * 0.075 + fine * 0.018 * near - crack * 0.02) * (1.0 - pool);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * mix(0.35, 0.9, near));
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = mix(mix(0.93, 0.36, wet), 0.05, pool);
	SPECULAR = mix(0.3, 0.6, max(wet, pool));
	float speck = step(0.925, texture(noise_tex, (wpos.xz + wpos.yy * vec2(0.7, 1.3)) * 0.9).r) * near * glitter;
	METALLIC = speck * 0.7;
	ROUGHNESS = mix(ROUGHNESS, 0.18, speck);
	ALBEDO += vec3(0.3, 0.29, 0.26) * speck * COLOR.rgb;
}
