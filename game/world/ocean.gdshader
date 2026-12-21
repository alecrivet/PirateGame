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

// ---- The colors of the water, drawn by SeaChart. Each chart has one layer per color, from the bottom of a wave to the top. ----
uniform sampler2DArray near_colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray far_colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Where each chart starts in the world (xy) and how wide it is (z), in meters.
uniform vec3 near_chart;
uniform vec3 far_chart;

const int LOWEST = 0;
const int LOW = 1;
const int MIDDLE = 2;
const int HIGH = 3;
const int HIGHEST = 4;
// The near chart fades into the far one between these distances from the camera, as shares of its width.
// It always reaches at least 0.4 around the camera, unless that has just jumped somewhere else.
const float FADE_START = 0.32;
const float FADE_END = 0.4;

vec3 chart_color(sampler2DArray colors, vec3 chart, int layer, vec2 at, vec2 right, vec2 down) {
	return textureGrad(colors, vec3((at - chart.xy) / chart.z, float(layer)), right / chart.z, down / chart.z).rgb;
}

// Each square meter has one color, which depends only on where it is and never on how it is drawn, so nothing
// changes as the camera moves. "right" and "down" are the meters to the next pixels, to pick a mipmap by.
vec3 water_color(int layer, vec2 at, vec2 right, vec2 down, vec2 eye) {
	vec2 middle = floor(at) + 0.5;
	vec2 share = abs((middle - near_chart.xy) / near_chart.z - 0.5);
	float near = max(share.x, share.y) < 0.5 ? 1.0 - smoothstep(FADE_START, FADE_END, distance(middle, eye) / near_chart.z) : 0.0;
	vec3 color = vec3(0.0);
	if (near < 1.0) color += (1.0 - near) * chart_color(far_colors, far_chart, layer, middle, right, down);
	if (near > 0.0) color += near * chart_color(near_colors, near_chart, layer, middle, right, down);
	return color;
}
// ---- End of the colors. ----

// How much squares near the camera differ in brightness, so single squares can be made out.
uniform float square_variety = 0.05;

varying flat vec3 square_normal;
varying flat float square_top;
varying flat int square_layer;
varying vec2 place;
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

int layer_at(float height) {
	float share = height / highest_wave();
	if (share < -0.5) return LOWEST;
	if (share < -0.15) return LOW;
	if (share < 0.15) return MIDDLE;
	if (share < 0.5) return HIGH;
	return HIGHEST;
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
	square_layer = layer_at(square_top);
	place = VERTEX.xz;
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
	vec2 right = dFdx(place);
	vec2 down = dFdy(place);
	// Walls stand on the line between two square meters, so look a little inside the one they belong to.
	vec2 at = place - normalize(square_normal).xz * 0.5;
	vec3 middle_color = water_color(MIDDLE, at, right, down, CAMERA_POSITION_WORLD.xz);
	vec3 square_color = water_color(square_layer, at, right, down, CAMERA_POSITION_WORLD.xz);
	ALBEDO = mix(middle_color, square_color, waves_visible);
	ALBEDO *= 1.0 + (square_shade - 0.5) * 2.0 * square_variety * squares_visible;
	ROUGHNESS = 1.0;
}
