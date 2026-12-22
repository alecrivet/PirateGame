shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
// Raises each square of the ocean mesh to the height of the waves at its middle, then colors it by height.
// From below, the same squares are a bright, shimmering ceiling.

#include "water.gdshaderinc"

// Like the near chart, but rougher and reaching past the horizon.
uniform sampler2DArray far_colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 far_chart;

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

// How much squares near the camera differ in brightness, so single squares can be made out.
uniform float square_variety = 0.05;

// Farther than this the net on the ceiling is too fine to draw.
const float NET_ENDS = 70.0;

// How a square looks from below.
vec3 ceiling(vec3 at, vec3 eye) {
	float away = distance(at, eye);
	vec3 looking = (at - eye) / away;
	vec3 color = textureLod(near_colors, vec3((at.xz - near_chart.xy) / near_chart.z, float(HIGHEST)), 0.0).rgb;
	// Water bends light, so the whole sky shows through a round window overhead. Past its edge the ceiling mirrors the deep.
	float window = smoothstep(0.45, 0.8, looking.y);
	float net = away < NET_ENDS ? light_net(at.xz, 0.25) * (1.0 - smoothstep(NET_ENDS * 0.5, NET_ENDS, away)) : 0.0;
	vec3 light = daylight() * color * (mix(0.25, 0.9, window) + net * mix(0.2, 0.7, window));
	// The sun or moon, in squares of half a meter.
	vec3 square = vec3(floor(at.x * 2.0) * 0.5 + 0.25, at.y, floor(at.z * 2.0) * 0.5 + 0.25);
	float toward = dot(normalize(square - eye), to_bent_light());
	float glare = toward > 0.985 ? 1.6 : toward > 0.94 ? 0.5 + 0.5 * net : toward > 0.86 ? 0.15 + 0.5 * net : 0.0;
	return light + direct_light * glare;
}

varying flat vec3 square_normal;
varying flat float square_top;
varying flat int square_layer;
varying vec3 place;
varying flat float square_shade;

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
	square_shade = random_at(owned ? own_middle : toward_middle).x;
	if (VERTEX.y < 0.0) {
		// The sheet under the waves stays flat, in the middle color.
		square_top = 0.0;
	} else {
		VERTEX.y = own;
	}
	square_layer = layer_at(square_top);
	place = VERTEX;
}

void fragment() {
	float away = length(VERTEX);
	float pixels_per_meter = abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / away;
	// Steps too small to fill a pixel would flicker, so they lose their shading as they shrink.
	float step_visible = smoothstep(1.0, 3.0, STEP * pixels_per_meter);
	// Near the horizon one pixel covers many meters of water, so waves blend into the middle color.
	float above = max(abs(CAMERA_POSITION_WORLD.y - square_top), 0.5);
	float meters_per_pixel = away / (above * pixels_per_meter);
	float waves_visible = 1.0 - smoothstep(6.0, 30.0, meters_per_pixel);
	float squares_visible = 1.0 - smoothstep(0.15, 0.6, meters_per_pixel);

	vec3 normal = normalize(mix(vec3(0.0, 1.0, 0.0), square_normal, step_visible));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	vec2 right = dFdx(place.xz);
	vec2 down = dFdy(place.xz);
	ROUGHNESS = 1.0;
	if (CAMERA_POSITION_WORLD.y < square_top && dot(place - CAMERA_POSITION_WORLD, square_normal) > 0.0) {
		ALBEDO = vec3(0.0);
		EMISSION = ceiling(place, CAMERA_POSITION_WORLD);
	} else {
		// Walls stand on the line between two square meters, so look a little inside the one they belong to.
		vec2 at = place.xz - normalize(square_normal).xz * 0.5;
		vec3 middle_color = water_color(MIDDLE, at, right, down, CAMERA_POSITION_WORLD.xz);
		vec3 square_color = water_color(square_layer, at, right, down, CAMERA_POSITION_WORLD.xz);
		ALBEDO = mix(middle_color, square_color, waves_visible);
		ALBEDO *= 1.0 + (square_shade - 0.5) * 2.0 * square_variety * squares_visible;
	}
}
