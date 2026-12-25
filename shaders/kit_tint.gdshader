shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Team kit for the player model. The model's shirt and trousers were painted
// white with blue piping; color_map paints each region with its own flat
// colour (shirt, trousers, trim) and the painted cloth detail (shading,
// stitching) is kept as a brightness multiplier on top.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D color_map : source_color, filter_linear, repeat_disable;
uniform vec4 shirt : source_color = vec4(0.12, 0.32, 0.72, 1.0);
uniform vec4 pants : source_color = vec4(0.1, 0.22, 0.5, 1.0);
uniform vec4 trim : source_color = vec4(0.98, 0.55, 0.12, 1.0);
// 0: use the painted kit texture (keeps its cloth detail); 1: flat colour map only
uniform float map_mode : hint_range(0.0, 1.0) = 0.0;
uniform float fabric : hint_range(0.0, 0.5) = 0.08;
// a soft side stripe / gradient like a modern limited-overs shirt
uniform float gradient : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 base = texture(color_map, UV).rgb;
	vec3 t = texture(tex, UV).rgb;
	// cloth detail: brightness of the painted white kit around its own mean
	float lum = dot(t, vec3(0.299, 0.587, 0.114));
	float detail = clamp(lum / 0.80, 0.55, 1.12);
	vec3 c = base * mix(detail, 1.0, map_mode);
	if (gradient > 0.0) {
		float g = smoothstep(0.45, 0.80, UV.y);
		c = mix(c, c * 0.78, g * gradient);
	}
	// fine fabric weave so the shirt is not a flat colour
	float n = hash21(floor(UV * vec2(520.0, 900.0)));
	c *= 1.0 + (n - 0.5) * fabric;
	ALBEDO = c;
	ROUGHNESS = mix(0.84, 0.55, wet);
	SPECULAR = 0.3;
}
