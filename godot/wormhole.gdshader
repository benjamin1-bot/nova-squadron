shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Wurmloch: wirbelnder, transparenter Nebelschlauch ohne feste Wände
uniform vec3 c1 : source_color = vec3(0.3, 0.5, 1.0);
uniform vec3 c2 : source_color = vec3(0.8, 0.3, 1.0);
uniform float swirl = 3.0;
uniform float speed = 0.6;
uniform float alpha = 0.55;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	// UV.x = Winkel 0..1, UV.y = Strecke (m/20)
	float t = TIME * speed;
	vec2 p = vec2(UV.x * 6.0 + UV.y * swirl - t, UV.y * 1.5 - t * 0.4);
	float n = vn(p * 2.0) * 0.55 + vn(p * 5.0 + 3.0) * 0.3 + vn(p * 11.0) * 0.15;
	float st = smoothstep(0.45, 0.9, n);
	float band = 0.5 + 0.5 * sin((UV.x * 12.0 + UV.y * swirl * 2.0 - t * 3.0) * 3.14159);
	vec3 col = mix(c1, c2, n) * (0.25 + 1.6 * st) + c1 * band * 0.12;
	float edge = COLOR.a;
	ALBEDO = col * alpha * edge;
}
