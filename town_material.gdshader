shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 paper_color : source_color = vec4(1.0);
uniform int surface = 0;
uniform sampler2D grain : source_color, filter_linear_mipmap;
varying vec3 paper_normal;
varying vec3 paper_position;

void vertex() {
	paper_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paper_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(paper_normal);
	float light = 0.66 + 0.40 * max(dot(n, normalize(vec3(-0.45, 0.86, 0.41))), 0.0);
	vec2 paper_uv = fract(vec2(paper_position.x + paper_position.z * 0.53, paper_position.y + paper_position.z * 0.68) / 136.0);
	float pulp = texture(grain, vec2(0.54, 0.52) + paper_uv * 0.43).r;
	float detail = 0.85 + pulp * 0.32;
	if (surface == 1) {
		float rings = sin(paper_position.y * 1.95 + paper_position.x * 0.07 + pulp * 8.0);
		detail *= 0.94 + rings * 0.045;
	} else if (surface == 2 || surface == 5) {
		float row = floor(UV.y);
		float tile = fract(UV.x + mod(row, 2.0) * 0.48);
		float bevel = 0.86 + 0.21 * sin(tile * 3.141593);
		float overlap = mix(0.91, 1.06, smoothstep(0.03, 0.24, fract(UV.y)));
		float tile_tone = fract(sin(dot(vec2(floor(UV.x + mod(row, 2.0) * 0.48), row), vec2(16.31, 57.27))) * 3718.8);
		float ceramic = bevel * overlap * mix(0.93, 1.08, tile_tone);
		detail *= surface == 5 ? mix(1.0, ceramic, 0.68) : ceramic;
	} else if (surface == 3) {
		vec2 blocks = vec2(paper_position.x + paper_position.z, paper_position.y) / vec2(24.0, 10.0);
		blocks.x += mod(floor(blocks.y), 2.0) * 0.5;
		detail *= mix(0.81, 1.02, 1.0 - smoothstep(0.42, 0.49, max(abs(fract(blocks.x) - 0.5), abs(fract(blocks.y) - 0.5))));
	} else if (surface == 4) {
		light = 1.06;
	}
	ALBEDO = paper_color.rgb * detail * light;
}
