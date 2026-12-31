shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.86, 0.6);
uniform float strength = 0.15;

varying float shown;

void vertex() {
	// The card turns about the way of the sun to face whoever looks, from wherever that is.
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(up, eye - middle));
	vec3 world = middle + side * VERTEX.x + up * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	// None is left when one walks into it, nor when one looks along it.
	float along = abs(dot(up, normalize(eye - middle)));
	shown = smoothstep(2.5, 7.0, distance(eye, middle)) * (1.0 - smoothstep(0.75, 0.95, along));
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float streaks = 0.65 + 0.35 * sin(UV.x * 23.0 + sin(TIME * 0.21) * 2.0) * sin(UV.x * 9.0 - TIME * 0.13);
	// At its very edge `across` can be a hair over one, and a power of less than nothing is no number:
	// one such pixel glows like a lamp.
	float body = pow(max(0.0, 1.0 - across), 1.6) * streaks;
	float ends = smoothstep(0.0, 0.45, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
	ALBEDO = color;
	ALPHA = body * ends * strength * shown * 0.6;
}
