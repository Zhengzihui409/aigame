shader_type canvas_item;
render_mode unshaded;

uniform vec4 mist;
uniform bool eclipse;

void fragment() {
	// Use valley.svg coordinates, independent of the window's crop.
	vec2 p = UV * vec2(1920.0, 720.0) - vec2(576.0, 167.0);
	float d = length(p);
	float luma = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 tint = luma * mist.rgb;
	if (eclipse) {
		float rim = 1.0 - smoothstep(54.0, 58.0, d);
		float shadow = 1.0 - smoothstep(49.0, 56.0, length(p + vec2(4.0, 5.0)));
		tint += vec3(0.32, 0.035, 0.012) * exp(-abs(d - 56.0) * 0.022);
		tint = mix(tint, vec3(1.0, 0.33, 0.18), rim);
		tint = mix(tint, vec3(0.13, 0.01, 0.04), rim * shadow);
	}
	float strength = mist.a * (1.0 - smoothstep(305.0, 444.0, UV.y * 720.0));
	COLOR.rgb = mix(COLOR.rgb, tint, strength);
}
