shader_type spatial;
// The lake deep down in the old mine: black, still water that glows a little from below.
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 wake[4];                // where something's moving: x, z, how hard, 0
varying vec3 wpos;

float h(vec2 p) {
	float w = texture(noise_tex, p * 0.045 + TIME * 0.006).r + texture(noise_tex, p * 0.071 - TIME * 0.008).r * 0.6;
	for (int i = 0; i < 4; i++) {
		float d = distance(p, wake[i].xy);
		w += wake[i].z * sin(d * 4.2 - TIME * 6.0) * exp(-d * 0.42) * 0.55;
	}
	return w;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.12;
	float a = h(p);
	vec3 n = normalize(vec3((a - h(p + vec2(e, 0.0))) * 0.55, 1.0, (a - h(p + vec2(0.0, e))) * 0.55));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float deep = texture(noise_tex, p * 0.02 + 0.3).r;
	float veins = smoothstep(0.06, 0.0, abs(texture(noise_tex, p * 0.05 + n.xz * 0.4 + TIME * 0.004).r - 0.5));
	ALBEDO = vec3(0.004, 0.012, 0.016);
	EMISSION = vec3(0.004, 0.06, 0.09) * (0.08 + 0.5 * smoothstep(0.5, 0.85, deep)) + vec3(0.03, 0.32, 0.4) * veins * 0.12 * smoothstep(0.35, 0.7, deep);
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALPHA = mix(0.8, 0.97, f);
}
