shader_type spatial;
// Crystal: dark and deep in the middle, bright along its edges, with cracks inside that shine. COLOR.rgb: which colour.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float power = 1.0;
varying vec3 opos;
varying vec3 onrm;

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 c = COLOR.rgb * COLOR.rgb;
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// look a little way into it: the cracks lie deeper than the outside
	vec3 q = opos + onrm * 0.1 * f;
	float a = texture(noise_tex, q.xy * vec2(0.05, 0.017) + q.z * 0.03).r;
	float b = texture(noise_tex, q.zy * vec2(0.11, 0.05) + 0.4).r;
	float crack = smoothstep(0.05, 0.0, abs(a - 0.5)) + 0.6 * smoothstep(0.04, 0.0, abs(b - 0.52));
	float inner = smoothstep(0.35, 0.75, b);
	float facet = 0.5 + 0.5 * sin(dot(onrm, vec3(7.0, 3.0, 11.0)));
	ALBEDO = c * (0.16 + 0.12 * facet);
	EMISSION = c * (0.035 + 0.1 * inner + 0.2 * facet * inner + 0.75 * pow(f, 3.0) + 0.55 * crack * (1.0 - f)) * power;
	ROUGHNESS = 0.08 + 0.1 * inner;
	SPECULAR = 0.75;
	METALLIC = 0.05;
}
