shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Gives every player a slightly different skin or hair colour, so the team
// does not look like copies of one body.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.75;
uniform float use_tex : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 t = mix(vec3(1.0), texture(tex, UV).rgb, use_tex);
	ALBEDO = t * tint.rgb;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.35;
}
