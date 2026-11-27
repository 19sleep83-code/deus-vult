shader_type spatial;
// Hanging cloth banner: fixed at the top edge, gently waving in the hot wind from the fires.
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float strength = 0.08;
uniform float speed = 1.6;

void vertex() {
	float v = UV.y;                         // 0 at the top
	float t = TIME * speed + NODE_POSITION_WORLD.x * 0.7;
	float w = sin(t + UV.x * 2.5 + v * 3.0) * 0.6 + sin(t * 1.7 + v * 5.0) * 0.4;
	VERTEX.z += w * strength * v * v;
	VERTEX.x += sin(t * 0.8) * 0.02 * v;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < 0.5) discard;
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	if (!FRONT_FACING) { ALBEDO *= 0.75; NORMAL = -NORMAL; }
	BACKLIGHT = vec3(0.35, 0.3, 0.25);
}
