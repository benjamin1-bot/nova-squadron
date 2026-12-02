shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;
// Höhlenwand wie tunnelMat der HTML-Version: Vertexfarbe, leichtes Eigenleuchten (uGlow), optional glänzend
uniform float glow = 0.1;
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
uniform float tri = 0.08;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 b = pow(abs(wnrm), vec3(4.0));
	b /= (b.x + b.y + b.z);
	vec3 d = texture(detail, wpos.yz * tri).rgb * b.x + texture(detail, wpos.xz * tri).rgb * b.y + texture(detail, wpos.xy * tri).rgb * b.z;
	ALBEDO = COLOR.rgb * mix(vec3(1.0), d * 1.6, 0.55);
	EMISSION = COLOR.rgb * glow;
	ROUGHNESS = rough;
	METALLIC = metal;
}
