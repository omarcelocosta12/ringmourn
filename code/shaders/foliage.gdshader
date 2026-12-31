shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Painted leaf cards. COLOR.r = painted light, .g = hue variation, .b = wind reach.
#include "leaf_paint.gdshaderinc"

global uniform vec3 focus_position;
global uniform vec2 leaf_gap;
uniform sampler2D leaf : filter_linear_mipmap;
uniform vec3 shadow_color : source_color = vec3(0.09, 0.05, 0.09);
uniform vec3 body_color : source_color = vec3(0.45, 0.17, 0.07);
uniform vec3 light_color : source_color = vec3(0.95, 0.6, 0.2);
uniform float wind = 0.09;
// Low plants never hide the player, so they skip the hole.
uniform bool makes_way = true;
// A crown of a `Forest`: painted by the tree it belongs to, and only there while it is near.
uniform bool by_tree = false;

varying vec4 paint;
varying flat vec3 dark;
varying flat vec3 body;
varying flat vec3 bright;

void vertex() {
	paint = COLOR;
	dark = shadow_color;
	body = body_color;
	bright = light_color;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + world.x * 0.5 + world.z * 0.4);
	float flutter = sin(TIME * 3.7 + world.x * 2.3 + world.y * 2.9);
	VERTEX += vec3(sway + flutter * 0.35, flutter * 0.3, sway * 0.6) * wind * paint.b;
	if (by_tree) {
		int which = int(INSTANCE_CUSTOM.x + 0.5);
		dark = shadow_colors[which];
		body = body_colors[which];
		bright = light_colors[which];
		paint.g = mix(paint.g, INSTANCE_CUSTOM.y, 0.55);
		if (is_far(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, INSTANCE_CUSTOM.y)) {
			VERTEX = vec3(0.0);
		}
	}
}

void fragment() {
	vec4 cluster = texture(leaf, UV);
	ALPHA = cluster.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	float tone = clamp(paint.r * 0.75 + cluster.r * 0.65 - 0.2, 0.0, 1.0);
	ALBEDO = leaf_color(dark, body, bright, tone, paint.g);
	ROUGHNESS = 1.0;
	BACKLIGHT = body * 0.45;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (makes_way && !IN_SHADOW_PASS) {
		float noise = screen_noise(FRAGCOORD.xy);
		// Leaves right in front of the lens are gone before they fill the picture.
		if (smoothstep(1.0, 2.4, length(VERTEX)) < noise) {
			discard;
		}
		// Open a hole around the player when leaves stand in front.
		vec3 focus = (VIEW_MATRIX * vec4(focus_position, 1.0)).xyz;
		vec3 ray = normalize(focus);
		float along = dot(VERTEX, ray);
		if (along < length(focus) - 0.4) {
			float away = length(VERTEX - ray * along);
			if (smoothstep(leaf_gap.x, leaf_gap.y, away) < noise) {
				discard;
			}
		}
	}
}
