// The ground a blow will take, a slice or a lane. Forward is +Z. Red-orange: only danger looks
// like this. Seen from behind the hero, low over the ground, so its edges are thick and it darkens
// what is under it before it glows.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, blend_mix;

uniform float half_arc = 1.0;
uniform vec2 lane = vec2(0.0); // width and length in metres; none for a slice
uniform float radius = 2.0; // half of the length, in metres
uniform float filled : hint_range(0.0, 1.0) = 0.0;
uniform vec3 danger : source_color = vec3(1.0, 0.24, 0.04);

const float EDGE = 0.11; // metres

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float inside;
	float rim; // metres from the nearest edge
	float along; // how far out, from 0 to 1
	if (lane.x > 0.0) {
		vec2 metres = at * lane * 0.5;
		rim = min(lane.x * 0.5 - abs(metres.x), lane.y * 0.5 - abs(metres.y));
		along = UV.y;
		inside = 1.0;
	} else {
		along = length(at);
		float turn = abs(atan(at.x, at.y));
		inside = step(along, 1.0) * step(turn, half_arc);
		rim = (1.0 - along) * radius;
		if (half_arc < 3.1) {
			rim = min(rim, along * radius * sin(clamp(half_arc - turn, 0.0, 1.57)));
		}
	}
	float edge = smoothstep(EDGE, EDGE * 0.45, rim);
	float front = smoothstep(0.07, 0.0, abs(along - filled)); // the wave that comes
	float body = along < filled ? 0.42 : 0.2;
	ALBEDO = danger * mix(0.75, 1.5, max(edge, front));
	ALPHA = inside * clamp(max(body, max(edge * 0.95, front * 0.7)), 0.0, 1.0) * smoothstep(0.0, 0.1, filled);
}
