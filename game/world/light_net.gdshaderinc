// The moving net of light that waves throw. Working it out for every pixel would be slow, so light_net.gdshader draws
// all its moments once, side by side in one picture, and everything else looks them up.

// Pixels along each side of one moment. LightNet.SIZE is this times MOMENTS_ACROSS.
const int TILE = 96;
const int MOMENTS_ACROSS = 10;
const float MOMENTS_PER_SECOND = 16.0;

// Two fixed random numbers from 0 to 1 for each square.
vec2 random_at(vec2 middle) {
	uvec2 bits = uvec2(ivec2(floor(middle))) * uvec2(1597334677u, 3812015801u);
	uint mixed = (bits.x ^ bits.y) * 1597334677u;
	mixed ^= mixed >> 16u;
	return vec2(float(mixed & 0xffffu), float((mixed * 2654435769u) >> 16u)) / 65535.0;
}
