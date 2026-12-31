shader_type spatial;
render_mode specular_disabled;
// The ground of the Vale: the same three painted materials as shaders/ground.gdshader, shaped and
// covered by what tools/world/bake_vale.gd baked. Keep the two looking alike.

uniform sampler2D broad_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D brush_noise : repeat_enable, filter_linear_mipmap;
// RGB = paint, A = how high the material stands.
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D heights : filter_linear, repeat_disable;
// R = worn by feet, G = under trees, B = ploughed or stony, A = how near the water.
uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec2 land_size;
uniform float pixel = 0.625;
uniform float brightness = 0.84;
uniform float water_height = -0.3;
// Where the ground is greener and wetter, and where it is dry: (x, z) of two places.
uniform vec2 wet_home;
uniform vec2 dry_home;
// The paved half circles: x, z, radius.
uniform vec3 worn_places[4];

varying vec3 world;
varying float slope;

vec2 on_map(vec2 p) {
	vec2 seen = vec2(p.x - p.y, p.x + p.y) * 0.70710678;
	return (seen / pixel + land_size / pixel * 0.5 + 0.5) / (land_size / pixel + 1.0);
}

const mat2 TURNED = mat2(vec2(0.62, 0.785), vec2(-0.785, 0.62));

// Two turned copies, swapped in patches, so the eye finds no repeat. Reads both only on the border.
vec4 lay(sampler2D paint, vec2 p, vec2 along, vec2 down, float scale, float patches) {
	float second = smoothstep(0.44, 0.56, patches);
	vec4 one = vec4(0.0);
	vec4 two = vec4(0.0);
	if (second < 1.0) {
		one = textureGrad(paint, p * scale, along * scale, down * scale);
	}
	if (second > 0.0) {
		mat2 turn = TURNED * scale * 1.13;
		two = textureGrad(paint, turn * p + 0.37, turn * along, turn * down);
	}
	return mix(one, two, second);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 at = on_map(world.xz);
	vec2 one = 1.0 / (land_size / pixel + 1.0);
	VERTEX.y = textureLod(heights, at, 0.0).r;
	world.y = VERTEX.y;
	float right = textureLod(heights, at + vec2(one.x, 0.0), 0.0).r - textureLod(heights, at - vec2(one.x, 0.0), 0.0).r;
	float near = textureLod(heights, at + vec2(0.0, one.y), 0.0).r - textureLod(heights, at - vec2(0.0, one.y), 0.0).r;
	NORMAL = normalize(vec3(-right, 2.0 * pixel, -near));
	slope = 1.0 - NORMAL.y;
}

