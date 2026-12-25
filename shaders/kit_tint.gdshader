shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Swaps the model's green shirt and blue pants for the team colours.
// Skin, hair and shoes keep the original texture.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 shirt : source_color = vec4(0.12, 0.32, 0.72, 1.0);
uniform vec4 pants : source_color = vec4(0.1, 0.22, 0.5, 1.0);
uniform vec4 trim : source_color = vec4(0.98, 0.55, 0.12, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.92;

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	// shirt: green or olive (green over blue, red close to green)
	float shirt_k = step(0.05, t.g - t.b) * step(t.r - t.g, 0.10);
	float b = t.b - max(t.r, t.g);
	vec3 c = t;
	if (shirt_k > 0.5) {
		c = shirt.rgb * (0.55 + t.g * 0.9);
	} else if (b > 0.04) {
		c = pants.rgb * (0.55 + t.b * 0.9);
	}
	ALBEDO = mix(t, c, strength);
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
}
