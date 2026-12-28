shader_type spatial;
// Pine branches, ferns, bushes and grass: a cut-out picture on cards, moving a little in the wind.
render_mode cull_disabled, diffuse_burley, specular_disabled, depth_draw_opaque, alpha_to_coverage;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway = 1.0;
uniform float cut = 0.42;
uniform vec3 through : source_color = vec3(0.35, 0.4, 0.12);

varying vec3 wpos;

vec3 lin(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = w;
	// COLOR.a: how much this corner moves
	float t = TIME * 0.9 + w.x * 0.13 + w.z * 0.17;
	vec3 push = vec3(sin(t) + 0.4 * sin(t * 2.7 + w.y), 0.3 * sin(t * 1.9 + w.x), cos(t * 0.8 + 1.0) + 0.4 * sin(t * 2.3)) * 0.07 * sway * COLOR.a;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * push);
}

void fragment() {
	vec4 t = texture(tex, UV);
	// far away the small pictures get thin: thicken them again
	vec2 px = UV * vec2(textureSize(tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	float a = t.a * (1.0 + lod * 0.16);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALPHA_ANTIALIASING_EDGE = cut + 0.22;
	ALPHA_TEXTURE_COORDINATE = px;
	ALBEDO = t.rgb * lin(COLOR.rgb) * 2.0;
	ROUGHNESS = 1.0;
	BACKLIGHT = through * lin(COLOR.rgb) * 1.3;
	if (!FRONT_FACING) {
		NORMAL = NORMAL;          // (soft light on both sides: the normals point out of the tree, not out of the card)
	}
}
