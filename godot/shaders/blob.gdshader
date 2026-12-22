// Miękki cień kontaktowy pod budynkiem lub autem
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float d = length(max(p - 0.45, 0.0)) / 0.55;
	ALBEDO = vec3(0.0);
	ALPHA = 0.5 * (1.0 - smoothstep(0.0, 1.0, d));
}
