extends Node
## Original-Modelle, -Texturen und -Materialien aus der HTML-Version (exportiert), mit Cel-Shading und Umrisslinie

var M  # main.gd
var info := {}          # Materialtabelle aus materials.json
var mats := {}          # fertige Godot-Materialien je Name
var texs := {}
var normals := {}
var scenes := {}
var glow_cb: Callable   # erzeugt Leucht-Billboards (game.glow)

func setup(main) -> void:
	M = main
	var f := FileAccess.open("res://assets/materials.json", FileAccess.READ)
	if f:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			info = j

func tex(key: String) -> Texture2D:
	if key == "" or key == null:
		return null
	if texs.has(key):
		return texs[key]
	var path := "res://assets/tex/%s.png" % key
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	texs[key] = t
	return t

func normal_from_bump(key: String, strength: float) -> Texture2D:
	var k := "%s_%.2f" % [key, strength]
	if normals.has(k):
		return normals[k]
	var t := tex(key)
	var out: Texture2D = null
	if t != null:
		var img := t.get_image()
		if img != null:
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			img.bump_map_to_normal_map(strength)
			img.generate_mipmaps()
			out = ImageTexture.create_from_image(img)
	normals[k] = out
	return out

func _hex(h) -> Color:
	if h == null:
		return Color.WHITE
	return Color("#" + str(h))

## baut ein Godot-Material aus einem Eintrag der HTML-Materialtabelle
func build(d: Dictionary, outline := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var basic: bool = str(d.get("type", "")) == "MeshBasicMaterial"
	var col := _hex(d.get("color"))
	m.albedo_color = col
	var add: bool = d.get("additive", false)
	var op: float = float(d.get("opacity", 1.0))
	if basic or add:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if d.get("toneMapped", true) == false or add:
			m.albedo_color = Color(col.r * 1.5, col.g * 1.5, col.b * 1.5)
	else:
		m.metallic = float(d.get("metal", 0.0))
		m.roughness = float(d.get("rough", 1.0))
		m.metallic_specular = 0.6
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_TOON
		m.rim_enabled = true
		m.rim = 0.22
		m.rim_tint = 0.5
		var em := _hex(d.get("emissive"))
		var ei: float = float(d.get("ei", 0.0))
		if (em.r + em.g + em.b) > 0.01 and ei > 0.0:
			m.emission_enabled = true
			m.emission = em
			m.emission_energy_multiplier = ei * 1.2
			var ek = d.get("emap")
			if ek != null:
				m.emission_texture = tex(str(ek))
				m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	var tri: float = float(d.get("tri", 0.0))
	var mk = d.get("map")
	if mk != null and str(mk) != "":
		m.albedo_texture = tex(str(mk))
		if tri > 0.0:
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(tri, tri, tri)
	var bk = d.get("bump")
	if bk != null and not basic:
		var nt := normal_from_bump(str(bk), 3.0)
		if nt != null:
			m.normal_enabled = true
			m.normal_texture = nt
			m.normal_scale = clampf(float(d.get("bumpScale", 0.03)) * 25.0, 0.3, 2.5)
	var ek2 = d.get("emap")
	if ek2 != null and tri > 0.0:
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(tri, tri, tri)
	if op < 0.999 or d.get("transparent", false):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = op
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = false
		m.set("disable_fog", true)
	if int(d.get("side", 0)) == 2:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if outline and not basic and not add and op >= 0.999 and M.outline_mat != null:
		m.next_pass = M.outline_mat
	return m

# ---------- Feindetail für Metalloberflächen: Blechplatten, Fugen, Nieten, Wartungsklappen ----------
var detail_alb: Texture2D
var detail_nrm: Texture2D
func _make_detail() -> void:
	var N := 512
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	# Platten rekursiv teilen
	var rects: Array = [Rect2i(0, 0, N, N)]
	var out: Array = []
	while not rects.is_empty():
		var r: Rect2i = rects.pop_back()
		if (r.size.x > 70 or r.size.y > 70) and (rng.randf() < 0.85 or r.size.x > 200):
			if r.size.x >= r.size.y:
				var c := int(r.size.x * rng.randf_range(0.3, 0.7))
				rects.append(Rect2i(r.position, Vector2i(c, r.size.y)))
				rects.append(Rect2i(r.position + Vector2i(c, 0), Vector2i(r.size.x - c, r.size.y)))
			else:
				var c2 := int(r.size.y * rng.randf_range(0.3, 0.7))
				rects.append(Rect2i(r.position, Vector2i(r.size.x, c2)))
				rects.append(Rect2i(r.position + Vector2i(0, c2), Vector2i(r.size.x, r.size.y - c2)))
		else:
			out.append(r)
	for r in out:
		var v: float = rng.randf_range(0.86, 1.0)
		img.fill_rect(r, Color(v, v, v))
		# Fugen
		img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, 2), Color(0.42, 0.42, 0.44))
		img.fill_rect(Rect2i(r.position.x, r.position.y, 2, r.size.y), Color(0.42, 0.42, 0.44))
		# Nieten an den Kanten
		if rng.randf() < 0.6:
			var step := 14
			for x in range(r.position.x + 6, r.position.x + r.size.x - 4, step):
				img.fill_rect(Rect2i(x, r.position.y + 5, 2, 2), Color(0.6, 0.6, 0.62))
				img.fill_rect(Rect2i(x, r.position.y + r.size.y - 6, 2, 2), Color(0.6, 0.6, 0.62))
		# Wartungsklappe / Lüftungsschlitze
		if r.size.x > 50 and r.size.y > 40 and rng.randf() < 0.35:
			var cx: int = r.position.x + r.size.x / 2
			var cy: int = r.position.y + r.size.y / 2
			if rng.randf() < 0.5:
				for k in 5:
					img.fill_rect(Rect2i(cx - 16, cy - 12 + k * 6, 32, 2), Color(0.38, 0.38, 0.4))
			else:
				img.fill_rect(Rect2i(cx - 14, cy - 10, 28, 1), Color(0.5, 0.5, 0.52))
				img.fill_rect(Rect2i(cx - 14, cy + 10, 28, 1), Color(0.5, 0.5, 0.52))
				img.fill_rect(Rect2i(cx - 14, cy - 10, 1, 20), Color(0.5, 0.5, 0.52))
				img.fill_rect(Rect2i(cx + 14, cy - 10, 1, 21), Color(0.5, 0.5, 0.52))
	var n := img.duplicate()
	img.generate_mipmaps()
	detail_alb = ImageTexture.create_from_image(img)
	n.bump_map_to_normal_map(2.5)
	n.generate_mipmaps()
	detail_nrm = ImageTexture.create_from_image(n)

