shader_type spatial;
render_mode specular_disabled;
// Painted river. UV = metres along the stream and across it.
// COLOR.g = metres to the nearest stone or post. The depth is read from the land itself: corners
// metres apart would cut the banks straight. Without a map (`mapped` off) it comes in COLOR.r.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// Never turquoise: in this world that is the colour of an echo.
uniform vec3 deep : source_color = vec3(0.06, 0.15, 0.17);
uniform vec3 body : source_color = vec3(0.12, 0.225, 0.23);
uniform vec3 stroke : source_color = vec3(0.33, 0.42, 0.41);
uniform vec3 foam : source_color = vec3(0.6, 0.68, 0.65);
uniform float speed = 0.55;
uniform bool mapped = false;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform vec2 land_size;
uniform float pixel = 0.625;
uniform float water_height = -0.3;

varying vec2 stream;
varying vec2 baked;
varying vec2 spot;

void vertex() {
	stream = UV;
	baked = COLOR.rg;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float depth_at(vec2 p) {
	vec2 seen = vec2(p.x - p.y, p.x + p.y) * 0.70710678;
	return water_height - texture(heights, (seen / pixel + land_size / pixel * 0.5 + 0.5) / (land_size / pixel + 1.0)).r;
}

void fragment() {
	float ragged = texture(noise, spot * 0.31).r - 0.5;
	vec2 shore = baked;
	if (mapped) {
		shore.r = max(depth_at(spot) + ragged * 0.09, 0.0);
	}
	float ahead = stream.x - TIME * speed;
	// The banks hold the water back.
	float slow = smoothstep(0.0, 0.5, shore.r);
	float broad = texture(noise, vec2(ahead * 0.045, stream.y * 0.16)).r;
	vec2 bent = vec2(ahead * 0.085 + broad * 0.12, stream.y * 0.5 + broad * 0.35);
	float brush = texture(noise, bent).r;
	float fine = texture(noise, vec2(stream.x * 0.34 - TIME * speed * 0.2, stream.y * 0.9)).r;

	vec3 color = mix(deep, body, smoothstep(0.4, 0.62, broad * 0.5 + brush * 0.5));
	// Long pale strokes where the current folds.
	float fold = smoothstep(0.6, 0.65, brush) * (1.0 - smoothstep(0.68, 0.76, brush));
	color = mix(color, stroke, fold * slow * 0.7);
	// Foam: a broken line at the banks, a torn collar around whatever stands in the stream.
	float edge = 1.0 - smoothstep(0.01, 0.13, shore.r);
	float collar = 1.0 - smoothstep(0.0, 0.26, shore.g + (brush - 0.5) * 0.3);
	float lace = smoothstep(0.42, 0.72, max(edge * 0.75, collar) * 0.72 + (fine - 0.5) * 1.2);
	color = mix(color, foam, lace * 0.62);

	ALBEDO = color;
	ROUGHNESS = 1.0;
	ALPHA = smoothstep(0.0, 0.07, shore.r) * mix(0.78, 0.96, smoothstep(0.1, 0.55, shore.r));
}
