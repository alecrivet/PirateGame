shader_type spatial;
// Pirate models have a magenta coat. This swaps it for the player's own color and keeps the shading.
uniform vec3 coat : source_color = vec3(0.7, 0.1, 0.1);

void fragment() {
	vec3 painted = COLOR.rgb;
	bool is_coat = painted.g < 0.01 && painted.r > 0.02 && abs(painted.r - painted.b) < 0.02;
	ALBEDO = is_coat ? coat * painted.r : painted;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
