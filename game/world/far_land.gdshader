shader_type spatial;
render_mode specular_disabled;
// Colors far islands, and leaves out every chunk whose real blocks are drawn.

// One pixel for each chunk around the middle one, wrapping around: white where the real blocks are.
uniform sampler2D near_chunks : filter_nearest, repeat_enable, hint_default_black;
// The middle chunk. Pixels only count within half the picture of it.
uniform vec2 middle;

const float CHUNK = 32.0;

varying flat vec3 side;
varying vec3 place;

void vertex() {
	side = NORMAL;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Half a meter in, or walls on the edge of a chunk would be counted with the chunk next to them.
	vec2 chunk = floor((place - side * 0.5).xz / CHUNK);
	vec2 size = vec2(textureSize(near_chunks, 0));
	vec2 away = abs(chunk - middle);
	if (max(away.x, away.y) < size.x * 0.5 && texture(near_chunks, (chunk + 0.5) / size).r > 0.5) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
