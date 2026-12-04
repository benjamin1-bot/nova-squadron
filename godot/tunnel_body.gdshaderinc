// Gemeinsamer Körper für tunnel.gdshader / tunnel2.gdshader – Material je Welt über Parameter
uniform float glow = 0.1;
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
uniform float tri = 0.08;
uniform float dmix = 0.55;
uniform float nstr = 0.0;          // Relief aus Detailtextur (Bump, ohne Tangenten)
uniform float vein_glow = 0.0;     // Adern/Einschlüsse: Maske = 1 - COLOR.a
uniform vec3 vein_col : source_color = vec3(1.0);
uniform float vein_tint = 0.0;
uniform float vein_metal = 0.0;
uniform float pulse = 0.0;
uniform float flicker = 0.0;
uniform vec3 rim_col : source_color = vec3(0.0);
uniform float rim_str = 0.0;
uniform float wet = 0.0;
uniform float coat = 0.0;
uniform vec3 floor_col : source_color = vec3(1.0, 0.4, 0.05);
uniform float floor_glow = 0.0;
uniform float wobble = 0.0;
uniform float facet = 0.0;
uniform float sand = 0.0;
uniform vec3 sand_col : source_color = vec3(0.85, 0.68, 0.45);
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (wobble > 0.0) {
		VERTEX += NORMAL * sin(TIME * 1.3 + wpos.z * 0.15 + wpos.x * 0.11) * wobble;
	}
}
void fragment() {
	vec3 b = pow(abs(wnrm), vec3(4.0));
	b /= (b.x + b.y + b.z);
	vec3 d = texture(detail, wpos.yz * tri).rgb * b.x + texture(detail, wpos.xz * tri).rgb * b.y + texture(detail, wpos.xy * tri).rgb * b.z;
	float fl = smoothstep(0.55, 0.9, wnrm.y);
	vec3 base = COLOR.rgb * mix(vec3(1.0), d * 1.6, dmix);
	if (sand > 0.0) {
		float drift = smoothstep(0.35, 0.65, d.g + 0.25 * sin(wpos.z * 0.08 + wpos.x * 0.2));
		base = mix(base, sand_col * (0.8 + 0.4 * d.r), fl * sand * drift);
	}
	if (nstr > 0.0) {
		float hgt = dot(d, vec3(0.333));
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
		NORMAL = normalize(abs(det) * NORMAL - nstr * grad);
	}
	float va = 1.0 - COLOR.a;
	ALBEDO = base;
	float pl = 1.0 + pulse * 0.5 * sin(TIME * 2.2 + wpos.z * 0.08 + wpos.x * 0.05);
	float fk = flicker * 3.0 * step(0.94, fract(sin(floor(TIME * 7.0) * 12.9898 + floor(wpos.z * 0.03) * 78.233) * 43758.5453));
	vec3 vc = mix(COLOR.rgb, vein_col, vein_tint);
	float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 em = COLOR.rgb * glow + vc * va * vein_glow * (pl + fk);
	em += rim_col * rim_str * fr;
	em += COLOR.rgb * facet * (0.3 + 0.7 * d.b);
	em += floor_col * floor_glow * fl * (0.6 + 0.4 * sin(TIME * 1.5 + wpos.x * 0.2 + wpos.z * 0.1)) * smoothstep(0.4, 0.75, d.r);
	EMISSION = em;
	ROUGHNESS = mix(mix(rough, 0.04, wet * fl), 0.2, va * vein_metal);
	METALLIC = mix(metal, 0.9, va * vein_metal);
	SPECULAR = spec;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.05;
	RIM = 0.25;
	RIM_TINT = 0.5;
}
