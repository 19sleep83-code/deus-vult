shader_type spatial;
// Character cape with per-figure hit flash / tint (fx_emit), optional normal map and ragged alpha-cut hem (fur).
// Based on res://shaders/cape.gdshader. Cloth cape hanging from the shoulders. The grid mesh only provides UVs; the shape is computed here so it can
// flow back while running and sway while spinning (same model as the browser version, smoother).
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float w0 = 0.24;
uniform float w1 = 0.38;
uniform float len = 0.5;
uniform float wrap = 0.07;
uniform float rest = 0.22;
uniform float flow = 0.06;
uniform float sway = 0.0;
uniform float wave = 0.0;
uniform float roughness_v = 0.85;
uniform vec3 fx_emit = vec3(0.0);
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_s = 0.0;
uniform float alpha_cut = 0.0;
uniform vec2 uv_scale = vec2(1.0);

const int STEPS = 14;
const float ROWS = 7.0;

vec3 cape_p(float u01, float v) {
	float u = u01 * 2.0 - 1.0;
	float y = 0.0, z = 0.0;
	float dl = len * v / float(STEPS);
	for (int i = 0; i < STEPS; i++) {
		float vv = v * (float(i) + 0.5) / float(STEPS);
		float ang = rest * 0.5 + flow * pow(vv + 1.0 / (ROWS - 1.0), 1.3) + sin(wave * 0.7 + u) * 0.03 * vv;
		y -= cos(ang) * dl;
		z -= sin(ang) * dl;
	}
	float w = mix(w0, w1, v);
	float wr = wrap * (1.0 - v * 0.55);
	float x = u * w * 0.5;
	float zc = -(1.0 - u * u) * wr + wr;
	return vec3(x + sway * v * v * 0.06, y, z + zc - wr + sin(wave + u * 2.2 + v * 3.0) * 0.008 * v);
}

void vertex() {
	float u = UV.x, v = UV.y;
	vec3 p = cape_p(u, v);
	vec3 du = cape_p(min(u + 0.02, 1.0), v) - cape_p(max(u - 0.02, 0.0), v);
	vec3 dv = cape_p(u, min(v + 0.02, 1.0)) - cape_p(u, max(v - 0.02, 0.0));
	VERTEX = p;
	NORMAL = normalize(cross(dv, du));
}

void fragment() {
	vec4 c = texture(albedo_tex, UV * uv_scale) * tint;
	if (alpha_cut > 0.0 && c.a < alpha_cut) { discard; }
	ALBEDO = c.rgb;
	if (normal_s > 0.0) {
		NORMAL_MAP = texture(normal_tex, UV * uv_scale).rgb;
		NORMAL_MAP_DEPTH = normal_s;
	}
	EMISSION = fx_emit;
	ROUGHNESS = roughness_v;
	SPECULAR = 0.3;
	// darker inside face, soft sheen at the edges
	if (!FRONT_FACING) { ALBEDO *= 0.82; NORMAL = -NORMAL; }
	BACKLIGHT = vec3(0.15);
}
