
shader_type canvas_item;

void fragment() {
	vec2 centered_uv = UV - vec2(0.5);
	float distance_from_center = length(centered_uv);

	float vignette = smoothstep(0.25, 0.72, distance_from_center);

	COLOR = vec4(0.0, 0.0, 0.0, vignette * 0.58);
}
