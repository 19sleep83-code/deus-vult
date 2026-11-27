shader_type spatial;
// Castle masonry in world space (triplanar), with a dithered see-through hole where the wall stands between the
// camera and the hero (walls south of the hero, above knee height).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile = 0.36;
uniform float normal_strength = 1.2;
uniform vec3 see_pos = vec3(0.0, -100.0, 0.0);
uniform float see_radius = 2.6;
uniform float soot = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

void fragment() {
	// see-through
	vec2 d = wpos.xz - see_pos.xz;
	float behind = step(see_pos.z + 0.4, wpos.z);
	float near = 1.0 - smoothstep(see_radius * 0.6, see_radius, length(d * vec2(0.8, 1.2)));
	float high = smoothstep(0.6, 1.4, wpos.y);
	float cut = behind * near * high * 0.85;
	if (cut > bayer4(FRAGCOORD.xy)) discard;

	vec3 n = abs(wnrm);
	n = pow(n, vec3(4.0));
	n /= (n.x + n.y + n.z);
	vec2 ux = wpos.zy * tile, uy = wpos.xz * tile, uz = wpos.xy * tile;
	vec3 a = texture(albedo_tex, ux).rgb * n.x + texture(albedo_tex, uy).rgb * n.y + texture(albedo_tex, uz).rgb * n.z;
	vec3 nm = texture(normal_tex, ux).rgb * n.x + texture(normal_tex, uy).rgb * n.y + texture(normal_tex, uz).rgb * n.z;
	float m = texture(macro_noise, wpos.xz * 0.06 + wpos.y * 0.03).r;
	a *= mix(vec3(0.9, 0.93, 1.0), vec3(1.06, 1.0, 0.92), m) * tint.rgb;
	// soot near the ground and streaks from the fires
	float sootf = soot * (1.0 - smoothstep(0.0, 2.4, wpos.y)) * smoothstep(0.35, 0.7, m);
	a *= 1.0 - clamp(sootf, 0.0, 0.7);
	a *= mix(0.78, 1.0, smoothstep(0.0, 0.6, wpos.y));   // darker plinth
	ALBEDO = a;
	ROUGHNESS = 0.9;
	SPECULAR = 0.35;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_strength;
}
