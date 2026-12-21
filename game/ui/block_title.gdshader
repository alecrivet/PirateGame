shader_type canvas_item;
// Turns small smooth letters into solid blocks with a lit top and a dark side, and rolls them like a swell.

uniform vec4 face : source_color;
uniform vec4 side : source_color;

const float DEPTH = 2.0;

bool solid(sampler2D words, vec2 block, vec2 size) {
	return texture(words, (block + 0.5) / size).a > 0.5;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 block = floor(UV * size);
	// Whole blocks only, so the letters step up and down instead of bending.
	block.y -= round(1.4 * sin(block.x * 0.09 - TIME * 1.6));
	COLOR = vec4(0.0);
	for (float back = DEPTH; back > 0.0; back -= 1.0) {
		if (solid(TEXTURE, block - vec2(back), size)) {
			COLOR = side;
		}
	}
	if (solid(TEXTURE, block, size)) {
		bool top = !solid(TEXTURE, block - vec2(0.0, 1.0), size);
		COLOR = vec4(face.rgb * (top ? 1.18 : 1.0), 1.0);
	}
}