func _apply_detail(m: StandardMaterial3D, name: String) -> void:
	var keys := ["M.ship", "M.e", "M.i", "M.h", "M.boss", "M.wreck", "M.station", "M.rust", "M.missile", "M.bldg"]
	var ok := false
	for k in keys:
		if name.begins_with(k) and name != "M.eRed":
			ok = true
	if name.begins_with("X|S") and name.find("|T_") >= 0:
		ok = true
	if not ok or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	if detail_alb == null:
		_make_detail()
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = detail_alb
	m.detail_normal = detail_nrm
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.uv2_triplanar = true
	var big := name.begins_with("M.boss") or name.begins_with("M.wreck") or name.begins_with("M.station") or name.begins_with("M.bldg") or name.begins_with("X|")
	m.uv2_scale = Vector3.ONE * (0.12 if big else 0.55)
	if not m.normal_enabled:
		m.normal_enabled = true
		m.normal_texture = detail_nrm
		m.normal_scale = 0.6

func mat(name: String, outline := true) -> StandardMaterial3D:
	var key := name + ("" if outline else "#no")
	if mats.has(key):
		return mats[key]
	var m: StandardMaterial3D
	if info.has(name):
		m = build(info[name], outline)
	elif name.begins_with("X|"):
		# X|<B/S/BA/SA>|farbe|emissiv|ei|opacity|flat|map|tri
		var p := name.split("|")
		var t := p[1]
		var d := {"type": "MeshBasicMaterial" if t.begins_with("B") else "MeshStandardMaterial", "color": p[2], "emissive": p[3], "ei": float(p[4]),
			"opacity": float(p[5]), "transparent": float(p[5]) < 0.999, "additive": t.ends_with("A"), "metal": 0.3, "rough": 0.6,
			"map": p[7] if p.size() > 7 and p[7] != "" else null, "tri": float(p[8]) if p.size() > 8 else 0.0, "side": 0}
		m = build(d, outline)
	else:
		m = StandardMaterial3D.new()
	_apply_detail(m, name)
	m.resource_name = name
	mats[key] = m
	return m

