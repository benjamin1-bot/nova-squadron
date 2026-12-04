shader_type spatial;
render_mode diffuse_toon, specular_toon;
// Leuchtkristall: Grundfarbe aus Instanzfarbe, Kanten (Fresnel) und Spitze leuchten stärker
uniform float power = 1.0;
varying float hgt;
void vertex() {
	hgt = VERTEX.y;
}
void fragment() {
	float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	vec3 c = COLOR.rgb;
	ALBEDO = c * 0.35;
	EMISSION = c * power * (0.55 + 1.6 * fr + 0.9 * clamp(hgt, 0.0, 1.0));
	ROUGHNESS = 0.12;
	SPECULAR = 0.9;
	RIM = 0.6;
	RIM_TINT = 0.2;
}