void fragment() {
	vec2 p = world.xz;
	float broad = texture(broad_noise, p * 0.035).r;
	float medium = texture(broad_noise, p * 0.13 + 0.37).r;
	float fine = texture(brush_noise, p * 0.22).r;

	vec4 covered = texture(cover, on_map(p));
	float ragged = (medium - 0.5) * 0.9 + (fine - 0.5) * 0.4;
	float trail = smoothstep(0.32, 0.72, covered.r + ragged * 0.85);
	for (int k = 0; k < 4; k++) {
		trail = max(trail, 1.0 - smoothstep(worn_places[k].z, worn_places[k].z + 1.9, length(p - worn_places[k].xy) + (medium - 0.5) * 1.6));
	}
	float edge = smoothstep(0.35, 0.95, covered.g + (broad - 0.5) * 0.5);
	float worked = smoothstep(0.3, 0.7, covered.b + ragged * 0.5);
	float wet = 1.0 - smoothstep(16.0, 40.0, length(p - wet_home));
	float dry = 1.0 - smoothstep(16.0, 40.0, length(p - dry_home));
	vec3 grass_cool = mix(mix(vec3(0.7, 0.9, 0.98), vec3(0.78, 0.94, 0.96), wet), vec3(1.36, 1.06, 0.95), dry);
	vec3 grass_warm = mix(mix(vec3(1.0, 0.97, 0.74), vec3(1.0, 1.0, 0.82), wet), vec3(1.72, 1.16, 0.88), dry);
	vec3 earth_tint = mix(mix(vec3(0.86, 0.9, 0.98), vec3(0.92, 0.98, 1.0), wet), vec3(0.86, 0.98, 0.96), dry);
	vec3 litter_tint = mix(mix(vec3(0.8, 0.8, 0.92), vec3(0.7, 0.84, 0.8), wet), vec3(0.72, 1.05, 0.72), dry);
	// Uniform colours arrive in linear light; these are written the way the other shader gives them.
	grass_cool = pow(grass_cool, vec3(2.2));
	grass_warm = pow(grass_warm, vec3(2.2));
	earth_tint = pow(earth_tint, vec3(2.2));
	litter_tint = pow(litter_tint, vec3(2.2));
	float bare = smoothstep(0.6, 0.8, medium * 0.75 + broad * 0.35 + slope * 0.7);
	float fallen = smoothstep(0.5, 0.8, broad * 0.55 + (1.0 - medium) * 0.4 + edge * 0.34 - 0.1) * (1.0 - trail * 0.8);

	// What stands highest wins, with a border only a few centimetres wide.
	float soil_share = clamp(max(max(trail * 1.05, bare * 0.72), worked * mix(0.86, 0.62 + 0.5 * step(0.0, sin((p.x * 0.94 + p.y * 0.34) * 5.2 + (broad - 0.5) * 5.0)), smoothstep(0.7, 0.95, covered.b))), 0.0, 1.0);
	vec3 rank = vec3((1.0 - soil_share) * 1.15, soil_share * 1.15, fallen * 1.5 - 0.28);
	// A material too low to win here even at its tallest is not read at all.
	float sure = max(rank.x, max(rank.y, rank.z)) - 0.13;
	vec2 along = dFdx(p);
	vec2 down = dFdy(p);
	vec4 green = vec4(0.0);
	vec4 soil = vec4(0.0);
	vec4 leaves = vec4(0.0);
	if (rank.x + 0.75 > sure) {
		green = lay(grass, p, along, down, 0.235, medium);
		// Seen from low down, blade against blade is only noise: closer to its own middle tone.
		green.rgb = mix(green.rgb, textureLod(grass, p * 0.235, 7.0).rgb * 1.08, 0.42);
	}
	if (rank.y + 0.55 > sure) {
		soil = lay(earth, p, along, down, 0.21, broad);
	}
	if (rank.z + 0.8 > sure) {
		leaves = lay(litter, p, along, down, 0.27, medium);
	}
	rank += vec3(green.a * 0.75, soil.a * 0.55, leaves.a * 0.8);
	float top = max(rank.x, max(rank.y, rank.z)) - 0.13;
	vec3 share = max(rank - top, vec3(0.0));
	share /= share.x + share.y + share.z;

	vec3 lawn = green.rgb * mix(grass_cool, grass_warm, smoothstep(0.35, 0.65, broad * 0.6 + fine * 0.4));
	vec3 worn = soil.rgb * earth_tint * mix(0.86, 1.14, fine);
	// Old furrows, worn down by many winters; and the pale dust of broken stone.
	float ploughed = smoothstep(0.7, 0.95, covered.b);
	float furrow = sin((p.x * 0.94 + p.y * 0.34) * 5.2 + (broad - 0.5) * 5.0);
	worn *= 1.0 + ploughed * (furrow * 0.34 - 0.06);
	float dust = smoothstep(0.35, 0.6, covered.b) * (1.0 - ploughed);
	worn = mix(worn, vec3(dot(worn, vec3(0.5))) * vec3(1.25, 1.22, 1.2), dust * 0.75);
	vec3 color = lawn * share.x + worn * share.y + leaves.rgb * litter_tint * share.z;
	// The lower material is in the shade of the one on top of it.
	float seam = 1.0 - max(share.x, max(share.y, share.z));
	color *= 1.0 - seam * 0.75;
	color *= mix(1.0, 0.8, edge) * brightness;
	color *= mix(vec3(0.3, 0.42, 0.46), vec3(1.0), smoothstep(-0.12, 0.2, world.y - water_height + (fine - 0.5) * 0.1));
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
