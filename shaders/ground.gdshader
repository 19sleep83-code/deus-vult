shader_type spatial;
// Cobblestone ground in world space: per-area colour variation, dirt and ash patches, damp spots.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.42;
uniform float normal_strength = 1.3;
uniform vec4 dirt_color : source_color = vec4(0.16, 0.13, 0.1, 1.0);
uniform vec4 ash_color : source_color = vec4(0.32, 0.31, 0.3, 1.0);
uniform float scorch = 0.0;
uniform vec4 tint : source_color = vec4(1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * tile;
	vec3 alb = texture(albedo_tex, uv).rgb;
	float m1 = texture(macro_noise, wpos.xz * 0.045).r;
	float m2 = texture(macro_noise, wpos.xz * 0.11 + vec2(0.37, 0.71)).r;
	float m3 = texture(macro_noise, wpos.xz * 0.23 + vec2(0.13, 0.29)).r;
	// large-scale tint: warmer / colder stone areas
	alb *= mix(vec3(0.92, 0.95, 1.04), vec3(1.08, 1.0, 0.9), m1);
	// dirt creeping out of the joints and in patches
	float joint = 1.0 - smoothstep(0.25, 0.55, dot(alb, vec3(0.333)));
	float dirt = smoothstep(0.5, 0.75, m2 + joint * 0.25);
	alb = mix(alb, dirt_color.rgb, dirt * 0.75);
	// ash fallen from the sky
	float ash = smoothstep(0.62, 0.8, m3) * 0.6;
	alb = mix(alb, ash_color.rgb, ash);
	// damp spots (darker, shinier)
	float wet = smoothstep(0.66, 0.8, m1 * 0.6 + m3 * 0.5);
	alb *= 1.0 - wet * 0.35;
	// burnt ground: black char with grey ash and glowing embers in the joints
	if (scorch > 0.0) {
		float s = smoothstep(0.2, 0.7, m2 * 0.7 + m3 * 0.6) * scorch;
		alb = mix(alb, vec3(0.05, 0.045, 0.04), s * 0.85);
		alb = mix(alb, vec3(0.35, 0.34, 0.33), smoothstep(0.7, 0.9, m3) * scorch * 0.6);
		EMISSION = vec3(1.0, 0.35, 0.08) * joint * smoothstep(0.55, 0.75, m2) * scorch * 1.6;
		wet = 0.0;
	}
	ALBEDO = alb * tint.rgb;
	ROUGHNESS = mix(0.88, 0.25, wet) + ash * 0.1;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - wet * 0.6) * (1.0 - ash * 0.5);
	SPECULAR = 0.4;
}
