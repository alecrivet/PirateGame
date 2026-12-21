shader_type sky;
// Blocky sky: a square sun, a square moon opposite it, and square stars that turn with them.
// Colors and directions come from DayLook, through DayNight.

uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 to_sun;
// The line everything in the sky turns around.
uniform vec3 axis;
uniform vec3 sun_color : source_color;
uniform vec3 moon_color : source_color;
uniform float stars;

// Half the width of each square, as a slope: 0.05 is about 3 degrees.
const float SUN_SIZE = 0.055;
const float MOON_SIZE = 0.04;
const float STAR_CELLS = 28.0;

float random(vec3 cell) {
	cell = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	cell += dot(cell, cell.yxz + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

// 1 inside a square of this size around the direction "ahead", else 0.
float square(vec3 place, float ahead, float size) {
	vec2 spot = abs(place.xy) / max(ahead, 0.001);
	return ahead > 0.0 ? step(max(spot.x, spot.y), size) : 0.0;
}

// One star at most in each cell of a cube around the viewer.
float star(vec3 place) {
	vec3 side = abs(place);
	float widest = max(side.x, max(side.y, side.z));
	vec3 face = step(vec3(widest), side) * sign(place);
	vec3 spot = place / widest * STAR_CELLS;
	// Along the face's own direction there is only one layer of cells.
	vec3 cell = mix(floor(spot), face * STAR_CELLS * 2.0, abs(face));
	vec3 inside = mix(abs(spot - floor(spot) - 0.5), vec3(0.0), abs(face));
	float chance = random(cell + 100.0);
	float size = 0.04 + 0.05 * random(cell + 300.0);
	return chance > 0.8 && max(inside.x, max(inside.y, inside.z)) < size ? 0.4 + 0.6 * random(cell + 200.0) : 0.0;
}

void sky() {
	float height = EYEDIR.y;
	vec3 color = mix(horizon_color, top_color, pow(clamp(height, 0.0, 1.0), 0.5));
	// Below the horizon only shows past the edge of the sea.
	color = mix(color, horizon_color * 0.6, clamp(-height * 4.0, 0.0, 1.0));

	vec3 along = cross(to_sun, axis);
	vec3 place = vec3(dot(EYEDIR, axis), dot(EYEDIR, along), dot(EYEDIR, to_sun));
	float above = smoothstep(-0.01, 0.02, height);

	float glow = pow(clamp(place.z, 0.0, 1.0), 12.0) * smoothstep(-0.25, 0.0, to_sun.y);
	color = mix(color, sun_color, glow * 0.35);
	if (!AT_CUBEMAP_PASS) {
		color += star(place) * stars * above;
		color = mix(color, sun_color * 1.6, square(place, place.z, SUN_SIZE) * above);
		color = mix(color, moon_color * 1.1, square(place, -place.z, MOON_SIZE) * above);
	}
	COLOR = color;
}
