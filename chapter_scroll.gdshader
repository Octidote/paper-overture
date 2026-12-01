shader_type canvas_item;
render_mode unshaded;

uniform sampler2D panorama : source_color, filter_linear;
uniform sampler2D panorama_without_banners : source_color, filter_linear;
uniform vec2 canvas_size;
uniform vec4 scroll_rect;
uniform float selected_x = 0.16;

void fragment() {
	vec2 position = UV * canvas_size;
	vec2 painting = (position - scroll_rect.xy) / scroll_rect.zw;
	// Draw the backing silk from the clear cloth above the painted scroll.
	float cloth_y = 0.007 + 0.034 * (1.0 - abs(fract(UV.y * 2.1) * 2.0 - 1.0));
	vec3 cloth = texture(panorama, vec2(mix(0.06, 0.94, UV.x), cloth_y)).rgb;
	cloth *= 0.72 + 0.28 * (1.0 - smoothstep(0.2, 0.68, length(UV - vec2(0.5, 0.43))));
	vec3 result = cloth;
	if (all(greaterThanEqual(painting, vec2(0.0))) && all(lessThanEqual(painting, vec2(1.0)))) {
		vec3 ink = texture(panorama, painting).rgb;
		// Restore the pine cliff from the matching base painting behind the last banner.
		vec2 art_pixel = painting * vec2(textureSize(panorama, 0));
		float banner_area = smoothstep(1582.0, 1602.0, art_pixel.x)
			* (1.0 - smoothstep(1749.0, 1766.0, art_pixel.x))
			* smoothstep(105.0, 122.0, art_pixel.y)
			* (1.0 - smoothstep(376.0, 405.0, art_pixel.y));
		ink = mix(ink, texture(panorama_without_banners, painting).rgb, banner_area);
		float scene = 1.0 - smoothstep(0.025, 0.20, abs(painting.x - selected_x));
		float paper = smoothstep(0.08, 0.18, painting.y) * (1.0 - smoothstep(0.77, 0.84, painting.y));
		ink *= 1.0 + paper * (-0.15 + scene * 0.24);
		vec2 edge = min(painting, vec2(1.0) - painting);
		float fade = smoothstep(0.0, 0.009, edge.x) * smoothstep(0.0, 0.042, edge.y);
		result = mix(cloth, ink, fade);
	}
	COLOR = vec4(result, 1.0);
}