## Modell instanzieren und alle Materialien durch die HTML-Originale (mit Cel-Shading) ersetzen
func model(name: String, outline := true) -> Node3D:
	var ps: PackedScene
	if scenes.has(name):
		ps = scenes[name]
	else:
		var path := "res://assets/models/%s.glb" % name
		ps = load(path) if ResourceLoader.exists(path) else null
		scenes[name] = ps
	if ps == null:
		return Node3D.new()
	var root: Node3D = ps.instantiate()
	_fix(root, outline)
	return root

func _fix(n: Node, outline: bool) -> void:
	for c in n.get_children():
		_fix(c, outline)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var sm := mi.mesh.surface_get_material(i)
				var nm := sm.resource_name if sm != null else ""
				mi.set_surface_override_material(i, mat(nm, outline))
	elif n is Node3D and String(n.name).begins_with("GLOW_"):
		var p := String(n.name).split("_")
		if p.size() >= 4:
			var col := Color("#" + p[1])
			var sc := float(p[2]) / 1000.0
			var op := float(p[3]) / 100.0
			n.add_child(glow(col, sc, op, p.size() > 4 and p[4] == "ring"))

func spin_nodes(root: Node) -> Array:
	var out: Array = []
	_collect(root, "SPIN_", out)
	return out

func worm_nodes(root: Node) -> Array:
	var out: Array = []
	_collect(root, "WORM_", out)
	out.sort_custom(func(a, b): return int(String(a.name).split("_")[1]) < int(String(b.name).split("_")[1]))
	return out

func _collect(n: Node, pre: String, out: Array) -> void:
	if String(n.name).begins_with(pre):
		out.append(n)
	for c in n.get_children():
		_collect(c, pre, out)

var glow_mats := {}
var glow_quad: QuadMesh
## Leucht-Billboard wie glowSprite der HTML-Version (additiv, immer zur Kamera)
func glow(col: Color, size: float, op := 1.0, ring := false) -> MeshInstance3D:
	if glow_quad == null:
		glow_quad = QuadMesh.new()
		glow_quad.size = Vector2.ONE
	var k := "%s_%.2f_%s" % [col.to_html(false), op, ring]
	var m: StandardMaterial3D = glow_mats.get(k)
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		m.no_depth_test = false
		m.albedo_texture = tex("ringTex" if ring else "glowTex")
		m.albedo_color = Color(col.r * 1.1, col.g * 1.1, col.b * 1.1, minf(1.0, op * 0.9))
		glow_mats[k] = m
	var mi := MeshInstance3D.new()
	mi.mesh = glow_quad
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * size * 1.1
	return mi

func has_model(name: String) -> bool:
	return ResourceLoader.exists("res://assets/models/%s.glb" % name)

## Leucht-Billboards (MeshInstance3D) eines Modells
func glow_nodes(root: Node) -> Array:
	var out: Array = []
	_collect(root, "GLOW_", out)
	var res: Array = []
	for n in out:
		for c in n.get_children():
			res.append(c)
	return res

const EC := [[0xffd040, 0xff2d50], [0x9ae8ff, 0x40c8ff], [0x8a7a70, 0xff2a10], [0x4a3a3a, 0xff6a10], [0xd090ff, 0xff40e0], [0xf0f0f0, 0x3080ff], [0xffa040, 0x20e0ff], [0x70e0a0, 0xd040ff], [0x80a0c0, 0x60ffe0], [0x30303a, 0xff30c0], [0xb090d0, 0xffb040], [0xe0b070, 0xff5020], [0xff8030, 0xffe060], [0x60c070, 0x40ff90]]
## Gegnerfarben je Welt wie applyWorld der HTML-Version
func world_tint(i: int) -> void:
	var ec: Array = EC[i % 14]
	var a := mat("M.eHull")
	a.albedo_color = Color.hex((int(ec[0]) << 8) | 0xff)
	var b := mat("M.eRed")
	b.albedo_color = Color.hex((int(ec[1]) << 8) | 0xff)
