shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// A ball of fire with a tongue behind it. Flies towards +Z; the paint is in bands, not in a smooth glow.

uniform vec3 color : source_color = vec3(1.0, 0.3, 0.05);
uniform float radius = 0.2;
uniform float tongue = 4.0;

varying float behind;
varying vec3 spot;

void vertex() {
	spot = VERTEX / radius;
	behind = clamp(-spot.z, 0.0, 1.0);
	float lick = sin(TIME * 17.0 + spot.x * 4.0) * sin(TIME * 23.0 + spot.y * 5.0);
	VERTEX.xy *= 1.0 - 0.55 * behind;
	VERTEX.x += sin(TIME * 19.0 - behind * 5.0) * behind * behind * radius * 0.5;
	VERTEX.y += (sin(TIME * 14.0 - behind * 4.0) * 0.4 + 0.5) * behind * behind * radius;
	VERTEX.z -= pow(behind, 1.6) * radius * tongue * (0.85 + 0.15 * lick);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float swirl = sin(spot.x * 6.0 + TIME * 9.0) * sin(spot.y * 7.0 - TIME * 7.0 + spot.z * 5.0 + TIME * 16.0);
	float heat = facing * (1.0 - behind * 0.85) + swirl * 0.13;
	vec3 edge = color * color * vec3(0.75, 0.35, 0.5);
	vec3 body = color * 1.9;
	vec3 heart = mix(color, vec3(1.0, 0.93, 0.7), 0.75) * 2.3;
	ALBEDO = mix(mix(edge, body, smoothstep(0.16, 0.3, heat)), heart, smoothstep(0.6, 0.74, heat));
	ALPHA = smoothstep(0.03, 0.13, heat);
}
