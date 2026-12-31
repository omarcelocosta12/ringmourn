// The slice of ground a blow will take. Forward is +Z. Red-orange: only danger looks like this.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, blend_mix;

uniform float half_arc = 1.0;
uniform float filled : hint_range(0.0, 1.0) = 0.0;
uniform vec3 danger : source_color = vec3(1.0, 0.26, 0.05);

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float far = length(at);
	float turn = abs(atan(at.x, at.y));
	float inside = step(far, 1.0) * step(turn, half_arc);
	float rim = smoothstep(0.93, 0.97, far);
	// Straight edges of the slice, as wide everywhere as the round one.
	float side = half_arc < 3.1 ? smoothstep(0.05, 0.02, far * sin(clamp(half_arc - turn, 0.0, 1.57))) : 0.0;
	float body = smoothstep(filled + 0.02, filled - 0.12, far) * 0.2 + 0.07;
	ALBEDO = danger;
	ALPHA = inside * clamp(max(max(rim, side) * 0.6, body), 0.0, 1.0) * smoothstep(0.0, 0.2, filled);
}
