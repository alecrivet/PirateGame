shader_type spatial;
render_mode blend_premul_alpha, unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
// Fills the view with water, wherever the view starts below the surface. Drawn over everything solid: it finds out
// how far away each pixel is, dims it as that much water would, and puts the water's own color in front.
// It never reads the picture behind it, only the depth, because copying that would cost more than all the rest.

#include "water.gdshaderinc"

uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
// See UnderWater.tint_of().
uniform vec3 tint : source_color;
// Without the moon, which is too weak to throw a net of light.
uniform vec3 sun_light;
// Whether the camera is so close to the surface that a wave could cross the screen.
uniform bool at_surface;

// Nothing shows from farther than this many meters, however clear the water.
uniform float farthest;

const int STEPS = 5;
// Only this share of the light gets through as much water as you can see through: e to the power of -FADE.
const float FADE = 4.0;
// Farther than this the net of light is too fine to draw.
const float NET_ENDS = 45.0;
// How brightly the net shows on things, whatever their color.
const float NET_LIGHT = 0.35;

// Thick water this far off, or farther, fades in over about as many meters again. From clear water it would be a wall.
const float SOFTENS = 1.5;

// The water's color this far away, and in alpha how much of the view it hides in each meter. SeaColors packs its root.
// Farther off it is blurred, and hides less.
vec4 murk_at(vec2 at, float away) {
	vec4 murk = textureLod(near_colors, vec3((at - near_chart.xy) / near_chart.z, float(LOWEST)), log2(1.0 + away / 16.0));
	murk.a = min(murk.a * murk.a, SOFTENS / away);
	return murk;
}

// The share of the light lost in each meter going down.
float gloom_at(vec2 at) {
	float root = textureLod(near_colors, vec3((at - near_chart.xy) / near_chart.z, float(LOW)), 0.0).a;
	return root * root;
}

// Where the view through this pixel starts, just in front of the camera, and where it is a meter further ahead.
varying vec3 start;
varying vec3 ahead;
// The same for the whole screen.
varying flat float gloom;
varying flat vec3 sun;
varying flat vec3 light;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	vec4 near = INV_PROJECTION_MATRIX * POSITION;
	near /= near.w;
	start = (INV_VIEW_MATRIX * vec4(near.xyz, 1.0)).xyz;
	ahead = mat3(INV_VIEW_MATRIX) * (near.xyz / -near.z);
	gloom = gloom_at(CAMERA_POSITION_WORLD.xz);
	sun = to_bent_light();
	light = light_below();
}

void fragment() {
	// Each pixel is in or out of the water by itself, so that a wave crossing the screen has a clean edge.
	if (at_surface && start.y >= square_height(floor(start.xz) + 0.5, start)) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	float depth = texture(depths, SCREEN_UV).r;
	vec3 place = eye + ahead * PROJECTION_MATRIX[3][2] / (depth + PROJECTION_MATRIX[2][2]);
	float away = distance(place, eye);
	vec3 looking = (place - eye) / away;

	// From the eye outward, in steps that get longer. They end at the same distances for every pixel, or bands would show.
	float shows = 1.0;
	vec3 water = vec3(0.0);
	vec3 glow = vec3(0.0);
	float from = 0.0;
	for (int i = 1; i <= STEPS && from < away && shows > 0.01; i++) {
		float share = float(i) / float(STEPS);
		float to = min(farthest * share * share * share, away);
		float middle = (from + to) * 0.5;
		vec3 at = eye + looking * middle;
		vec4 murk = murk_at(at.xz, middle);
		float passes = exp(-FADE * murk.a * (to - from));
		glow = murk.rgb * exp(min(at.y, 0.0) * gloom);
		water += shows * (1.0 - passes) * glow;
		shows *= passes;
		from = to;
	}
	if (away >= farthest) {
		water += shows * glow;
		shows = 0.0;
	}
	// The water is brighter looking up, which shows the way even in soup, and more so toward the sun or moon.
	water *= light * (1.0 + 0.6 * looking.y + 1.5 * pow(max(dot(looking, sun), 0.0), 6.0));
	// A screen has too few steps of one color for so smooth a change, so bands would show. This hides them.
	water *= 1.0 + (random_at(FRAGCOORD.xy).x - 0.5) * 0.04;

	// How much light is left where the pixel is. DayNight takes out the warm colors, by how deep the camera is, because blending can't.
	float down = max(-place.y, 0.0);
	float left = exp(-down * gloom);
	// Nets of light on whatever faces up.
	vec3 facing = normalize(cross(dFdy(place), dFdx(place)));
	facing *= -sign(dot(facing, looking));
	float lit = max(dot(facing, sun), 0.0) * smoothstep(0.0, 0.6, down) * (1.0 - smoothstep(NET_ENDS * 0.5, NET_ENDS, away)) * shows * left;
	if (lit > 0.01) {
		water += light_net(place.xz + sun.xz / sun.y * down, 0.125) * lit * sun_light * tint * NET_LIGHT;
	}
	ALBEDO = water;
	ALPHA = 1.0 - shows * left * brightness(light) / brightness(daylight());
}
