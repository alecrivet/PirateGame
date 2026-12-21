shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
// Raises each square of the ocean mesh to the height of the waves at its middle, then colors it by height.

// ---- The waves. This part must match wave_field.gd, which fills in "waves" every frame. ----
uniform vec4 waves[3];

// Distant waves are flattened, because squares out there are too wide to show them without flicker.
// Up to FULL wavelengths away this is exactly WaveField.height().
const float FULL = 8.0;
const float FLAT = 16.0;

float wave_height(vec2 at, float distance_away) {
	float total = 0.0;
	for (int i = 0; i < waves.length(); i++) {
		float wavelengths_away = distance_away * length(waves[i].xy) / TAU;
		float strength = 1.0 - smoothstep(FULL, FLAT, wavelengths_away);
		total += strength * waves[i].z * sin(dot(waves[i].xy, at) + waves[i].w);
	}
	return total;
}

float highest_wave() {
	float total = 0.0;
	for (int i = 0; i < waves.length(); i++) {
		total += waves[i].z;
	}
	return total;
}
// ---- End of the waves. ----

// Meters between the steps the water moves in.
uniform float step_height = 0.125;
// From the bottom of a wave to the top.
uniform vec3 color_lowest : source_color = vec3(0.05, 0.24, 0.40);
uniform vec3 color_low : source_color = vec3(0.07, 0.31, 0.48);
uniform vec3 color_middle : source_color = vec3(0.09, 0.38, 0.55);
uniform vec3 color_high : source_color = vec3(0.14, 0.46, 0.62);
uniform vec3 color_highest : source_color = vec3(0.24, 0.57, 0.69);

// How much squares near the camera differ in brightness, so single squares can be made out.
uniform float square_variety = 0.05;

varying flat vec3 square_normal;
varying flat float square_top;
varying flat vec3 square_color;
varying flat float square_shade;

float square_height(vec2 middle, vec3 eye) {
	return floor(wave_height(middle, distance(middle, eye.xz)) / step_height + 0.5) * step_height;
}

// A fixed random number from 0 to 1 for each square.
float random_at(vec2 middle) {
	uvec2 bits = uvec2(ivec2(floor(middle))) * uvec2(1597334677u, 3812015801u);
	uint mixed = (bits.x ^ bits.y) * 1597334677u;
	return float((mixed ^ (mixed >> 16u)) & 0xffffu) / 65535.0;
}

vec3 color_at(float height) {
	float share = height / highest_wave();
	if (share < -0.5) return color_lowest;
	if (share < -0.15) return color_low;
	if (share < 0.15) return color_middle;
	if (share < 0.5) return color_high;
	return color_highest;
}

void vertex() {
	vec2 own_middle = (MODEL_MATRIX * vec4(UV.x, 0.0, UV.y, 1.0)).xz;
	vec2 toward_middle = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xz;
	float own = square_height(own_middle, CAMERA_POSITION_WORLD);
	float toward = square_height(toward_middle, CAMERA_POSITION_WORLD);
	// Walls belong to the higher square and face the lower one.
	bool owned = own >= toward;
	square_normal = owned ? NORMAL : -NORMAL;
	square_top = max(own, toward);
	square_shade = random_at(owned ? own_middle : toward_middle);
	if (VERTEX.y < 0.0) {
		// The sheet under the waves stays flat, in the middle color.
		square_top = 0.0;
	} else {
		VERTEX.y = own;
	}
	square_color = color_at(square_top);
}

void fragment() {
	float away = length(VERTEX);
	float pixels_per_meter = abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / away;
	// Steps too small to fill a pixel would flicker, so they lose their shading as they shrink.
	float step_visible = smoothstep(1.0, 3.0, step_height * pixels_per_meter);
	// Near the horizon one pixel covers many meters of water, so waves blend into the middle color.
	float above = max(abs(CAMERA_POSITION_WORLD.y - square_top), 0.5);
	float meters_per_pixel = away / (above * pixels_per_meter);
	float waves_visible = 1.0 - smoothstep(6.0, 30.0, meters_per_pixel);
	float squares_visible = 1.0 - smoothstep(0.15, 0.6, meters_per_pixel);

	vec3 normal = normalize(mix(vec3(0.0, 1.0, 0.0), square_normal, step_visible));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ALBEDO = mix(color_middle, square_color, waves_visible);
	ALBEDO *= 1.0 + (square_shade - 0.5) * 2.0 * square_variety * squares_visible;
	ROUGHNESS = 1.0;
}
