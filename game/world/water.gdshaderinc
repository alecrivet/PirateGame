// What the water looks like at a place, for everything that draws it: ocean.gdshader from above and from below,
// and under_water.gdshader from inside.

#include "light_net.gdshaderinc"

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

// Meters between the steps the water moves in. Ocean.STEP must be the same.
const float STEP = 0.125;

// The height that the square of water with this middle is drawn at.
float square_height(vec2 middle, vec3 eye) {
	return floor(wave_height(middle, distance(middle, eye.xz)) / STEP + 0.5) * STEP;
}

// ---- The colors of the water, drawn by SeaChart. Each chart has one layer per color, from the bottom of a wave to the top. ----
uniform sampler2DArray near_colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Where the chart starts in the world (xy) and how wide it is (z), in meters.
uniform vec3 near_chart;

const int LOWEST = 0;
const int LOW = 1;
const int MIDDLE = 2;
const int HIGH = 3;
const int HIGHEST = 4;

// ---- The light, from DayLook. ----
// Toward the sun or the moon, whichever is up.
uniform vec3 to_light;
uniform vec3 direct_light;
uniform vec3 shade_light;
// Seconds, for whatever moves in the water.
uniform float moment;

// All the light on flat water.
vec3 daylight() {
	return shade_light + direct_light * max(to_light.y, 0.0);
}

// What gets in through the surface: nearly all of the sun's, but little of the sky's. So it's close to black at night,
// while the surface overhead still shows.
vec3 light_below() {
	return shade_light * 0.4 + direct_light * max(to_light.y, 0.0) * 1.2;
}

float brightness(vec3 light) {
	return dot(light, vec3(0.2126, 0.7152, 0.0722));
}

// Where the sun or moon seems to be from under water, which bends its light.
vec3 to_bent_light() {
	return -refract(-to_light, vec3(0.0, 1.0, 0.0), 0.75);
}

// Drawn by LightNet.
uniform sampler2D net_moments : filter_nearest, repeat_disable;

// How bright the net of light is here: 1 on its lines, 0.4 beside them, 0 between. It's made of squares this many
// meters wide, and its holes are about 14 of them across.
float light_net(vec2 at, float square) {
	int now = int(moment * MOMENTS_PER_SECOND) % (MOMENTS_ACROSS * MOMENTS_ACROSS);
	ivec2 pixel = ivec2(mod(floor(at / square), float(TILE)));
	return texelFetch(net_moments, ivec2(now % MOMENTS_ACROSS, now / MOMENTS_ACROSS) * TILE + pixel, 0).r;
}
