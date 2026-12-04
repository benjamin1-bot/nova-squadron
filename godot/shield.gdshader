shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
// Schildschimmer: nur weicher Fresnel-Rand, kein Kreis/Ring
uniform vec4 col : source_color = vec4(0.35, 0.8, 1.0, 1.0);
uniform float op = 0.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float n = 0.75 + 0.25 * sin(TIME * 9.0 + UV.y * 30.0);
	ALBEDO = col.rgb * f * n * op * 1.6;
	ALPHA = 1.0;
}
