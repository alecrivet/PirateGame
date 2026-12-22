shader_type canvas_item;
// Draws every moment of the net of light. Its lines are the borders between cells around points that wander.
// It repeats at the edges, and the last moment leads back to the first.

#include "light_net.gdshaderinc"

const int HOLES = 7;

void fragment() {
	ivec2 pixel = ivec2(UV * float(TILE * MOMENTS_ACROSS));
	ivec2 moment = pixel / TILE;
	float turn = TAU * float(moment.y * MOMENTS_ACROSS + moment.x) / float(MOMENTS_ACROSS * MOMENTS_ACROSS);
	vec2 at = (vec2(pixel % TILE) + 0.5) / float(TILE) * float(HOLES);
	// Squares of distances, until the end.
	float nearest = 9.0;
	float second = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int z = -1; z <= 1; z++) {
			vec2 cell = floor(at) + vec2(float(x), float(z));
			vec2 chance = random_at(mod(cell, float(HOLES)) + 0.5);
			// Once or twice around in the whole loop.
			vec2 apart = at - cell - 0.5 - 0.42 * sin(TAU * chance + turn * (1.0 + floor(chance.yx * 2.0)));
			float away = dot(apart, apart);
			second = min(second, max(nearest, away));
			nearest = min(nearest, away);
		}
	}
	float gap = sqrt(second) - sqrt(nearest);
	// Bright lines with dim edges, and nothing in between.
	COLOR = vec4(vec3(gap < 0.06 ? 1.0 : gap < 0.14 ? 0.4 : 0.0), 1.0);
}
