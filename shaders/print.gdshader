shader_type spatial;
// Footprints and tire tracks, pressed into the ground. The quads lie on the ground and are pulled a little towards the
// camera, so a hump in the ground doesn't cut them off.
render_mode blend_mix, skip_vertex_transform, depth_draw_never, cull_disabled, shadows_disabled, diffuse_burley, specular_disabled;

uniform sampler2D tex : filter_linear_mipmap, repeat_disable;       // 4 x 4 shapes (prints.gd): alpha = how deep
uniform float now = 0.0;
uniform float life = 300.0;
uniform bool ribbon = false;          // a long line of tire track (UV.y in metres)
uniform float pull = 0.1;
varying flat vec4 inst;
varying vec3 tx;
varying vec3 ty;

float tread(vec2 p) {
	float edge = smoothstep(0.0, 0.14, p.x) * smoothstep(1.0, 0.86, p.x);
	float bar = abs(fract(p.y * 5.5 + abs(p.x - 0.5) * 1.3) - 0.5) * 2.0;
	return edge * (0.42 + 0.58 * smoothstep(0.3, 0.62, bar));
}
float deep(vec2 p, int cell) {
	if (ribbon || cell == 10) {
		return tread(p);
	}
	vec2 q = clamp(p, 0.015, 0.985);
	return textureLod(tex, (q + vec2(float(cell % 4), float(cell / 4))) / vec2(4.0, 4.0), 0.0).a;
}

void vertex() {
	inst = ribbon ? vec4(10.0, -1.0, 1.0, 0.0) : INSTANCE_CUSTOM;
	mat3 m = mat3(MODELVIEW_MATRIX);
	tx = ribbon ? m * TANGENT : normalize(m[0]);
	ty = ribbon ? m * cross(TANGENT, NORMAL) : normalize(m[2]);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(m * NORMAL);
	float d = length(VERTEX);
	VERTEX *= 1.0 - min(pull * (inst.w > 1.5 ? 3.5 : 1.0), d * 0.3) / max(d, 0.01);
}

void fragment() {
	int cell = int(inst.x + 0.5);
	vec2 uv = UV;
	if (mod(inst.w, 2.0) > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float h = deep(uv, cell);
	float d = length(VERTEX);
	float e = ribbon ? 0.05 : 0.02;
	float near = 1.0 - smoothstep(6.0, 18.0, d);
	if (near > 0.0) {
		vec2 g = vec2(deep(uv + vec2(e, 0.0), cell) - deep(uv - vec2(e, 0.0), cell), deep(uv + vec2(0.0, e), cell) - deep(uv - vec2(0.0, e), cell));
		NORMAL = normalize(NORMAL + (tx * g.x + ty * g.y) * 0.9 * near);
	}
	float age = inst.y < 0.0 ? 1.0 : 1.0 - smoothstep(life * 0.7, life, now - inst.y);
	float rim = smoothstep(0.02, 0.16, h) * (1.0 - smoothstep(0.2, 0.42, h));          // earth pushed up round the edge
	ALBEDO = cell == 11 ? vec3(0.13, 0.004, 0.003) : mix(mix(vec3(0.02, 0.013, 0.008), vec3(0.006, 0.004, 0.003), h), vec3(0.14, 0.097, 0.058), rim);
	ROUGHNESS = cell == 11 ? 0.35 : 0.95;
	ALPHA = max(smoothstep(0.1, 0.5, h) * 0.94, rim * 0.4) * inst.z * age * (1.0 - smoothstep(38.0, 60.0, d));
}
