extends Node
## 1:1-Umsetzung des Welt-Aufbaus der HTML-Version (spawnGround, groundH, spawnDecor, spawnGroundDecor, spawnWallRocks)
## Dekor-Objekte stammen als Bibliothek direkt aus der HTML-Version (assets/models/lib<N>.glb + lib.json)

var M  # main.gd
var HW: Dictionary = {}     # Weltdaten aus der HTML-Version
var TUN: Dictionary = {}
var MPAL: Dictionary = {}
var hidx := 0
var sf = null               # surface oder null
var lib_scene: Node3D = null
var recs: Array = []
var by_kind := {"d": [], "g": [], "w": []}
var statics: Array = []     # {node, s, s0}
var next_ground := 0.0
var next_decor := 0.0
var next_pillar := 0.0
var next_deck := 0.0
var next_ring := 0.0
var deck_scenes: Array = []
var ring_scene: PackedScene
var ground_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var lava_mat: StandardMaterial3D
var grid_mat: StandardMaterial3D
var floe_mat: StandardMaterial3D
var rng := RandomNumberGenerator.new()
var BX := 22.0
var BY := 13.0

func setup(main) -> void:
	M = main
	BX = M.BX
	BY = M.BY
	rng.randomize()
	var f := FileAccess.open("res://assets/worlds.json", FileAccess.READ)
	if f == null:
		return
	var j = JSON.parse_string(f.get_as_text())
	TUN = j.TUN
	MPAL = j.MPAL
	var ws: Array = j.WORLDS
	for i in ws.size():
		if str(ws[i].name) == str(M.W.name):
			hidx = i
	HW = ws[hidx]
	sf = HW.get("surface")
	var lf := FileAccess.open("res://assets/lib.json", FileAccess.READ)
	if lf != null:
		var lj = JSON.parse_string(lf.get_as_text())
		if lj is Dictionary and lj.has(str(hidx)):
			recs = lj[str(hidx)]
	for i in recs.size():
		by_kind[str(recs[i].k)].append(i)
	M.assets.world_tint(hidx)
	var rk: Array = HW.get("rock", [0xb8aca0, 0x8f857c])
	var gloss: bool = HW.get("rockGloss", false)
	for k in 2:
		var rm: StandardMaterial3D = M.assets.mat("M.rock" if k == 0 else "M.rock2")
		rm.albedo_color = col(rk[k])
		var re := col(HW.get("rockE", 0))
		rm.emission_enabled = re.r + re.g + re.b > 0.01
		rm.emission = re
		rm.emission_energy_multiplier = 1.0
		if gloss:
			rm.roughness = 0.08
			rm.metallic = 0.45
			rm.metallic_specular = 1.0
	var path := "res://assets/models/lib%d.glb" % hidx
	if ResourceLoader.exists(path):
		lib_scene = (load(path) as PackedScene).instantiate()
		M.assets._fix(lib_scene, true)
		_index_lib(lib_scene)
	_make_mats()
	next_ground = M.s - 40.0
	next_decor = M.s + 15.0
	next_pillar = M.s + (150.0 if M.has_meta("quick") else 250.0)
	next_deck = M.s - 40.0
	next_ring = M.s + 200.0
	next_bill = M.s + 40.0
	if HW.get("deck", false):
		for nm in ["deck", "deck2"]:
			if ResourceLoader.exists("res://assets/models/%s.glb" % nm):
				deck_scenes.append(load("res://assets/models/%s.glb" % nm))
		if ResourceLoader.exists("res://assets/models/stationring.glb"):
			ring_scene = load("res://assets/models/stationring.glb")

var lib_nodes := {}
func _index_lib(n: Node) -> void:
	var nm := String(n.name)
	if nm.begins_with("P_"):
		lib_nodes[int(nm.substr(2))] = n
		return
	for c in n.get_children():
		_index_lib(c)

func col(h) -> Color:
	return Color.hex((int(h) << 8) | 0xff)

func _make_mats() -> void:
	ground_mat = StandardMaterial3D.new()
	ground_mat.vertex_color_use_as_albedo = true
	ground_mat.albedo_texture = M.assets.tex("T_rock_map")
	ground_mat.uv1_triplanar = true
	ground_mat.uv1_world_triplanar = true
	ground_mat.uv1_scale = Vector3.ONE * 0.05
	var nt: Texture2D = M.assets.normal_from_bump("T_rock_bump", 3.0)
	if nt != null:
		ground_mat.normal_enabled = true
		ground_mat.normal_texture = nt
		ground_mat.normal_scale = 1.2
	ground_mat.roughness = 0.9
	ground_mat.rim_enabled = true
	ground_mat.rim = 0.2
	ground_mat.rim_tint = 0.6
	ground_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	ground_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if HW.get("pano", "") == "city":
		# Neonstadt: nasser, spiegelnder Boden
		ground_mat.roughness = 0.28
		ground_mat.metallic = 0.55
	lava_mat = StandardMaterial3D.new()
	lava_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lava_mat.albedo_color = Color.hex(0xc04010ff) * 1.4
	lava_mat.albedo_texture = M.assets.tex("lavaBlobTex")
	lava_mat.uv1_triplanar = true
	lava_mat.uv1_world_triplanar = true
	lava_mat.uv1_scale = Vector3.ONE * 0.02
	if sf != null and sf.has("water"):
		water_mat = StandardMaterial3D.new()
		water_mat.albedo_color = col(sf.water)
		water_mat.albedo_texture = M.assets.tex("waveTex")
		water_mat.uv1_triplanar = true
		water_mat.uv1_world_triplanar = true
		water_mat.uv1_scale = Vector3.ONE * 0.03
		var wn: Texture2D = M.assets.normal_from_bump("waveTex", 2.0)
		if wn != null:
			water_mat.normal_enabled = true
			water_mat.normal_texture = wn
			water_mat.normal_scale = 0.8
		water_mat.metallic = 0.55
		water_mat.roughness = 0.16
		water_mat.metallic_specular = 0.9
		water_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if sf != null and sf.has("grid"):
		grid_mat = StandardMaterial3D.new()
		grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		grid_mat.albedo_color = col(sf.grid) * 1.5

# ---------------- Rauschen exakt wie in der HTML-Version ----------------
func _imul(a: int, b: int) -> int:
	var r := (a * b) & 0xffffffff
	return r

func hash3(x: int, y: int, z: int) -> float:
	var h := (_imul(x & 0xffffffff, 374761393) + _imul(y & 0xffffffff, 668265263) + _imul(z & 0xffffffff, 1274126177)) & 0xffffffff
	h = _imul(h ^ (h >> 13), 1274126177)
	h = h ^ (h >> 16)
	return float(h & 0xffffffff) / 4294967296.0

var _fn: FastNoiseLite
## Wertrauschen (0..1) – in C++ berechnet (FastNoiseLite), damit der Weltaufbau während des Flugs nicht ruckelt
func vnoise(x: float, y: float, z: float) -> float:
	if _fn == null:
		_fn = FastNoiseLite.new()
		_fn.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
		_fn.frequency = 1.0
		_fn.fractal_type = FastNoiseLite.FRACTAL_NONE
		_fn.seed = 1234
	return clampf(_fn.get_noise_3d(x, y, z) * 0.5 + 0.5, 0.0, 1.0)

func ground_h(x: float, sa: float) -> float:
	if sf == null:
		return 0.0
	var ax := absf(x)
	var wall_start := BX + 7.0
	var h := ((vnoise(x * 0.035 + 7.0, sa * 0.035, 1.3) - 0.5) * 6.0 + (vnoise(x * 0.11, sa * 0.11, 4.1) - 0.5) * 2.0 + (vnoise(x * 0.3, sa * 0.3, 8.2) - 0.5) * 0.8) * float(sf.get("flat", 1.0))
	if ax > wall_start:
		var k := minf(1.0, (ax - wall_start) / 55.0)
		h += pow(k, 1.4) * 70.0 * float(sf.get("canyon", 0.0)) * (0.6 + vnoise(x * 0.02, sa * 0.02, 9.0) * 0.8)
	return h

## Bodenhöhe relativ zur Bahn (wie -(B.y+8)+groundH)
func ground_y(x: float, sa: float) -> float:
	return -(BY + 8.0) + ground_h(x, sa)

# ---------------- Boden-Kacheln ----------------
func _plane(s: float, wd: float, ln: float, nx: int, nz: int, y_fn: Callable, col_fn) -> ArrayMesh:
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for iz in nz + 1:
		var z := -ln / 2.0 + ln * iz / nz
		var sa := s - z
		var tr: Transform3D = M.frame(sa)
		for ix in nx + 1:
			var x := -wd / 2.0 + wd * ix / nx
			var h: float = y_fn.call(x, sa)
			verts.append(tr.origin + tr.basis.x * x + tr.basis.y * h)
			uvs.append(Vector2(float(ix) / nx, float(iz) / nz))
			if col_fn != null:
				cols.append((col_fn as Callable).call(x, sa, h))
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		if col_fn != null:
			st.set_color(cols[i])
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for i in idx:
		st.add_index(i)
	st.generate_normals()
	return st.commit()

func _ground_col(x: float, sa: float, h: float) -> Color:
	var lo := col(sf.low)
	var mi := col(sf.mid)
	var hi := col(sf.high)
	var t := clampf((h + 3.0) / 22.0, 0.0, 1.0)
	var v := 0.78 + vnoise(x * 0.08, sa * 0.08, 2.0) * 0.3 + vnoise(x * 0.5, sa * 0.5, 5.0) * 0.12
	var c := lo.lerp(mi, t / 0.25) if t < 0.25 else mi.lerp(hi, (t - 0.25) / 0.75)
	if sf.get("lava", 0) and t > 0.2:
		var n2 := vnoise(x * 0.05, sa * 0.05, 4.0)
		var n3 := vnoise(x * 0.22, sa * 0.22, 6.0)
		var n4 := vnoise(x * 0.6, sa * 0.6, 8.0)
		if n2 > 0.55:
			c = c.lerp(Color.hex(0x6a3a26ff), minf(0.75, (n2 - 0.55) * 2.6) * (0.55 + n3 * 0.6))
		if n3 > 0.62:
			c = c.lerp(Color.hex(0x8a4a2aff), (n3 - 0.62) * 1.6)
		if absf(n4 - 0.5) < 0.025 and n2 > 0.45:
			c = c.lerp(Color.hex(0xff6a1aff), 0.55)
	return Color(c.r * v, c.g * v, c.b * v)

func _add_static(n: Node3D, s1: float, s0: float) -> void:
	M.add_child(n)
	n.visible = s0 < M.s + 560.0
	statics.append({"node": n, "s": s1, "s0": s0})

func _mesh_node(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	return mi

func spawn_ground(s: float) -> void:
	var wd := 420.0
	var ln := 58.0
	var gy := -(BY + 8.0)
	var gm := _plane(s, wd, ln, 96, 15, func(x, sa): return gy + ground_h(x, sa), _ground_col)
	var g := _mesh_node(gm, ground_mat)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_static(g, s + ln / 2.0, s - ln / 2.0)
	if sf.get("lava", 0):
		var lm := _plane(s, wd, ln, 8, 15, func(x, sa): return gy - 1.6, null)
		_add_static(_mesh_node(lm, lava_mat), s + ln / 2.0, s - ln / 2.0)
	if sf.has("water"):
		var wy := gy + float(sf.get("waterY", 0.4))
		var wm := _plane(s, wd, ln, 4, 15, func(x, sa): return wy, null)
		_add_static(_mesh_node(wm, water_mat), s + ln / 2.0, s - ln / 2.0)
		if str(HW.get("gmat", "")) == "ice":
			# Eisschollen auf dem Wasser
			if floe_mat == null:
				floe_mat = StandardMaterial3D.new()
				floe_mat.albedo_color = Color.hex(0xe6f4ffff)
				floe_mat.emission_enabled = true
				floe_mat.emission = Color.hex(0x0c2a44ff)
				floe_mat.roughness = 0.6
				floe_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			var tr: Transform3D = M.frame(s)
			for i in 9:
				var r := rng.randf_range(2.0, 6.5)
				var fl := _mesh_node(spire_mesh(), floe_mat)
				var fx := rng.randf_range(-wd / 2.0, wd / 2.0)
				var fz := rng.randf_range(-ln / 2.0, ln / 2.0)
				var ft: Transform3D = M.frame(s - fz)
				fl.transform = Transform3D(ft.basis * Basis.from_euler(Vector3(0, rng.randf_range(0, 6), 0)) * Basis.from_scale(Vector3(r, r * 0.12, r * rng.randf_range(0.6, 1.1))), ft.origin + ft.basis.x * fx + ft.basis.y * (wy + 0.15))
				_add_static(fl, s + ln / 2.0, s - ln / 2.0)
	if sf.has("grid"):
		var grp := Node3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.18, 0.05, ln)
		for k in range(-6, 7):
			var ln_mi := _mesh_node(bx, grid_mat)
			ln_mi.position = Vector3(k * 14.0, 0.3, 0)
			grp.add_child(ln_mi)
		var bx2 := BoxMesh.new()
		bx2.size = Vector3(wd, 0.05, 0.18)
		grp.add_child(_mesh_node(bx2, grid_mat))
		var tr: Transform3D = M.frame(s)
		tr.origin += tr.basis.y * gy
		grp.transform = tr
		_add_static(grp, s + ln / 2.0, s - ln / 2.0)

# ---------------- Dekor aus der HTML-Bibliothek ----------------
func _from_lib(kind: String, s: float, scl := 1.0, far_x := 0.0) -> void:
	var lst: Array = by_kind[kind]
	if lst.is_empty() or lib_scene == null:
		return
	var i: int = lst[rng.randi() % lst.size()]
	var r: Dictionary = recs[i]
	var src: Node3D = lib_nodes.get(i)
	if src == null:
		return
	var x: float = r.x
	var y: float = r.dy
	if far_x > 0.0:
		x = signf(x if x != 0.0 else 1.0) * far_x
	if sf != null and kind != "d" and in_tunnel_span(s, x):
		return
	if sf != null:
		y += ground_y(x, s)
	var tr: Transform3D = M.frame(s)
	var rot: Array = r.rot
	var b := Basis.from_euler(Vector3(rot[0], rot[1], rot[2]), EULER_ORDER_XYZ)
	var wt := Transform3D(tr.basis * b * src.transform.basis * Basis.from_scale(Vector3.ONE * scl), tr.origin + tr.basis.x * x + tr.basis.y * y)
	var ln: float = float(r.get("len", 0.0))
	# gleiche Objekte abschnittsweise als MultiMesh zeichnen (ein Zeichenaufruf statt vieler)
	var parts = _batch_parts(i, src)
	if parts != null and ln < 1.0:
		_batch_add(i, s, wt)
		return
	var n: Node3D = src.duplicate()
	n.transform = wt
	_add_static(n, s + ln + 30.0, s - 30.0)

# ---------------- Dekor-Bündelung (MultiMesh je Abschnitt) ----------------
const BATCH_LEN := 60.0
var _bparts := {}      # lib-Index -> Array [[mesh, mat, rel, shadow]] oder null
var _bpend := {}       # Abschnitt -> {lib-Index: [Transform3D]}
var _bchunk := -999999

func _batch_parts(i: int, src: Node3D):
	if _bparts.has(i):
		return _bparts[i]
	var out := []
	var ok := _collect_parts(src, Transform3D.IDENTITY, out, true)
	_bparts[i] = out if ok and not out.is_empty() else null
	return _bparts[i]

func _collect_parts(n: Node, rel: Transform3D, out: Array, root: bool) -> bool:
	var r2 := rel
	if not root and n is Node3D:
		r2 = rel * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			return false
		var mat: Material = mi.material_override
		if mat == null:
			var nov := 0
			for si in mi.mesh.get_surface_count():
				if mi.get_surface_override_material(si) != null:
					nov += 1
					mat = mi.get_surface_override_material(si)
			if nov > 0 and mi.mesh.get_surface_count() > 1:
				return false
		out.append([mi.mesh, mat, r2, mi.cast_shadow])
	elif not root and not (n is Node3D and n.get_class() == "Node3D"):
		return false
	for c in n.get_children():
		if not _collect_parts(c, r2, out, false):
			return false
	return true

func _batch_add(i: int, s: float, wt: Transform3D) -> void:
	var c := int(floor(s / BATCH_LEN))
	if c > _bchunk:
		_batch_flush(c)
		_bchunk = c
	if not _bpend.has(c):
		_bpend[c] = {}
	var d: Dictionary = _bpend[c]
	if not d.has(i):
		d[i] = []
	(d[i] as Array).append(wt)

## alle Abschnitte vor 'upto' zu MultiMesh-Knoten machen
func _batch_flush(upto: int) -> void:
	for c in _bpend.keys():
		if int(c) >= upto:
			continue
		var d: Dictionary = _bpend[c]
		var g := Node3D.new()
		for i in d.keys():
			var tfs: Array = d[i]
			for part in _bparts[i]:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = part[0]
				mm.instance_count = tfs.size()
				for k in tfs.size():
					mm.set_instance_transform(k, (tfs[k] as Transform3D) * (part[2] as Transform3D))
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				if part[1] != null:
					mmi.material_override = part[1]
				mmi.cast_shadow = part[3]
				g.add_child(mmi)
		_add_static(g, (int(c) + 1) * BATCH_LEN + 30.0, int(c) * BATCH_LEN - 30.0)
		_bpend.erase(c)

func spawn_decor(s: float) -> void:
	if sf == null:
		# Weltraum: dichter als zuvor – zwei Objekte pro Schritt
		_from_lib("d", s)
		if rng.randf() < 0.7:
			_from_lib("d", s + rng.randf_range(-3, 3))
		return
	_from_lib("g", s)
	if HW.has("decor") and not M.get("calm_decor"):
		for k in 3:
			_from_lib("g", s + rng.randf_range(-3, 3))
		# weiter draußen: große Kulissen-Objekte, damit die Landschaft nicht leer wirkt
		if rng.randf() < 0.55:
			_from_lib("g", s + rng.randf_range(-3, 3), rng.randf_range(1.8, 2.8), rng.randf_range(75.0, 170.0))
	if float(sf.get("canyon", 0.0)) >= 0.5 and (str(HW.get("gmat", "")) != "fungus" or rng.randf() < 0.3):
		_from_lib("w", s)

func in_tunnel(sv: float) -> bool:
	return not M._in_tunnel(sv).is_empty()

func update(_dt: float) -> void:
	update_sky(_dt)
	update_flyers(get_process_delta_time())
	update_life(get_process_delta_time())
	update_tunnel_hazards()
	var ahead: float = M.s + 470.0
	if sf != null:
		while next_ground < ahead + 60.0:
			spawn_ground(next_ground)
			next_ground += 42.0
		var calm: bool = M.game != null and (M.game.boss != null or M.game.passage != null)
		if calm:
			next_pillar = maxf(next_pillar, ahead + 200.0)
		while next_pillar < ahead:
			if not in_tunnel(next_pillar) and not in_tunnel(next_pillar + 30.0) and not in_tunnel(next_pillar - 30.0):
				spawn_pillar(next_pillar)
			next_pillar += rng.randf_range(110.0, 190.0)
	if not deck_scenes.is_empty():
		while next_deck < ahead + 60.0:
			if not in_tunnel(next_deck + 21.0) and not in_tunnel(next_deck - 21.0):
				var dn: Node3D = (deck_scenes[rng.randi() % deck_scenes.size()] as PackedScene).instantiate()
				M.assets._fix(dn, true)
				dn.transform = M.frame(next_deck)
				_add_static(dn, next_deck + 21.0 + 30.0, next_deck - 21.0)
			next_deck += 42.0
		while ring_scene != null and next_ring < ahead:
			if not in_tunnel(next_ring):
				var rn: Node3D = ring_scene.instantiate()
				M.assets._fix(rn, true)
				rn.transform = M.frame(next_ring)
				_add_static(rn, next_ring + 30.0, next_ring - 10.0)
			next_ring += rng.randf_range(260.0, 480.0)
	while next_decor < ahead:
		if not in_tunnel(next_decor):
			spawn_decor(next_decor)
			if rng.randf() < 0.05:
				spawn_shafts(next_decor)
		next_decor += rng.randf_range(4.0, 9.0)
	for i in range(statics.size() - 1, -1, -1):
		var st: Dictionary = statics[i]
		if st.s < M.s - 60.0:
			(st.node as Node).queue_free()
			statics.remove_at(i)
		elif not hyper:
			(st.node as Node3D).visible = st.s0 < M.s + 560.0

# ---------------- Felsmassive mit Durchflugloch (spawnMassif + boreBody) ----------------
func N2(x: float, y: float, z: float, f: float, sd: float) -> float:
	return (vnoise(x * f + sd, y * f, z * f - sd) - 0.5) * 2.0

func _smq(a0: float, b0: float, v: float) -> float:
	var q := clampf((v - a0) / (b0 - a0), 0.0, 1.0)
	return q * q * (3.0 - 2.0 * q)

func pal_key() -> String:
	var gm := str(HW.get("gmat", ""))
	var pn := str(HW.get("pano", ""))
	if gm == "ice" or gm == "lava" or gm == "fungus":
		return gm
	if pn == "dune":
		return "dune"
	if pn == "stack":
		return "stack"
	return "grass"

## Farbpalette für Berge, Massive und Tunnelberge: aus Boden- und Felsfarben dieser Welt
var _wpal: Dictionary = {}
func world_pal() -> Dictionary:
	if not _wpal.is_empty():
		return _wpal
	var gm := str(HW.get("gmat", ""))
	if gm == "ice" or gm == "lava":
		_wpal = MPAL[gm]
		return _wpal
	var rk: Array = HW.get("rock", [0x8a8070, 0x6a6258])
	if sf == null:
		_wpal = {"base": rk[1], "base2": rk[1], "mid": rk[0], "rock": rk[0], "rock2": rk[1], "snow": 0xffffff, "snowH": 9999}
	else:
		_wpal = {"base": sf.mid, "base2": sf.low, "mid": sf.high, "rock": rk[0], "rock2": rk[1], "snow": 0xffffff, "snowH": 9999}
		if gm == "fungus" and MPAL.has("fungus"):
			_wpal = MPAL.fungus
		elif str(HW.get("pano", "")) == "dune" and MPAL.has("dune"):
			_wpal = MPAL.dune
	return _wpal

func pal_col(pal: Dictionary, e: float, n1: float, n2: float) -> Color:
	var c := col(pal.base).lerp(col(pal.base2), n1 * 0.5 + 0.5)
	c = c.lerp(col(pal.mid), _smq(0.22, 0.38, e) * 0.6)
	var ca := col(pal.rock).lerp(col(pal.rock2), n2 * 0.5 + 0.5)
	c = c.lerp(ca, _smq(0.34, 0.6, e))
	if float(pal.snowH) < 200.0:
		c = c.lerp(col(pal.snow), _smq(0.82, 0.97, e))
	return c

var bore_mat: StandardMaterial3D
var bore_mat_in: StandardMaterial3D
func _bore_mat_in() -> StandardMaterial3D:
	if bore_mat_in == null:
		bore_mat_in = _bore_mat().duplicate()
		bore_mat_in.cull_mode = BaseMaterial3D.CULL_BACK
	return bore_mat_in
func _bore_mat() -> StandardMaterial3D:
	if bore_mat == null:
		bore_mat = StandardMaterial3D.new()
		bore_mat.vertex_color_use_as_albedo = true
		bore_mat.roughness = 0.9
		bore_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		bore_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
		bore_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bore_mat.rim_enabled = true
		bore_mat.rim = 0.35
		bore_mat.rim_tint = 0.6
		bore_mat.albedo_texture = M.assets.tex("T_rock_map")
		bore_mat.uv1_triplanar = true
		bore_mat.uv1_world_triplanar = true
		bore_mat.uv1_scale = Vector3.ONE * 0.08
		var nt: Texture2D = M.assets.normal_from_bump("T_rock_bump", 3.0)
		if nt != null:
			bore_mat.normal_enabled = true
			bore_mat.normal_texture = nt
			bore_mat.normal_scale = 1.0
	return bore_mat

func _w(sv: float, x: float, y: float) -> Vector3:
	var tr: Transform3D = M.frame(sv)
	return tr.origin + tr.basis.x * x + tr.basis.y * y

## o: {s0, len, inner(a,s)->V2, outer(a,s)->V2, col_in(x,y,s)->Color, col_out, seg, step, lip, nl, sd, mat}
func bore_body(o: Dictionary) -> void:
	var SEG: int = o.get("seg", 40)
	var STEP: float = o.get("step", 2.6)
	var s0: float = o.s0
	var s1: float = o.s0 + o.len
	var NR := maxi(2, roundi(o.len / STEP))
	var NL: int = o.get("nl", 7)
	var inner: Callable = o.inner
	var outer: Callable = o.outer
	var ci: Callable = o.col_in
	var co: Callable = o.col_out
	var mat: Material = o.get("mat", _bore_mat())
	var ring_s := func(r: int) -> float: return s0 + (s1 - s0) * r / NR
	var r0 := 0
	while r0 < NR:
		var r1 := mini(NR, r0 + 7)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if o.get("flat", false):
			st.set_smooth_group(-1)
		var sti := SurfaceTool.new()
		sti.begin(Mesh.PRIMITIVE_TRIANGLES)
		if o.get("flat_in", true):
			sti.set_smooth_group(-1)
		var hole: Callable = o.get("hole", Callable())
		for r in range(r0, r1):
			var sa: float = ring_s.call(r)
			var sb: float = ring_s.call(r + 1)
			for k in SEG:
				var k2 := (k + 1) % SEG
				var aa := k * TAU / SEG
				var ab := k2 * TAU / SEG
				if hole.is_valid() and hole.call((aa + ab) * 0.5, (sa + sb) * 0.5):
					continue
				var a: Vector2 = inner.call(aa, sa)
				var b: Vector2 = inner.call(ab, sa)
				var c: Vector2 = inner.call(aa, sb)
				var d: Vector2 = inner.call(ab, sb)
				_q(sti, [a, sa], [b, sa], [c, sb], [d, sb], ci)
				var A: Vector2 = outer.call(aa, sa)
				var Bo: Vector2 = outer.call(ab, sa)
				var C: Vector2 = outer.call(aa, sb)
				var D: Vector2 = outer.call(ab, sb)
				_q(st, [Bo, sa], [A, sa], [D, sb], [C, sb], co)
		st.generate_normals()
		var mi := _mesh_node(st.commit(), mat)
		_add_static(mi, ring_s.call(r1) + 20.0, ring_s.call(r0) - 70.0)
		# Innenröhre nur von innen sichtbar
		sti.generate_normals()
		_add_static(_mesh_node(sti.commit(), o.get("mat_in", mat)), ring_s.call(r1) + 20.0, ring_s.call(r0) - 70.0)
		r0 = r1
		await get_tree().process_frame
	# Mündungen: Lippe vom Innenrand zur Außenkante
	var lip: float = o.get("lip", 5.0)
	var sd: float = o.get("sd", 0.0)
	for pair in [[s0, 1.0], [s1, -1.0]]:
		var se: float = pair[0]
		var dir: float = pair[1]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var P := func(k: int, t: float) -> Array:
			var a := k * TAU / SEG
			var i: Vector2 = inner.call(a, se)
			var u: Vector2 = outer.call(a, se)
			var bump := sin(t * PI) * (N2(cos(a) * 3.0, sin(a) * 3.0, t * 3.0, 1.0, sd) * 0.5 + 0.5) * lip
			var cc: Color = (ci.call(i.x, i.y, se) as Color).lerp(co.call(u.x, u.y, se), minf(1.0, t * 1.6))
			return [i.lerp(u, t), se + dir * bump, cc]
		for l in NL:
			for k in SEG:
				var k2 := (k + 1) % SEG
				var t0 := float(l) / NL
				var t1 := float(l + 1) / NL
				var A: Array = P.call(k, t0)
				var Bv: Array = P.call(k2, t0)
				var C: Array = P.call(k, t1)
				var D: Array = P.call(k2, t1)
				for v in [A, C, Bv, Bv, C, D]:
					st.set_color(v[2])
					st.add_vertex(_w(v[1], v[0].x, v[0].y))
		st.generate_normals()
		_add_static(_mesh_node(st.commit(), mat), se + 20.0, se - 70.0)
		await get_tree().process_frame

func _q(st: SurfaceTool, A: Array, Bv: Array, C: Array, D: Array, cf: Callable) -> void:
	for v in [A, C, Bv, Bv, C, D]:
		var p: Vector2 = v[0]
		st.set_color(cf.call(p.x, p.y, v[1]))
		st.add_vertex(_w(v[1], p.x, p.y))

func spawn_massif(s: float) -> void:
	var gy := -(BY + 8.0)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var sz := rng.randf_range(0.75, 1.35)
	var W := rng.randf_range(BX * 1.2, BX * 2.0) * sz
	var cx := side * rng.randf_range(BX * 0.3, BX * 0.85)
	var top := BY + rng.randf_range(4, 26) * sz
	var D := rng.randf_range(18, 42) * sz
	var rx := rng.randf_range(5.2, 8.5)
	var ry := rng.randf_range(4.4, 7.0)
	# Formen: Block, schlanker Felsbogen, hoher Monolith, breiter Tafelfels
	var form: String = ["block", "arch", "arch", "tall", "wide"][rng.randi() % 5]
	match form:
		"arch":
			D = rng.randf_range(8.0, 14.0)
			W = rng.randf_range(BX * 0.9, BX * 1.3)
			rx = rng.randf_range(6.5, 9.0)
			ry = rng.randf_range(6.0, 8.5)
			top = BY + rng.randf_range(2, 10)
		"tall":
			W = rng.randf_range(BX * 0.9, BX * 1.2)
			top = BY + rng.randf_range(30, 55)
			D = rng.randf_range(14, 24)
		"wide":
			W = rng.randf_range(BX * 2.2, BX * 3.0)
			top = BY + rng.randf_range(0, 8)
			D = rng.randf_range(24, 40)
	var hx := cx + rng.randf_range(-W * 0.18, W * 0.18)
	var hy := rng.randf_range(-BY * 0.35, BY * 0.4)
	var pal: Dictionary = world_pal()
	var sd := rng.randf_range(0, 999)
	var Hm := top - gy
	var inner := func(a: float, ss: float) -> Vector2:
		var n := N2(cos(a) * 2.0, sin(a) * 2.0, ss * 0.05, 1.0, sd) * 0.07
		return Vector2(hx + cos(a) * rx * (1.0 + n), hy + sin(a) * ry * (1.0 + n))
	var outer := func(a: float, ss: float) -> Vector2:
		var ca := cos(a)
		var sa := sin(a)
		var n := N2(ca * 2.0, sa * 2.0, ss * 0.03, 1.0, sd + 3.0)
		var e := minf(1.0, minf(ss - (s - D / 2.0), (s + D / 2.0) - ss) / (D * 0.35))
		var tp := 0.7 + 0.3 * sin(maxf(0.0, e) * PI / 2.0)
		var x := hx + ca * (W / 2.0) * (1.0 + 0.18 * n) * tp
		var y := (hy + sa * (top - hy) * (1.0 + 0.12 * n) * tp) if sa > 0.0 else (hy + sa * (hy - gy + 12.0))
		x += ca * (N2(x, y, ss, 0.12, sd + 5.0) * 3.5 + N2(x, y, ss, 0.35, sd + 12.0) * 1.2)
		y += maxf(0.0, sa) * (N2(x, y, ss, 0.1, sd + 6.0) * 6.0 + N2(x, y, ss, 0.3, sd + 13.0) * 1.5)
		var pt := Vector2(x, maxf(y, gy - 12.0))
		var ip: Vector2 = inner.call(a, ss)
		var cc := Vector2(hx, hy)
		var need := (ip - cc).length() + 4.0
		if (pt - cc).length() < need:
			pt = cc + (pt - cc).normalized() * need
		return pt
	var gm := str(HW.get("gmat", ""))
	var col_out := func(x: float, y: float, ss: float) -> Color:
		return massif_col(x, y, ss, sd)
	var col_in := func(x: float, y: float, ss: float) -> Color:
		var c: Color = col_out.call(x, y, ss)
		return Color(c.r * 0.72, c.g * 0.72, c.b * 0.72) if gm != "lava" else c
	var mo: Material = massif_mat(false)
	var mi_: Material = massif_mat(true)
	await bore_body({"s0": s - D / 2.0, "len": D, "inner": inner, "outer": outer, "col_in": col_in, "col_out": col_out, "sd": sd, "seg": 32, "step": 3.0, "lip": 2.5, "nl": 6, "mat": mo, "mat_in": mi_})
	_massif_deco(s, D, hx, hy, rx, ry, top, outer)
	if str(HW.get("gmat", "")) == "lava":
		var gl: Node3D = M.assets.glow(Color.hex(0xff6020ff), rx * 3.0, 0.5)
		gl.global_transform = Transform3D(Basis(), _w(s, hx, hy))
		_add_static(gl, s + 10.0, s - 10.0)
	var iw := rx * 0.74
	var ih := ry * 0.74
	var hz := D * 0.36
	var L0 := cx - W / 2.0 * 0.8
	var R0 := cx + W / 2.0 * 0.8
	var T0 := minf(top, hy + ih + (top - hy) * 0.75)
	var G0 := gy
	var g = M.game
	if hx - iw > L0:
		g.add_obst(s, (L0 + hx - iw) / 2.0, (G0 + T0) / 2.0, (hx - iw - L0) / 2.0, (T0 - G0) / 2.0, hz)
	if R0 > hx + iw:
		g.add_obst(s, (R0 + hx + iw) / 2.0, (G0 + T0) / 2.0, (R0 - hx - iw) / 2.0, (T0 - G0) / 2.0, hz)
	g.add_obst(s, hx, (hy + ih + T0) / 2.0, iw, (T0 - hy - ih) / 2.0, hz)
	g.add_obst(s, hx, (G0 + hy - ih) / 2.0, iw, (hy - ih - G0) / 2.0, hz)

# ---------------- Säulen (addObst-Optik je Welt) ----------------
var spire_meshes: Array = []
func spire_mesh() -> Mesh:
	if spire_meshes.is_empty():
		for i in 5:
			var n: Node3D = M.assets.model("spire%d" % i, false)
			var mi := _first_mesh(n)
			if mi != null:
				spire_meshes.append(mi.mesh)
			n.free()
	if spire_meshes.is_empty():
		return BoxMesh.new()
	return spire_meshes[rng.randi() % spire_meshes.size()]

func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _first_mesh(c)
		if r != null:
			return r
	return null

func rock_mat_for_world() -> Material:
	var gm := str(HW.get("gmat", ""))
	if gm == "lava":
		return M.assets.mat("M2.lava")
	if gm == "ice":
		return M.assets.mat("M2.iceRock")
	if gm == "fungus":
		return M.assets.mat("M2.fungus")
	return M.assets.mat("M.rock" if rng.randf() < 0.5 else "M.rock2")

func _bx(sz: Vector3, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = sz
	var mi := _mesh_node(b, mat)
	mi.position = pos
	return mi

func add_obst_look(s: float, x: float, y: float, hx: float, hy: float, hz: float, look: String) -> void:
	var g := Node3D.new()
	if look == "rock":
		var lng := maxf(hx, hy)
		var sht := minf(hx, hy)
		var r := _mesh_node(spire_mesh(), rock_mat_for_world())
		r.scale = Vector3(sht * 1.45, lng * 2.15, hz * 1.45)
		r.rotation = Vector3(0, rng.randf_range(0, 6), PI / 2.0 if hx > hy else 0.0)
		g.add_child(r)
	elif look == "bldg":
		g.add_child(_bx(Vector3(hx * 2, hy * 2, hz * 2), M.assets.mat("M.bldg")))
		var nm := StandardMaterial3D.new()
		nm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nm.albedo_color = Color.hex([0xff30c0ff, 0x30e0ffff, 0xffe040ff][rng.randi() % 3]) * 1.4
		g.add_child(_bx(Vector3(hx * 2 + 0.2, 0.4, hz * 2 + 0.2), nm, Vector3(0, hy - 1, 0)))
		g.add_child(_bx(Vector3(hx * 1.2, 1.6, hz * 1.2), M.assets.mat("M.stationDark"), Vector3(0, hy + 0.8, 0)))
	elif look == "mush":
		var cy := CylinderMesh.new()
		cy.top_radius = 0.5
		cy.bottom_radius = 0.5
		cy.height = 1.0
		var stem := _mesh_node(cy, M.assets.mat("M2.fungus"))
		stem.scale = Vector3(hx * 1.1, hy * 2, hx * 1.1)
		g.add_child(stem)
		var sp := SphereMesh.new()
		sp.radius = 0.5
		sp.height = 1.0
		var cap := _mesh_node(sp, M.assets.mat("M.mushCap"))
		cap.scale = Vector3(hx * 3.4, hx * 1.3, hx * 3.4)
		cap.position.y = hy
		g.add_child(cap)
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.albedo_color = Color.hex(0x80ffe0ff) * 1.3
		for i in 6:
			var a := i / 6.0 * TAU
			var d := _mesh_node(sp, dm)
			d.scale = Vector3.ONE * 0.5
			d.position = Vector3(cos(a) * hx * 2.4, hy - 0.4, sin(a) * hx * 2.4)
			g.add_child(d)
	if look != "none":
		var tr: Transform3D = M.frame(s)
		g.transform = Transform3D(tr.basis, tr.origin + tr.basis.x * x + tr.basis.y * y)
		_add_static(g, s + hz + 10.0, s - hz - 10.0)
	M.game.add_obst(s, x, y, hx, hy, hz)

func spawn_pillar(s: float, force_arch = null) -> void:
	var gy := -(BY + 8.0)
	var look := str(HW.get("pillarLook", "rock"))
	if force_arch != true and (force_arch == false or rng.randf() < 0.5):
		var x := rng.randf_range(-BX * 0.65, BX * 0.65)
		var top := rng.randf_range(-BY * 0.2, BY * 0.6)
		var hy := (top - gy) / 2.0
		add_obst_look(s, x, gy + hy, 2.8, hy, 2.8, look)
	elif not HW.get("noMassif", false):
		spawn_massif(s)
	else:
		var x := rng.randf_range(-BX * 0.65, BX * 0.65)
		var top := rng.randf_range(-BY * 0.1, BY * 0.7)
		var hy := (top - gy) / 2.0
		add_obst_look(s, x, gy + hy, 3.2, hy, 3.2, look)

# ---------------- Himmel, Tageszeit (MOOD) und Wetter wie applyWorld ----------------
var mood := "tag"
var weather := ""
var mood_tint := Color.BLACK
var mood_k := 0.0
var mood_dark := 1.0
var sky_root: Node3D
var weather_p: GPUParticles3D

func MC(h) -> Color:
	var c := col(h)
	if mood_k > 0.0:
		c = c.lerp(mood_tint, mood_k)
	return Color(c.r * mood_dark, c.g * mood_dark, c.b * mood_dark)

func _pick(a: Array):
	return a[rng.randi() % a.size()]

func apply_env() -> void:
	var pano := str(HW.get("pano", ""))
	var gm := str(HW.get("gmat", ""))
	mood = _pick(["tag", "tag", "abend", "nacht"]) if sf != null and pano != "city" else "tag"
	if M.autotest:
		mood = "tag"
	mood_tint = Color.hex(0xff7a40ff) if mood == "abend" else Color.hex(0x1a2a60ff)
	mood_k = 0.35 if mood == "abend" else (0.55 if mood == "nacht" else 0.0)
	mood_dark = 0.45 if mood == "nacht" else (0.85 if mood == "abend" else 1.0)
	weather = ""
	if sf != null:
		var opts: Array = [null]
		if gm == "lava":
			opts = ["asche", "asche", null]
		elif gm == "ice":
			opts = ["schnee", null]
		elif pano == "city" or pano == "stack":
			opts = ["regen", "regen", null]
		elif pano == "dune":
			opts = [null]
		else:
			opts = ["regen", null, null]
		var wv = _pick(opts)
		weather = "" if wv == null else str(wv)
	var env: Environment = M.env
	env.fog_light_color = MC(HW.fog)
	if str(HW.get("gmat", "")) == "lava":
		# Lava: dunklerer, dünnerer Dunst – Glut und Basalt sollen sich abheben statt alles rot einzufärben
		env.fog_light_color = MC(HW.fog).darkened(0.35)
	var sky: Array = HW.sky
	var sm := env.sky.sky_material as ShaderMaterial
	if sm != null:
		if sf != null:
			sm.set_shader_parameter("zenith", MC(sky[0]))
			sm.set_shader_parameter("horizon", MC(sky[1]).lerp(MC(HW.fog), 0.5))
			# Himmelsschleier/Polarlicht wie die Nebelfarbe der HTML-Version
			var nb2 := col(HW.neb)
			sm.set_shader_parameter("neb1", Color(nb2.r * 0.55, nb2.g * 0.55, nb2.b * 0.55))
			sm.set_shader_parameter("neb_strength", 2.2 if mood == "nacht" else 1.4)
		else:
			var nb := col(HW.neb)
			var rm := col(HW.rim)
			sm.set_shader_parameter("neb1", Color(nb.r * 0.55, nb.g * 0.55, nb.b * 0.55))
			sm.set_shader_parameter("neb2", Color(rm.r * 0.5, rm.g * 0.5, rm.b * 0.5))
			sm.set_shader_parameter("base", col(sky[2]))
	var sun: DirectionalLight3D = M.sun
	sun.light_color = Color.hex(0xffa060ff) if mood == "abend" else (Color.hex(0x8aa0ffff) if mood == "nacht" else col(HW.sun))
	sun.light_energy = (0.7 if mood == "nacht" else (1.1 if mood == "abend" else 1.3)) * 1.25
	M.sun_energy = sun.light_energy
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = MC(HW.hemi)
	env.ambient_light_energy = float(HW.get("hemiI", 0.55)) * 1.1
	M.amb_base = env.ambient_light_energy
	env.tonemap_exposure = float(HW.get("exp", 1.12)) * (1.15 if mood == "nacht" else 1.0)
	env.glow_intensity = minf(0.85, float(HW.get("bloom", 0.45)) * 1.4 + 0.1) * 1.4
	_build_sky()
	_build_weather()
	build_pano()
	if mood != "tag" or weather != "":
		var txt := ""
		if sf != null and mood != "tag":
			txt = "ABENDDÄMMERUNG" if mood == "abend" else "NACHT"
		if weather != "":
			txt += (" · " if txt != "" else "") + weather.to_upper()
		if txt != "":
			get_tree().create_timer(1.8).timeout.connect(func(): M.show_msg(txt, 2.0))

func _unshaded(c: Color, op := 1.0, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r, c.g, c.b, op)
	m.disable_fog = true
	if op < 1.0 or add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _build_sky() -> void:
	sky_root = Node3D.new()
	M.add_child(sky_root)
	var pl = HW.get("planet")
	if pl != null:
		var pt: Texture2D = load("res://assets/tex/planet%d.jpg" % hidx) if ResourceLoader.exists("res://assets/tex/planet%d.jpg" % hidx) else null
		var sp := SphereMesh.new()
		sp.radius = 260.0
		sp.height = 520.0
		sp.radial_segments = 48
		sp.rings = 24
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = pt
		pm.albedo_color = Color.hex(0x9a9a9aff)
		pm.disable_fog = true
		pm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		var pmi := _mesh_node(sp, pm)
		pmi.position = Vector3(-480, -170, -1500)
		pmi.rotation.z = 0.35
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_root.add_child(pmi)
		var a0: Array = pl[0]
		var atm: Node3D = M.assets.glow(Color(a0[0] / 400.0, a0[1] / 400.0, a0[2] / 400.0), 760.0, 0.4)
		atm.position = Vector3(-480, -170, -1530)
		sky_root.add_child(atm)
		if HW.get("ring", false):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 96:
				var a := i * TAU / 96.0
				var b := (i + 1) * TAU / 96.0
				var p1 := Vector3(cos(a) * 330, sin(a) * 330, 0)
				var p2 := Vector3(cos(a) * 470, sin(a) * 470, 0)
				var p3 := Vector3(cos(b) * 330, sin(b) * 330, 0)
				var p4 := Vector3(cos(b) * 470, sin(b) * 470, 0)
				for v in [p1, p2, p3, p3, p2, p4]:
					st.add_vertex(v)
			var rmi := _mesh_node(st.commit(), _unshaded(Color.hex(0xc8b4d8ff), 0.22))
			rmi.position = pmi.position
			rmi.rotation = Vector3(1.25, 0.2, 0.35)
			sky_root.add_child(rmi)
	if not HW.get("bigSun", false):
		var sg: Node3D = M.assets.glow(col(HW.sun), 500.0, 0.3 if (sf != null and mood == "abend") else 0.8)
		sg.position = Vector3(-900, 1100, 1000)
		sky_root.add_child(sg)

func _build_weather() -> void:
	if weather == "":
		return
	weather_p = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(60, 2, 60)
	var q := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if weather == "regen" else BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = M.assets.tex("glowTex")
	weather_p.amount = 900
	weather_p.lifetime = 2.2
	match weather:
		"regen":
			q.size = Vector2(0.06, 2.4)
			pm.direction = Vector3(0.1, -1, 0.3)
			pm.spread = 3.0
			pm.initial_velocity_min = 70.0
			pm.initial_velocity_max = 90.0
			pm.gravity = Vector3.ZERO
			pm.color = Color(0.75, 0.85, 1.0, 0.45)
			mat.albedo_texture = null
		"schnee":
			q.size = Vector2(0.35, 0.35)
			pm.direction = Vector3(0.3, -1, 0)
			pm.spread = 25.0
			pm.initial_velocity_min = 5.0
			pm.initial_velocity_max = 9.0
			pm.gravity = Vector3.ZERO
			pm.turbulence_enabled = true
			pm.color = Color(1, 1, 1, 0.9)
			weather_p.lifetime = 6.0
		"asche":
			q.size = Vector2(0.3, 0.3)
			pm.direction = Vector3(0.2, -1, 0)
			pm.spread = 40.0
			pm.initial_velocity_min = 3.0
			pm.initial_velocity_max = 7.0
			pm.gravity = Vector3.ZERO
			pm.turbulence_enabled = true
			var gr := Gradient.new()
			gr.set_color(0, Color(1.0, 0.5, 0.15, 0.9))
			gr.set_color(1, Color(0.35, 0.3, 0.3, 0.7))
			var gt := GradientTexture1D.new()
			gt.gradient = gr
			pm.color_ramp = gt
			weather_p.lifetime = 6.0
	q.material = mat
	weather_p.draw_pass_1 = q
	weather_p.process_material = pm
	weather_p.visibility_aabb = AABB(Vector3(-80, -80, -80), Vector3(160, 160, 160))
	weather_p.local_coords = false
	M.add_child(weather_p)

var motes_p: GPUParticles3D
## Schwebeteilchen wie spawnMotes: kleine Leuchtpunkte am Bahnrand, an denen man vorbeirauscht
func _build_motes() -> void:
	motes_p = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0, 0, 1)
	pm.emission_ring_radius = BX + 8.0
	pm.emission_ring_inner_radius = BX + 2.0
	pm.emission_ring_height = 30.0
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.color = col(HW.motes)
	var q := QuadMesh.new()
	q.size = Vector2(0.45, 0.45)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = M.assets.tex("glowTex")
	q.material = m
	motes_p.draw_pass_1 = q
	motes_p.process_material = pm
	motes_p.amount = 500
	motes_p.lifetime = 5.0
	motes_p.local_coords = false
	motes_p.visibility_aabb = AABB(Vector3(-400, -400, -400), Vector3(800, 800, 800))
	M.add_child(motes_p)

func update_sky(dt: float) -> void:
	if motes_p == null and M.cam != null:
		_build_motes()
	if motes_p != null:
		motes_p.global_transform = M.frame(M.s + 120.0)
	if sky_root != null and M.cam != null:
		sky_root.global_position = M.cam.global_position
	if pano != null and M.cam != null:
		var cp: Vector3 = M.cam.global_position
		pano.global_position = Vector3(cp.x, cp.y - (BY + 8.0) - 20.0, cp.z)
	if weather_p != null:
		var tr: Transform3D = M.frame(M.s + 30.0)
		weather_p.global_position = tr.origin + tr.basis.y * (18.0 if weather == "regen" else 25.0)

# ---------------- Höhlen/Tunnel wie spawnTunnel der HTML-Version ----------------
var tun_mats := {}
var tpillars: Array = []
var spore_guns: Array = []

## Höhlenprofil je Welt: Farben, Adern, Licht, Deko und Form (rau, hoch/flach) – jede Welt anders
const TPROF := {
	"OZEANWELT THALASSA": {"label": "MEERESGROTTE", "c1": 0x3e6e72, "c2": 0x0c2230, "c3": 0x50f0ff, "glow": 0.1, "light": 0x40e0ff, "deco": "algae", "fog": 0x041a24, "veins": true, "rough": 0.8, "sx": 1.05, "sy": 0.95},
	"PILZWALD MYKOS": {"label": "PILZHÖHLE", "c1": 0x5a2a6a, "c2": 0x1a0a22, "c3": 0x60ffd0, "glow": 0.14, "light": 0x60ffd0, "deco": "mush", "fog": 0x10061a, "veins": true, "rough": 1.1, "sx": 1.0, "sy": 1.0},
	"WÜSTENPLANET ARRAKON": {"label": "SANDSTEINSCHLUCHT", "c1": 0xc8945a, "c2": 0x6a3c1e, "c3": 0xf0d090, "glow": 0.05, "light": 0xffc070, "deco": "sand", "fog": 0x2a1808, "bands": true, "rough": 0.7, "sx": 0.82, "sy": 1.3},
	"GEWITTERNEBEL": {"label": "STURMHÖHLE", "c1": 0x4a4a6e, "c2": 0x12121e, "c3": 0x80c8ff, "glow": 0.2, "light": 0x80b0ff, "deco": "arcs", "fog": 0x080818, "veins": true, "rough": 1.5, "sx": 1.0, "sy": 1.0},
	"EREIGNISHORIZONT": {"label": "LEERE", "c1": 0x2a1a3a, "c2": 0x060208, "c3": 0xb060ff, "glow": 0.25, "light": 0xa050ff, "deco": "void", "fog": 0x05020a, "veins": true, "rough": 1.2, "sx": 1.1, "sy": 0.9},
	"SONNENKORONA HELIOS": {"label": "GLUTHÖHLE", "c1": 0x4a3020, "c2": 0x140804, "c3": 0xffc040, "glow": 0.35, "light": 0xffb030, "deco": "lava", "fog": 0x241004, "veins": true, "rough": 1.3, "sx": 1.0, "sy": 1.0},
}
var tprof: Dictionary = {}
func tunnel_key() -> String:
	var t = HW.get("tunnel")
	if t is Dictionary:
		tprof = TUN[str(t.key)]
		return str(t.key)
	var gm := str(HW.get("gmat", ""))
	if gm == "ice" or gm == "lava":
		tprof = TUN[gm]
		return gm
	if not TUN.has("welt"):
		var pr: Dictionary = TPROF.get(str(HW.name), {})
		if pr.is_empty():
			var rk: Array = HW.get("rock", [0x8a8070, 0x6a6258])
			pr = {"label": "HÖHLE", "c1": rk[0], "c2": rk[1], "c3": HW.get("rim", 0xffffff), "glow": 0.08, "light": HW.get("motes", 0xffe0b0), "deco": "rock", "fog": 0x100c08}
		TUN["welt"] = pr
	tprof = TUN["welt"]
	return "welt"


# ======================= Tunnel-Varianten (keine zwei Höhlen gleich) =======================
var tvar: Dictionary = {}
var _last_tv := ""
const TV_CRYS := {
	"ASTEROIDENGÜRTEL KEPLER": Color(0.75, 0.88, 1.0), "GEFRORENER OZEAN NIFL": Color(0.35, 0.7, 1.0),
	"LAVAPLANET SURTR": Color(1.0, 0.42, 0.08), "KRISTALLNEBEL": Color(0.72, 0.35, 1.0),
	"OZEANWELT THALASSA": Color(0.2, 1.0, 0.9), "PILZWALD MYKOS": Color(0.3, 1.0, 0.75),
	"WÜSTENPLANET ARRAKON": Color(1.0, 0.68, 0.22), "SMARAGDGÜRTEL": Color(0.25, 1.0, 0.4),
	"GEWITTERNEBEL": Color(0.5, 0.8, 1.0), "EREIGNISHORIZONT": Color(0.7, 0.3, 1.0),
	"SONNENKORONA HELIOS": Color(1.0, 0.75, 0.2),
}

## Variante für den nächsten Tunnel wählen: Pool je Welt, nie zweimal hintereinander dieselbe
func _pick_tvar(s0: float, ln: float) -> void:
	var wn := str(HW.name)
	var pool: Array
	if sf != null:
		pool = ["grotte", "schlund", "spalt", "dom", "spirale"]
	else:
		pool = ["hoehle", "spirale", "dom", "loecher", "schlund"]
		if wn in ["ASTEROIDENGÜRTEL KEPLER", "SMARAGDGÜRTEL"]:
			pool += ["ringtunnel", "ringtunnel"]
		if wn == "SONNENKORONA HELIOS":
			pool += ["reaktor", "reaktor"]
		if wn in ["EREIGNISHORIZONT", "GEWITTERNEBEL", "KRISTALLNEBEL"]:
			pool += ["wurmloch", "wurmloch"]
	pool.erase(_last_tv)
	var k: String = pool[rng.randi() % pool.size()]
	for ua in OS.get_cmdline_user_args():
		if ua.begins_with("--tvar="):
			k = ua.substr(7)
	_last_tv = k
	var cc: Color = TV_CRYS.get(wn, col(tprof.get("light", 0xffffff)) if not tprof.is_empty() else Color(0.6, 0.9, 1.0))
	var v := {"kind": k, "s0": s0, "ln": ln, "sxm": 1.0, "sym": 1.0, "twist": 0.0, "cham": 0.0, "chn": 2, "cph": 0.0,
		"rough": 1.0, "fq": 1.0, "soff": rng.randf_range(100.0, 9000.0), "hue": rng.randf_range(-0.04, 0.04),
		"dark": rng.randf_range(0.42, 0.62) if sf == null else rng.randf_range(0.22, 0.4),
		"cden": rng.randf_range(0.7, 1.5), "csize": rng.randf_range(0.75, 1.35), "deco_den": 1.0,
		"crys": Color.from_hsv(fposmod(cc.h + rng.randf_range(-0.05, 0.05), 1.0), cc.s, cc.v), "label": ""}
	match k:
		"grotte":
			v.sxm = rng.randf_range(1.12, 1.3); v.sym = rng.randf_range(1.0, 1.12)
			v.cham = rng.randf_range(0.22, 0.38); v.chn = rng.randi_range(2, 3); v.label = "GROTTE"
		"schlund":
			v.twist = rng.randf_range(0.004, 0.009) * (-1.0 if rng.randf() < 0.5 else 1.0)
			v.rough = rng.randf_range(1.25, 1.6); v.fq = rng.randf_range(1.3, 1.7); v.cham = 0.08; v.label = "SCHLUND"
			v.cden *= 0.7
		"spalt":
			v.sym = rng.randf_range(1.3, 1.5); v.rough = rng.randf_range(0.7, 0.9); v.fq = 0.8; v.cham = 0.12; v.label = "FELSSPALT"
		"dom":
			v.sxm = rng.randf_range(1.25, 1.45); v.sym = rng.randf_range(1.2, 1.4); v.cham = rng.randf_range(0.4, 0.55)
			v.chn = 1; v.cph = 0.0; v.label = "KRISTALLDOM"; v.cden *= 1.4; v.csize *= 1.3
		"spirale":
			v.twist = rng.randf_range(0.012, 0.02) * (-1.0 if rng.randf() < 0.5 else 1.0)
			v.sxm = rng.randf_range(1.05, 1.15); v.rough = rng.randf_range(1.2, 1.45); v.label = "WINDUNG"
		"hoehle":
			v.sxm = rng.randf_range(1.0, 1.2); v.sym = rng.randf_range(1.0, 1.15); v.cham = rng.randf_range(0.1, 0.3)
			v.chn = rng.randi_range(1, 3); v.cph = rng.randf_range(0, PI); v.label = "HÖHLE"
		"loecher":
			v.sxm = rng.randf_range(1.05, 1.2); v.rough = rng.randf_range(1.0, 1.3); v.label = "LÖCHRIGER ASTEROID"
			v.cden *= 0.6
		"ringtunnel":
			v.sxm = 1.18; v.sym = 1.22; v.rough = 0.04; v.label = "MINENSCHACHT"; v.dark = 0.0
		"reaktor":
			v.sxm = 1.12; v.sym = 1.15; v.rough = 0.03; v.label = "REAKTORSCHACHT"; v.dark = 0.0
		"wurmloch":
			v.sxm = 1.35; v.sym = 1.35; v.rough = 0.35; v.fq = 0.6; v.label = "WURMLOCH"; v.dark = 0.0
	tvar = v

## Wandfarbe der Variante: Farbton leicht verschoben, Wände abgedunkelt (Kristalle leuchten dagegen)
func tv_tint(c: Color) -> Color:
	if tvar.is_empty():
		return c
	var h := fposmod(c.h + float(tvar.hue), 1.0)
	var o := Color.from_hsv(h, c.s, c.v, c.a)
	# Adern bleiben hell, die Wand wird dunkel
	return o if c.a < 0.1 else o.darkened(float(tvar.dark))

# ---------- Leuchtkristalle (ARC-Höhlen) ----------
var _crys_hex: ArrayMesh
var _crys_mat: ShaderMaterial
func _crystal_hex() -> ArrayMesh:
	if _crys_hex != null:
		return _crys_hex
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var N := 6
	var pts := []
	for i in N:
		var a := i * TAU / N
		pts.append(Vector2(cos(a), sin(a)))
	for i in N:
		var p: Vector2 = pts[i] * 0.5
		var q: Vector2 = pts[(i + 1) % N] * 0.5
		var p2: Vector2 = pts[i] * 0.42
		var q2: Vector2 = pts[(i + 1) % N] * 0.42
		var A := Vector3(p.x, -0.15, p.y)
		var B := Vector3(q.x, -0.15, q.y)
		var C := Vector3(p2.x, 0.78, p2.y)
		var D := Vector3(q2.x, 0.78, q2.y)
		var T := Vector3(0, 1.0, 0)
		for v in [A, C, B, B, C, D, C, T, D]:
			st.add_vertex(v)
	st.generate_normals()
	_crys_hex = st.commit()
	return _crys_hex

func _crystal_mat() -> ShaderMaterial:
	if _crys_mat == null:
		_crys_mat = ShaderMaterial.new()
		_crys_mat.shader = load("res://crystal.gdshader")
		_crys_mat.set_shader_parameter("power", 1.15)
	return _crys_mat

## Kristall-Spitze muss außerhalb der Flugbox bleiben
func _outside_box(p: Vector2) -> bool:
	return pow(absf(p.x) / (BX + 3.0), 4) + pow(absf(p.y) / (BY + 3.0), 4) > 1.0

func _crystal_clusters(s0: float, s1: float) -> void:
	var cc: Color = tvar.get("crys", Color(0.5, 0.9, 1.0))
	var den := float(tvar.get("cden", 1.0))
	var csz := float(tvar.get("csize", 1.0))
	var CH := 70.0
	var chunk_s := s0
	var tfs := []
	var cols := []
	var s := s0 + rng.randf_range(6.0, 16.0)
	var nl := 0
	while s < s1 - 6.0:
		var a := rng.randf_range(0.0, TAU)
		var tr: Transform3D = M.frame(s)
		var n := rng.randi_range(3, 9)
		var big := rng.randf_range(0.8, 1.5) * csz
		var cen := Vector3.ZERO
		for k in n:
			var ak := a + rng.randf_range(-0.16, 0.16)
			var sk := s + rng.randf_range(-3.0, 3.0)
			var w: Vector2 = inner_pt(ak, sk) * 1.05
			var inward := -w.normalized()
			var L := rng.randf_range(2.0, 7.5) * big * (1.4 if k == 0 else 1.0)
			var dir2 := inward.rotated(rng.randf_range(-0.6, 0.6))
			# kürzen, bis die Spitze außerhalb der Flugbox liegt
			for it in 6:
				if _outside_box(w + dir2 * L):
					break
				L *= 0.65
			if L < 1.0:
				continue
			var trk: Transform3D = M.frame(sk)
			var up := (trk.basis.x * dir2.x + trk.basis.y * dir2.y + trk.basis.z * rng.randf_range(-0.45, 0.45)).normalized()
			var side := up.cross(trk.basis.z).normalized()
			if side.length() < 0.1:
				side = trk.basis.x
			var fw := side.cross(up).normalized()
			var wid := L * rng.randf_range(0.16, 0.28)
			var b := Basis(side, up, fw).rotated(up, rng.randf_range(0, TAU)) * Basis.from_scale(Vector3(wid, L, wid))
			var pos := trk.origin + trk.basis.x * w.x + trk.basis.y * w.y
			tfs.append(Transform3D(b, pos))
			var ck := Color.from_hsv(fposmod(cc.h + rng.randf_range(-0.03, 0.03), 1.0), clampf(cc.s * rng.randf_range(0.8, 1.1), 0.0, 1.0), cc.v * rng.randf_range(0.75, 1.0))
			cols.append(ck)
			cen += pos + up * L * 0.5
		var cnt := float(maxi(1, n))
		cen /= cnt
		# Lichthof um den Cluster, ab und zu echtes Licht an der Wand
		var gl: Node3D = M.assets.glow(cc, rng.randf_range(7.0, 12.0) * big, 0.3)
		gl.global_transform = Transform3D(Basis(), cen)
		_add_static(gl, s + 12.0, s - 90.0)
		if nl % 4 == 0:
			var ol := OmniLight3D.new()
			ol.light_color = cc
			ol.light_energy = 1.4
			ol.omni_range = 26.0
			ol.global_transform = Transform3D(Basis(), cen)
			_add_static(ol, s + 12.0, s - 90.0)
		nl += 1
		var gap := rng.randf_range(9.0, 30.0) / den
		if rng.randf() < 0.25:
			gap *= 0.35   # manchmal dichte Gruppen, dann wieder Lücken
		s += gap
		if s - chunk_s > CH or s >= s1 - 6.0:
			_crys_flush(tfs, cols, chunk_s, s)
			tfs = []
			cols = []
			chunk_s = s
			await get_tree().process_frame
	if not tfs.is_empty():
		_crys_flush(tfs, cols, chunk_s, s)

func _crys_flush(tfs: Array, cols: Array, sa: float, sb: float) -> void:
	if tfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _crystal_hex()
	mm.instance_count = tfs.size()
	for i in tfs.size():
		mm.set_instance_transform(i, tfs[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _crystal_mat()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_static(mmi, sb + 15.0, sa - 90.0)

# ---------- Wurmloch ----------
func _wormhole_tube(s0: float, ln: float) -> void:
	var wn := str(HW.name)
	var c1 := Color(0.25, 0.45, 1.0)
	var c2 := Color(0.75, 0.3, 1.0)
	match wn:
		"GEWITTERNEBEL":
			c1 = Color(0.3, 0.7, 1.0); c2 = Color(0.85, 0.95, 1.0)
		"KRISTALLNEBEL":
			c1 = Color(0.8, 0.3, 1.0); c2 = Color(1.0, 0.55, 0.9)
		"EREIGNISHORIZONT":
			c1 = Color(0.55, 0.15, 1.0); c2 = Color(1.0, 0.45, 0.2)
	c1 = Color.from_hsv(fposmod(c1.h + rng.randf_range(-0.04, 0.04), 1.0), c1.s, c1.v)
	var m := ShaderMaterial.new()
	m.shader = load("res://wormhole.gdshader")
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("swirl", rng.randf_range(2.0, 5.0) * (-1.0 if rng.randf() < 0.5 else 1.0))
	m.set_shader_parameter("speed", rng.randf_range(0.4, 0.9))
	var SEG := 40
	var NR := maxi(2, roundi(ln / 3.0))
	var r0 := 0
	while r0 < NR:
		var r1 := mini(NR, r0 + 10)
		for layer in 2:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var sc := 1.0 if layer == 0 else 1.25
			for r in range(r0, r1):
				var sa := s0 + ln * r / NR
				var sb := s0 + ln * (r + 1) / NR
				for k in SEG:
					var aa := k * TAU / SEG
					var ab := (k + 1) * TAU / SEG
					var q := []
					for e in [[aa, sa, float(k) / SEG], [ab, sa, float(k + 1) / SEG], [aa, sb, float(k) / SEG], [ab, sb, float(k + 1) / SEG]]:
						var p: Vector2 = inner_pt(e[0], e[1]) * sc
						var fade := clampf(minf(e[1] - s0, s0 + ln - e[1]) / 25.0, 0.0, 1.0)
						q.append([_w(e[1], p.x, p.y), Vector2(e[2], e[1] / 20.0 + layer * 0.37), fade * (1.0 if layer == 0 else 0.6)])
					for j in [0, 2, 1, 1, 2, 3]:
						st.set_color(Color(1, 1, 1, q[j][2]))
						st.set_uv(q[j][1])
						st.add_vertex(q[j][0])
			var mi := _mesh_node(st.commit(), m)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add_static(mi, s0 + ln * r1 / NR + 20.0, s0 + ln * r0 / NR - 120.0)
		r0 = r1
		await get_tree().process_frame
	# Einflugring und treibende Lichtfunken
	for se in [s0, s0 + ln]:
		var tr: Transform3D = M.frame(se)
		for k in 18:
			var a := k * TAU / 18
			var p: Vector2 = inner_pt(a, se) * 1.05
			var g: Node3D = M.assets.glow(c1.lerp(c2, float(k % 3) / 3.0), rng.randf_range(4.0, 7.0), 0.55)
			g.global_transform = Transform3D(Basis(), tr.origin + tr.basis.x * p.x + tr.basis.y * p.y)
			_add_static(g, se + 20.0, se - 300.0)
	var s := s0 + 8.0
	while s < s0 + ln:
		var a := rng.randf_range(0, TAU)
		var p: Vector2 = inner_pt(a, s) * rng.randf_range(0.82, 1.0)
		if _outside_box(p):
			var tr2: Transform3D = M.frame(s)
			var g2: Node3D = M.assets.glow(c2 if rng.randf() < 0.4 else c1, rng.randf_range(1.2, 3.0), 0.8)
			g2.global_transform = Transform3D(Basis(), tr2.origin + tr2.basis.x * p.x + tr2.basis.y * p.y)
			_add_static(g2, s + 10.0, s - 120.0)
		s += rng.randf_range(2.5, 6.0)

# ---------- Metall-/Reaktorschacht ----------
var _metal_in: StandardMaterial3D
func _metal_mat_in() -> StandardMaterial3D:
	if _metal_in == null:
		_metal_in = StandardMaterial3D.new()
		_metal_in.vertex_color_use_as_albedo = true
		_metal_in.metallic = 0.55
		_metal_in.roughness = 0.42
		_metal_in.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_metal_in.specular_mode = BaseMaterial3D.SPECULAR_TOON
		_metal_in.cull_mode = BaseMaterial3D.CULL_BACK
		_metal_in.albedo_texture = M.assets.tex("T_rust_map")
		_metal_in.uv1_triplanar = true
		_metal_in.uv1_world_triplanar = true
		_metal_in.uv1_scale = Vector3.ONE * 0.12
		_metal_in.emission_enabled = true
		_metal_in.emission_energy_multiplier = 1.0
		_metal_in.vertex_color_is_srgb = true
	return _metal_in

func metal_col_fn(reactor: bool) -> Callable:
	return func(x: float, y: float, s: float) -> Color:
		var a := atan2(y, x)
		var u := fposmod(a / TAU * 16.0, 1.0)
		var v := fposmod(s / 7.0, 1.0)
		var c := Color(0.36, 0.37, 0.4) if not reactor else Color(0.32, 0.12, 0.09)
		if u < 0.06 or v < 0.07:
			c = c.darkened(0.55)          # Paneelfugen
		elif fposmod(floor(a / TAU * 16.0) + floor(s / 7.0), 3.0) < 1.0:
			c = c.lightened(0.12)
		if reactor and absf(sin(a * 4.0)) > 0.96:
			c = Color(1.0, 0.25, 0.08) * 1.3  # glühende Längsstreifen
		return c

func _tech_tunnel_extras(s0: float, ln: float, kind: String) -> void:
	var reactor := kind == "reaktor"
	if kind == "wurmloch":
		return
	var rib_c := Color(0.85, 0.42, 0.14) if not reactor else Color(0.42, 0.12, 0.07)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = rib_c
	rm.metallic = 0.5
	rm.roughness = 0.45
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	rm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	rm.specular_mode = BaseMaterial3D.SPECULAR_TOON
	rm.albedo_texture = M.assets.tex("T_rust_map")
	rm.uv1_triplanar = true
	rm.uv1_world_triplanar = true
	rm.uv1_scale = Vector3.ONE * 0.2
	if reactor:
		rm.emission_enabled = true
		rm.emission = Color(1.0, 0.25, 0.05)
		rm.emission_energy_multiplier = 0.35
	var lc := Color(0.4, 0.9, 1.0) if not reactor else Color(1.0, 0.35, 0.1)
	var lm := _unshaded(lc * 1.6, 1.0, false)
	var s := s0 + rng.randf_range(4.0, 9.0)
	var spacing := rng.randf_range(8.0, 14.0) if not reactor else rng.randf_range(9.0, 14.0)
	var SEG := 32
	while s < s0 + ln - 4.0:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		var lst := SurfaceTool.new()
		lst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sa := s
		var cnt := 0
		while s < s0 + ln - 4.0 and cnt < 6:
			# Spant: Ring nach innen versetzt, dicker an den Ecken
			var th := rng.randf_range(0.8, 1.6)
			var dep := rng.randf_range(0.88, 0.93)
			for k in SEG:
				var a0 := k * TAU / SEG
				var a1 := (k + 1) * TAU / SEG
				var o0: Vector2 = inner_pt(a0, s) * 1.01
				var o1: Vector2 = inner_pt(a1, s) * 1.01
				var i0 := o0 * dep
				var i1 := o1 * dep
				for z in [[s - th, s + th]]:
					var A := _w(z[0], o0.x, o0.y); var B := _w(z[0], o1.x, o1.y)
					var C := _w(z[0], i0.x, i0.y); var D := _w(z[0], i1.x, i1.y)
					var A2 := _w(z[1], o0.x, o0.y); var B2 := _w(z[1], o1.x, o1.y)
					var C2 := _w(z[1], i0.x, i0.y); var D2 := _w(z[1], i1.x, i1.y)
					for v in [C, D, C2, D, D2, C2, A, C, A2, C, C2, A2, D, B, D2, B, B2, D2]:
						st.add_vertex(v)
			# Lichtleisten zwischen den Spanten (4 Linien)
			for la in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
				var p: Vector2 = inner_pt(la, s + spacing * 0.5) * 0.985
				var tr: Transform3D = M.frame(s + spacing * 0.5)
				var cen := tr.origin + tr.basis.x * p.x + tr.basis.y * p.y
				var hl := spacing * 0.35
				var wx := (tr.basis.x * -sin(la) + tr.basis.y * cos(la)) * 0.35
				var a := cen - tr.basis.z * hl
				var b := cen + tr.basis.z * hl
				for v in [a - wx, a + wx, b - wx, a + wx, b + wx, b - wx]:
					lst.add_vertex(v)
			cnt += 1
			s += spacing * rng.randf_range(0.8, 1.25)
		st.generate_normals()
		var mi := _mesh_node(st.commit(), rm)
		_add_static(mi, s + 20.0, sa - 90.0)
		_add_static(_mesh_node(lst.commit(), lm), s + 20.0, sa - 90.0)
		await get_tree().process_frame
	# Querstreben als Hindernisse (oben oder unten, Lücke bleibt frei)
	var sb := s0 + rng.randf_range(40.0, 70.0)
	while sb < s0 + ln - 30.0:
		var top := rng.randf() < 0.5
		var yy := (1.0 if top else -1.0) * rng.randf_range(BY * 0.35, BY * 0.7)
		var hy := rng.randf_range(1.2, 2.0)
		var w := (BX + 7.0) * 1.2
		M.game.add_obst(sb, 0.0, yy, w, hy, 1.4)
		var bm := BoxMesh.new()
		bm.size = Vector3(w * 2.0, hy * 2.0, 2.8)
		var bmi := _mesh_node(bm, rm)
		var tr3: Transform3D = M.frame(sb)
		bmi.global_transform = Transform3D(tr3.basis, tr3.origin + tr3.basis.y * yy)
		_add_static(bmi, sb + 10.0, sb - 90.0)
		var warn: Node3D = M.assets.glow(lc, 3.0, 0.9)
		warn.global_transform = Transform3D(Basis(), tr3.origin + tr3.basis.y * (yy + (-hy if top else hy)))
		_add_static(warn, sb + 10.0, sb - 90.0)
		sb += rng.randf_range(45.0, 80.0)

func tunnel_mat(key: String) -> ShaderMaterial:
	if tun_mats.has(key):
		return tun_mats[key]
	var st: Dictionary = TUN[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://tunnel.gdshader")
	m.set_shader_parameter("glow", float(st.glow) * (0.55 if key == "lava" else 1.4))
	m.set_shader_parameter("rough", 0.22 if st.get("gloss", false) else 0.8)
	m.set_shader_parameter("metal", 0.3 if st.get("gloss", false) else 0.0)
	m.set_shader_parameter("detail", M.assets.tex("T_rock_map"))
	# Material je Welt: Glanz, Relief, Adern, Fresnel, Boden – nicht nur Farbe
	var pr := tun_preset(key)
	for k in pr.keys():
		if k == "tex":
			m.set_shader_parameter("detail", M.assets.tex(str(pr.tex)))
		else:
			m.set_shader_parameter(k, pr[k])
	tun_mats[key] = m
	return m

func tun_preset(key: String) -> Dictionary:
	var wn := str(HW.name)
	if key == "ice" or wn == "GEFRORENER OZEAN NIFL":
		# glasiges Eis: spiegelnd, Klarlack, blaue Tiefe im Fresnel, feine Risse, Reif-Glitzern
		return {"tex": "T_light_map", "dmix": 0.25, "rough": 0.06, "spec": 1.0, "metal": 0.05, "coat": 1.0, "nstr": 0.6,
			"rim_col": Color(0.45, 0.75, 1.0), "rim_str": 0.9, "facet": 0.12, "vein_glow": 0.5, "vein_col": Color(0.85, 0.95, 1.0), "vein_tint": 1.0, "tri": 0.05}
	if key == "lava" or wn == "LAVAPLANET SURTR":
		# rauer Basalt, pulsierende Lavaadern, Boden teils flüssige Glut
		return {"tex": "T_dark_map", "dmix": 0.6, "rough": 0.95, "spec": 0.2, "nstr": 2.0, "glow": 0.04,
			"vein_glow": 3.0, "vein_col": Color(1.0, 0.45, 0.08), "vein_tint": 1.0, "pulse": 1.0, "floor_glow": 1.4, "floor_col": Color(1.0, 0.35, 0.05)}
	match wn:
		"OZEANWELT THALASSA":
			return {"tex": "T_teal_map", "rough": 0.22, "wet": 1.0, "coat": 0.6, "spec": 0.8, "nstr": 1.2,
				"vein_glow": 1.2, "vein_col": Color(0.3, 1.0, 0.9), "vein_tint": 0.6, "pulse": 0.4, "rim_col": Color(0.1, 0.6, 0.6), "rim_str": 0.25}
		"WÜSTENPLANET ARRAKON":
			return {"tex": "T_orange_map", "dmix": 0.6, "rough": 1.0, "spec": 0.1, "nstr": 1.5, "sand": 1.0, "sand_col": Color(0.86, 0.7, 0.48)}
		"PILZWALD MYKOS":
			return {"tex": "T_purple_map", "rough": 0.35, "coat": 0.3, "spec": 0.6, "nstr": 0.8, "wobble": 0.08,
				"vein_glow": 1.5, "vein_col": Color(0.4, 1.0, 0.8), "vein_tint": 0.7, "pulse": 0.6, "rim_col": Color(0.5, 0.2, 0.7), "rim_str": 0.3}
		"KRISTALLNEBEL":
			return {"tex": "T_hex_map", "dmix": 0.35, "rough": 0.1, "metal": 0.2, "spec": 1.0, "facet": 0.18, "nstr": 0.5,
				"vein_glow": 1.2, "rim_col": Color(0.7, 0.35, 1.0), "rim_str": 0.35}
		"SMARAGDGÜRTEL":
			return {"tex": "T_hex_map", "dmix": 0.35, "rough": 0.1, "metal": 0.2, "spec": 1.0, "facet": 0.16, "nstr": 0.5,
				"vein_glow": 1.2, "rim_col": Color(0.25, 1.0, 0.45), "rim_str": 0.3}
		"GEWITTERNEBEL":
			return {"tex": "T_dark_map", "rough": 0.8, "nstr": 1.6, "vein_glow": 1.5, "vein_col": Color(0.55, 0.8, 1.0), "vein_tint": 1.0, "flicker": 1.0}
		"EREIGNISHORIZONT":
			return {"tex": "T_dark_map", "dmix": 0.4, "rough": 0.3, "metal": 0.4, "spec": 0.8, "rim_col": Color(0.6, 0.2, 1.0), "rim_str": 1.2,
				"wobble": 0.15, "vein_glow": 1.2, "vein_col": Color(0.7, 0.3, 1.0), "vein_tint": 1.0}
		"SONNENKORONA HELIOS":
			return {"tex": "T_rust_map", "metal": 0.5, "rough": 0.45, "glow": 0.25, "spec": 0.7, "nstr": 1.2,
				"vein_glow": 2.5, "vein_col": Color(1.0, 0.6, 0.15), "vein_tint": 1.0, "pulse": 0.8, "floor_glow": 0.8, "floor_col": Color(1.0, 0.55, 0.1), "rim_col": Color(1.0, 0.5, 0.1), "rim_str": 0.4}
		"ASTEROIDENGÜRTEL KEPLER":
			# Fels mit Kratern und metallischen Einschlüssen
			return {"tex": "T_rock_map", "rough": 0.85, "nstr": 1.8, "metal": 0.1, "vein_metal": 1.0, "vein_glow": 0.15, "vein_col": Color(0.85, 0.85, 0.9), "vein_tint": 1.0}
	return {"nstr": 1.2}

## Material für Säulen im Tunnel: von allen Seiten sichtbar (die Röhre selbst nur von innen)
func tunnel_mat2(key: String) -> ShaderMaterial:
	if tun_mats.has(key + "_2"):
		return tun_mats[key + "_2"]
	var m: ShaderMaterial = tunnel_mat(key).duplicate()
	m.shader = load("res://tunnel2.gdshader")
	tun_mats[key + "_2"] = m
	return m

func tunnel_r(a: float, s: float) -> float:
	var ca := cos(a)
	var sa := sin(a)
	var r := vnoise(ca * 3.0 + 11.0, sa * 3.0, s * 0.07)
	return 1.0 + (vnoise(ca * 1.6 + 5.0, sa * 1.6, s * 0.035) - 0.5) * 0.62 + (vnoise(ca * 5.0, sa * 5.0 + 3.0, s * 0.12) - 0.5) * 0.38 + (vnoise(ca * 10.0, sa * 10.0 + 7.0, s * 0.3) - 0.5) * 0.16 + ((r - 0.62) * -1.1 if r > 0.62 else 0.0)

func inner_pt(a: float, s: float) -> Vector2:
	var v := tvar
	var rough: float = float(tprof.get("rough", 1.0)) * float(v.get("rough", 1.0))
	var a2 := a + float(v.get("twist", 0.0)) * (s - float(v.get("s0", 0.0)))
	var sn := s * float(v.get("fq", 1.0)) + float(v.get("soff", 0.0))
	var rr := maxf(0.84, 1.0 + (tunnel_r(a2, sn) - 1.0) * rough)
	return Vector2(cos(a) * (BX + 7.0) * rr * float(tprof.get("sx", 1.0)) * float(v.get("sxm", 1.0)), sin(a) * (BY + 6.0) * rr * float(tprof.get("sy", 1.0)) * float(v.get("sym", 1.0))) * tv_cham(s)

## Kammer-/Hallenfaktor der aktuellen Tunnelvariante (nur Aufweitung, nie enger)
func tv_cham(s: float) -> float:
	var cham := float(tvar.get("cham", 0.0))
	if cham <= 0.0:
		return 1.0
	var u := clampf((s - float(tvar.s0)) / maxf(1.0, float(tvar.ln)), 0.0, 1.0)
	var w := sin(u * PI * float(tvar.chn) + float(tvar.cph))
	return 1.0 + cham * w * w * sin(u * PI)

func col_in_fn(key: String) -> Callable:
	var st: Dictionary = TUN[key]
	var c1 := col(st.c1)
	var c2 := col(st.c2)
	var c3 := col(st.c3)
	var veins: bool = st.get("veins", false)
	return func(x: float, y: float, s: float) -> Color:
		var a := atan2(y / (BY + 6.0), x / (BX + 7.0))
		var a2 := a + float(tvar.get("twist", 0.0)) * (s - float(tvar.get("s0", 0.0)))
		var rr := maxf(0.84, tunnel_r(a2, s * float(tvar.get("fq", 1.0)) + float(tvar.get("soff", 0.0))))
		var t := clampf((rr - 0.84) / 0.7, 0.0, 1.0)
		var n := vnoise(cos(a) * 7.0, sin(a) * 7.0, s * 0.2)
		var c := c1.lerp(c2, clampf(t * 0.8 + (n - 0.5) * 0.4, 0.0, 1.0))
		if st.get("bands", false):
			c = c.lerp(c3, 0.5 * (0.5 + 0.5 * sin(y * 0.9 + n * 2.0)))
		if veins and vnoise(cos(a) * 4.0 + 9.0, sin(a) * 4.0, s * 0.07) > 0.66:
			c = c3
			c.a = 0.0
		elif not veins and n > 0.8:
			c = c.lerp(c3, 0.7)
			c.a = 0.4
		return tv_tint(c)

func spawn_tunnel_body(s0: float, ln: float, key: String) -> void:
	var sd := rng.randf_range(0, 999)
	var ci := col_in_fn(key)
	var inner := func(a: float, s: float) -> Vector2: return inner_pt(a, s)
	var vk := str(tvar.get("kind", ""))
	if sf != null:
		await spawn_tunnel_mountain(s0, ln, key, ci, sd)
	elif vk == "wurmloch":
		await _wormhole_tube(s0, ln)
	else:
		var st: Dictionary = TUN[key]
		var rk: Array = HW.get("rock", [st.c1, st.c2])
		var c1 := col(rk[0])
		var c2 := col(rk[1]).darkened(0.35)
		var c3 := col(st.c3)
		# jede Welt hat ihren eigenen Tunnel-Asteroiden
		var wn := str(HW.name)
		var sty := {"R": Vector2(55, 72), "fl": 0.84, "sx": 1.0, "amp": 0.26, "fine": 0.08, "cr": 0.0, "crack": Color(0, 0, 0, 0), "spikes": "", "fq": 2.0}
		match wn:
			"ASTEROIDENGÜRTEL KEPLER":
				sty.cr = 1.0
			"KRISTALLNEBEL":
				sty = {"R": Vector2(60, 78), "fl": 0.68, "sx": 1.15, "amp": 0.18, "fine": 0.14, "cr": 0.0, "crack": Color(0.75, 0.5, 1.0, 1), "spikes": "crys", "fq": 1.5}
			"SMARAGDGÜRTEL":
				sty = {"R": Vector2(52, 66), "fl": 0.9, "sx": 0.95, "amp": 0.3, "fine": 0.1, "cr": 0.4, "crack": Color(0.3, 1.0, 0.55, 1), "spikes": "emer", "fq": 2.5}
			"GEWITTERNEBEL":
				sty = {"R": Vector2(58, 74), "fl": 0.8, "sx": 1.05, "amp": 0.42, "fine": 0.16, "cr": 0.0, "crack": Color(0.55, 0.8, 1.0, 1), "spikes": "rods", "fq": 3.2}
			"EREIGNISHORIZONT":
				sty = {"R": Vector2(50, 62), "fl": 0.6, "sx": 1.5, "amp": 0.2, "fine": 0.05, "cr": 0.0, "crack": Color(0.7, 0.35, 1.0, 1), "spikes": "void", "fq": 1.2}
			"SONNENKORONA HELIOS":
				sty = {"R": Vector2(56, 70), "fl": 0.92, "sx": 1.0, "amp": 0.22, "fine": 0.12, "cr": 0.0, "crack": Color(1.0, 0.6, 0.15, 1), "spikes": "glow", "fq": 2.0}
		var R0 := rng.randf_range(sty.R.x, sty.R.y)
		var outer := func(a: float, s: float) -> Vector2:
			var ca := cos(a)
			var sa := sin(a)
			var e := minf(1.0, minf(s - s0, s0 + ln - s) / 34.0)
			var tap := 0.55 + 0.45 * sin(maxf(0.0, e) * PI / 2.0)
			var fq: float = sty.fq
			# organisch ausgewaschen: weiche Großform + Rinnen (domain-warp), keine harten Facetten
			var wx := N2(ca * 1.3, sa * 1.3, s * 0.015, 1.0, sd + 50.0) * 1.2
			var groove := absf(N2(ca * 2.4 + wx, sa * 2.4 - wx, s * 0.03, 1.0, sd + 60.0))
			var R := R0 * tap * (1.0 + N2(ca * fq, sa * fq, s * 0.02, 1.0, sd) * float(sty.amp) + N2(ca * 6.0, sa * 6.0, s * 0.06, 1.0, sd + 4.0) * float(sty.fine) - (1.0 - smoothstep(0.0, 0.18, groove)) * 0.09) * (0.85 + 0.15 * sin(clampf((s - s0) / ln, 0.0, 1.0) * PI))
			var ip: Vector2 = inner_pt(a, s)
			var o := Vector2(ca * R * float(sty.sx), sa * R * float(sty.fl))
			if o.length() < ip.length() + 6.0:
				o = o.normalized() * (ip.length() + 6.0)
			return o
		var crack: Color = sty.crack
		var craters: float = sty.cr
		var co := func(x: float, y: float, s: float) -> Color:
			var n := N2(x, y, s, 0.05, sd + 9.0) * 0.5 + 0.5
			var c := c2.lerp(c1, clampf(n * 1.4, 0.0, 1.0))
			# tiefe dunkle Spalten wie bei den ARC-Asteroiden
			var sp := absf(N2(x, y, s, 0.035, sd + 61.0))
			if sp < 0.06:
				c = c.darkened(0.75 * (1.0 - sp / 0.06))
			if n > 0.78:
				c = c.lerp(c3, 0.35)
			if craters > 0.0:
				var cn := N2(x, y, s, 0.09, sd + 31.0)
				if cn > 0.45:
					c = c.darkened(0.45 * craters)
				elif cn > 0.38:
					c = c.lightened(0.2 * craters)
			if crack.a > 0.0:
				var v := absf(N2(x, y, s, 0.04, sd + 41.0))
				if v < 0.05:
					c = crack * 1.4
			return c
		var bo := {"s0": s0, "len": ln, "inner": inner, "outer": outer, "col_in": ci, "col_out": co, "mat": _bore_mat(), "mat_in": tunnel_mat(key), "sd": sd, "lip": 4.0,
			"flat_in": key in ["crystal", "emerald", "ice"]}
		if vk == "ringtunnel" or vk == "reaktor":
			bo.mat_in = _metal_mat_in()
			bo.col_in = metal_col_fn(vk == "reaktor")
			bo.flat_in = true
		elif vk == "loecher":
			var hsd := sd + 77.0
			bo.hole = func(a: float, s: float) -> bool:
				return sin(a) > -0.35 and N2(cos(a) * 2.2, sin(a) * 2.2, s * 0.035, 1.0, hsd) > 0.38 and minf(s - s0, s0 + ln - s) > 20.0
		await bore_body(bo)
		_asteroid_spikes(str(sty.spikes), s0, ln, outer, crack)

var crys_mesh: CylinderMesh
func _crystal_mesh() -> CylinderMesh:
	if crys_mesh == null:
		crys_mesh = CylinderMesh.new()
		crys_mesh.top_radius = 0.0
		crys_mesh.bottom_radius = 0.5
		crys_mesh.height = 1.0
		crys_mesh.radial_segments = 5
		crys_mesh.rings = 1
	return crys_mesh

func _place_wall(g: Node3D, s: float, x: float, y: float, a: float) -> void:
	var tr: Transform3D = M.frame(s)
	var b := Basis.from_euler(Vector3(0, 0, a - PI / 2.0 + PI))
	g.transform = Transform3D(tr.basis * b, tr.origin + tr.basis.x * x + tr.basis.y * y)

func spawn_tunnel(s0: float, ln: float) -> void:
	var key := tunnel_key()
	var st: Dictionary = TUN[key]
	_pick_tvar(s0, ln)
	var vk := str(tvar.kind)
	await spawn_tunnel_body(s0, ln, key)
	var s1 := s0 + ln
	if vk in ["wurmloch", "ringtunnel", "reaktor"]:
		await _tech_tunnel_extras(s0, ln, vk)
		return
	await _crystal_clusters(s0, s1)
	if ln > 220.0 and rng.randf() < 0.45 and M.game != null and M.game.has_method("spawn_fork"):
		var fs := s0 + ln * 0.35
		M.game.later(maxf(0.1, (fs - M.s - 260.0) / maxf(10.0, M.speed)), func():
			if M.game.state == "play" and M.game.boss == null:
				M.game.spawn_fork(fs))
	# Leuchtpilze (Pilzwald) – manche schießen Sporen
	if str(HW.get("gmat", "")) == "fungus":
		var s := s0 + 10.0
		while s < s1 - 6.0:
			var a := rng.randf_range(0, TAU)
			var rr := 0.96
			var g := Node3D.new()
			var n := 2 + rng.randi() % 4
			for k in n:
				var h := rng.randf_range(0.6, 1.7)
				var w := h * 0.15
				var ox := rng.randf_range(-1.5, 1.5)
				var oz := rng.randf_range(-1.5, 1.5)
				var cy := CylinderMesh.new()
				cy.top_radius = w * 0.5
				cy.bottom_radius = w * 0.5
				cy.height = h
				var stem := _mesh_node(cy, M.assets.mat("M2.fungus"))
				stem.position = Vector3(ox, h / 2.0, oz)
				g.add_child(stem)
				var sp := SphereMesh.new()
				sp.radius = 0.5
				sp.height = 1.0
				var cap := _mesh_node(sp, M.assets.mat("M.mushCap"))
				cap.scale = Vector3(w * 4.0, w * 1.5, w * 4.0)
				cap.position = Vector3(ox, h, oz)
				g.add_child(cap)
			if rng.randf() < 0.35:
				var gl: Node3D = M.assets.glow(Color.hex(0x60ffd0ff), rng.randf_range(3.5, 5.5), 0.22)
				gl.position.y = 3.0
				g.add_child(gl)
			var wp0 := inner_pt(a, s) * rr
			var x := wp0.x
			var y := wp0.y
			_place_wall(g, s, x, y, a)
			_add_static(g, s + 5.0, s - 5.0)
			if rng.randf() < 0.45:
				spore_guns.append({"s": s, "x": x * 0.92, "y": y * 0.92, "fired": false})
			s += rng.randf_range(9.0, 15.0)
	# Kristalle und Lichter an den Wänden
	var cmat: Material
	var deco := str(st.deco)
	var s2 := s0 + 10.0
	var nlight := 0
	while s2 < s1 - 6.0:
		var a := rng.randf_range(0, TAU)
		var wp := inner_pt(a, s2) * 0.97
		var x := wp.x
		var y := wp.y
		var g := Node3D.new()
		if deco in ["algae", "sand", "arcs", "void", "mush"]:
			_cave_deco(g, deco, st, a, nlight)
			nlight += 1
			_place_wall(g, s2, x, y, a)
			_add_static(g, s2 + 5.0, s2 - 5.0)
			s2 += rng.randf_range(12.0, 26.0) / float(tvar.get("deco_den", 1.0))
			continue
		if deco == "lava":
			# Lavahöhle: keine Kristalle, sondern glühende Risse und Lavatropfen
			var gl2: Node3D = M.assets.glow(Color(1.0, 0.4, 0.08), rng.randf_range(5, 9), 0.45)
			gl2.position.y = 1.0
			g.add_child(gl2)
			if nlight % 3 == 0:
				var ol2 := OmniLight3D.new()
				ol2.light_color = Color(1.0, 0.45, 0.15)
				ol2.light_energy = 1.2
				ol2.omni_range = 22.0
				ol2.position.y = 3.0
				g.add_child(ol2)
			nlight += 1
			_place_wall(g, s2, x, y, a)
			_add_static(g, s2 + 5.0, s2 - 5.0)
			s2 += rng.randf_range(6.0, 11.0)
			continue
		if true:
			# Kristalle kommen jetzt als unregelmäßige Leuchtcluster (_crystal_clusters)
			s2 += rng.randf_range(14.0, 26.0)
			continue
		if deco == "ice":
			cmat = M.assets.mat("M2.ice")
		elif deco == "lava":
			cmat = M.assets.mat("M2.lava")
		elif key == "emerald":
			cmat = M.assets.mat("M2.crysG")
		else:
			cmat = M.assets.mat("M2.crysA" if rng.randf() < 0.5 else "M2.crysB")
		var n := 2 + rng.randi() % 4
		for k in n:
			var cm := _mesh_node(_crystal_mesh(), cmat)
			var h := rng.randf_range(2, 7)
			var v := Vector3(rng.randf_range(-0.5, 0.5), 1, rng.randf_range(-0.5, 0.5)).normalized()
			var side := v.cross(Vector3(0.3, 0.1, 0.9)).normalized()
			cm.basis = Basis(side, v, side.cross(v)).orthonormalized() * Basis.from_scale(Vector3(rng.randf_range(0.6, 1.4), h, rng.randf_range(0.6, 1.4)))
			cm.position = v * h * 0.4
			g.add_child(cm)
		if rng.randf() < 0.7:
			var gl: Node3D = M.assets.glow(col(st.light), rng.randf_range(5, 10), 0.6)
			gl.position.y = 2.0
			g.add_child(gl)
			if nlight % 3 == 0:
				var ol := OmniLight3D.new()
				ol.light_color = col(st.light)
				ol.light_energy = 1.0
				ol.omni_range = 24.0
				ol.position.y = 3.0
				g.add_child(ol)
			nlight += 1
		_place_wall(g, s2, x, y, a)
		_add_static(g, s2 + 5.0, s2 - 5.0)
		s2 += rng.randf_range(6.0, 11.0)
	# Tropfsteine und Felssäulen von Wand zu Wand
	var s3 := s0 + (35.0 if ln < 200.0 else 60.0)
	while s3 < s1 - 25.0:
		if vk == "spalt" or vk == "spirale":
			s3 += rng.randf_range(20.0, 40.0)
			continue
		if rng.randf() < (0.8 if vk == "dom" else 0.6):
			spawn_tpillar(s3, key)
		else:
			var top := rng.randf() < 0.5
			var xx := rng.randf_range(-BX * 0.6, BX * 0.6)
			var edge := BY + 6.0
			var tip := rng.randf_range(-BY * 0.15, BY * 0.45) if top else rng.randf_range(-BY * 0.45, BY * 0.15)
			var hy := absf(edge - (tip if top else -tip)) / 2.0
			M.game.add_obst(s3, xx, (edge + tip) / 2.0 if top else (-edge + tip) / 2.0, 2.2, hy, 2.2)
			var wy := (1.0 if top else -1.0) * (BY + 6.0) * 1.75
			var L := absf(wy - tip)
			var m := _mesh_node(spire_mesh(), M.assets.mat("M2.iceRock") if key == "ice" else tun_rock_mat(key))
			var tr: Transform3D = M.frame(s3)
			var b := Basis.from_euler(Vector3(PI if top else 0.0, rng.randf_range(0, 6), 0)) * Basis.from_scale(Vector3(rng.randf_range(3.4, 4.6), L, rng.randf_range(3.4, 4.6)))
			m.transform = Transform3D(tr.basis * b, tr.origin + tr.basis.x * xx + tr.basis.y * (wy + tip) / 2.0)
			_add_static(m, s3 + 10.0, s3 - 10.0)
		s3 += rng.randf_range(34.0, 58.0)

var tun_rock_mats := {}
func tun_rock_mat(key: String) -> StandardMaterial3D:
	if tun_rock_mats.has(key):
		return tun_rock_mats[key]
	var st: Dictionary = TUN[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col(st.c1).lerp(col(st.c2), 0.35)
	m.roughness = 0.22 if st.get("gloss", false) else 0.88
	m.metallic = 0.3 if st.get("gloss", false) else 0.0
	m.emission_enabled = true
	m.emission = col(st.c3) * float(st.glow) * 0.25
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.albedo_texture = M.assets.tex("T_rock_map")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.16
	m.next_pass = M.outline_mat
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.6
	tun_rock_mats[key] = m
	return m

var pillar_meshes := {}
func pillar_mesh(key: String) -> ArrayMesh:
	if not pillar_meshes.has(key):
		var st: Dictionary = TUN[key]
		var c1 := col(st.c1)
		var c2 := col(st.c2)
		var c3 := col(st.c3)
		var arr: Array = []
		for v in 4:
			var sd := rng.randf_range(0, 50)
			var bx := rng.randf_range(-0.14, 0.14)
			var bz := rng.randf_range(-0.14, 0.14)
			var ex := rng.randf_range(0.65, 1.35)
			var mid := rng.randf_range(-0.2, 0.2)
			var lumps: Array = []
			for k in 4:
				lumps.append([rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4), rng.randf_range(0.15, 0.4)])
			var stt := SurfaceTool.new()
			stt.begin(Mesh.PRIMITIVE_TRIANGLES)
			var NS := 12
			var NY := 26
			var P := func(i: int, j: int) -> Array:
				var a := i * TAU / NS
				var y := -0.5 + float(j) / NY
				var u := 2.0 * y
				# unregelmäßig: an der Engstelle verschoben, Querschnitt oval, Beulen und Kanten
				var uu := u - mid
				var taper := 0.38 + 0.62 * uu * uu
				var n := vnoise(cos(a) * 1.6 + sd, y * 5.0, sin(a) * 1.6) * 0.6 + vnoise(cos(a) * 4.0, y * 14.0 + sd, sin(a) * 4.0) * 0.3 + vnoise(cos(a) * 9.0, y * 30.0, sin(a) * 9.0 + sd) * 0.1
				var lump := 0.0
				for L in lumps:
					var da := absf(wrapf(a - float(L[0]), -PI, PI))
					lump += maxf(0.0, 1.0 - da / 0.9) * maxf(0.0, 1.0 - absf(y - float(L[1])) / 0.25) * float(L[2])
				var rr := taper * (0.55 + 0.95 * n) + lump
				var bend := 1.0 - u * u
				var c := c2.lerp(c1, clampf(n * 1.7 + 0.1, 0.0, 1.0))
				if n > 0.78:
					c = c.lerp(c3, 0.55)
				return [Vector3(cos(a) * rr * ex + bx * bend * 4.0, y, sin(a) * rr / ex + bz * bend * 4.0), c]
			for j in NY:
				for i in NS:
					var A: Array = P.call(i, j)
					var B2: Array = P.call(i + 1, j)
					var C: Array = P.call(i, j + 1)
					var D: Array = P.call(i + 1, j + 1)
					for q in [A, B2, C, B2, D, C]:
						stt.set_color(q[1])
						stt.add_vertex(q[0])
			stt.generate_normals()
			arr.append(stt.commit())
		pillar_meshes[key] = arr
	var lst: Array = pillar_meshes[key]
	return lst[rng.randi() % lst.size()]

func spawn_tpillar(s: float, key: String) -> void:
	var ex := (BX + 7.0) * 1.5
	var ey := (BY + 6.0) * 1.5
	var ang := rng.randf_range(0, PI)
	var ux := cos(ang)
	var uy := sin(ang)
	var nx := -uy
	var ny := ux
	var d := rng.randf_range(-0.38, 0.38) * minf(BX, BY)
	var px := nx * d
	var py := ny * d
	var A := ux * ux / (ex * ex) + uy * uy / (ey * ey)
	var Bq := 2.0 * (px * ux / (ex * ex) + py * uy / (ey * ey))
	var C := px * px / (ex * ex) + py * py / (ey * ey) - 1.0
	var D := sqrt(maxf(0.0, Bq * Bq - 4.0 * A * C))
	var t1 := (-Bq - D) / (2.0 * A)
	var t2 := (-Bq + D) / (2.0 * A)
	var L := t2 - t1
	var tm := (t1 + t2) / 2.0
	var cx := px + ux * tm
	var cy := py + uy * tm
	var r_end := rng.randf_range(3.6, 5.0)
	var m := _mesh_node(pillar_mesh(key), tunnel_mat2(key))
	var tr: Transform3D = M.frame(s)
	var b := Basis.from_euler(Vector3(0, 0, ang - PI / 2.0)) * Basis.from_scale(Vector3(r_end, L, r_end * rng.randf_range(0.8, 1.15)))
	m.transform = Transform3D(tr.basis * b, tr.origin + tr.basis.x * cx + tr.basis.y * cy)
	_add_static(m, s + 10.0, s - 10.0)
	tpillars.append({"s": s, "ux": ux, "uy": uy, "nx": nx, "ny": ny, "cx": cx, "cy": cy, "L": L, "r": r_end, "done": false})

func update_tunnel_hazards() -> void:
	var g = M.game
	for i in range(tpillars.size() - 1, -1, -1):
		var p: Dictionary = tpillars[i]
		if M.s - p.s > 40.0:
			tpillars.remove_at(i)
			continue
		if not p.done and absf(M.s - p.s) < 1.5 and g != null and g.state == "play":
			var x: float = M.ship_x - p.cx
			var y: float = M.ship_y - p.cy
			var u := clampf((x * p.ux + y * p.uy) / (p.L / 2.0), -1.0, 1.0)
			var off := absf(x * p.nx + y * p.ny)
			var r: float = p.r * (0.48 + 0.52 * u * u) * 0.9 + 0.9
			if off < r:
				p.done = true
				g.damage_player(26.0, true)
				g.trauma = 0.9
	for i in range(spore_guns.size() - 1, -1, -1):
		var sg: Dictionary = spore_guns[i]
		var z: float = M.s - sg.s
		if z > 10.0:
			spore_guns.remove_at(i)
			continue
		if not sg.fired and z > -95.0 and z < -55.0 and g != null and g.state == "play":
			sg.fired = true
			if rng.randf() < 0.75:
				_fire_spore(sg, z)

func _fire_spore(sg: Dictionary, z: float) -> void:
	var g = M.game
	var n := Node3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.1
	sp.height = 2.2
	n.add_child(_mesh_node(sp, _unshaded(Color.hex(0x9fffd0ff) * 1.3)))
	n.add_child(M.assets.glow(Color.hex(0x50ffb0ff), 4.5, 0.7))
	var e: Dictionary = g.add_enemy("thrown", n, {"hp": 1.0, "maxhp": 1.0, "radius": 1.3, "score": 40, "collide": 16.0, "env": true})
	e.x = sg.x
	e.y = sg.y
	e.z = z
	var tx: float = M.ship_x * 0.5 + rng.randf_range(-4, 4)
	var ty: float = M.ship_y * 0.5 + rng.randf_range(-3, 3)
	var d := Vector2(tx - sg.x, ty - sg.y).normalized()
	var v := rng.randf_range(16, 22)
	e.vx = d.x * v
	e.vy = d.y * v
	e.vz = M.speed
	e.spin = Vector3(2, 3, 0)

# ---------------- sichtbare Quellen für Welt-Ereignisse ----------------
## Eisüberhang quer über der Bahn, von dem die Eiszapfen abbrechen
func spawn_ice_ledge(s: float) -> void:
	var g := Node3D.new()
	var y := BY + 26.0
	var bar := _mesh_node(spire_mesh(), M.assets.mat("M2.iceRock"))
	bar.basis = Basis.from_euler(Vector3(0, 0, PI / 2.0)) * Basis.from_scale(Vector3(7.0, (BX + 40.0) * 2.0, 6.0))
	bar.position = Vector3(0, y + 2.0, 0)
	g.add_child(bar)
	for sd in [-1.0, 1.0]:
		var leg := _mesh_node(spire_mesh(), M.assets.mat("M2.iceRock"))
		leg.basis = Basis.from_scale(Vector3(9.0, y + BY + 14.0, 8.0))
		leg.position = Vector3(sd * (BX + 26.0), (y - BY - 8.0) / 2.0 - 4.0, 0)
		g.add_child(leg)
	for i in 9:
		var ic := _mesh_node(_crystal_mesh(), M.assets.mat("M2.ice"))
		var h := rng.randf_range(3.0, 7.0)
		ic.basis = Basis.from_euler(Vector3(PI, 0, 0)) * Basis.from_scale(Vector3(1.6, h, 1.6))
		ic.position = Vector3(rng.randf_range(-BX, BX), y - h * 0.5, rng.randf_range(-2, 2))
		g.add_child(ic)
	g.transform = M.frame(s)
	_add_static(g, s + 20.0, s - 20.0)

## glühender Lavaschlot im Boden, aus dem die Lavabrocken schießen
func spawn_lava_vent(s: float, x: float) -> float:
	var gy := ground_y(x, s)
	var g := Node3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 2.6
	cone.bottom_radius = 6.5
	cone.height = 4.0
	var cm := _mesh_node(cone, M.assets.mat("M.rock2"))
	cm.position.y = 1.0
	g.add_child(cm)
	var mouth := CylinderMesh.new()
	mouth.top_radius = 2.3
	mouth.bottom_radius = 2.3
	mouth.height = 0.3
	var mm := _mesh_node(mouth, _unshaded(Color(1.0, 0.45, 0.1) * 1.6))
	mm.position.y = 3.05
	g.add_child(mm)
	var gl: Node3D = M.assets.glow(Color.hex(0xff6010ff), 12.0, 0.8)
	gl.position.y = 4.0
	g.add_child(gl)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.45, 0.15)
	ol.light_energy = 2.0
	ol.omni_range = 30.0
	ol.position.y = 6.0
	g.add_child(ol)
	var tr: Transform3D = M.frame(s)
	g.transform = Transform3D(tr.basis, tr.origin + tr.basis.x * x + tr.basis.y * gy)
	_add_static(g, s + 20.0, s - 20.0)
	return gy + 3.0

# ---------------- Panorama am Horizont (rebuildPano) ----------------
var pano: Node3D
func hsh(i: float) -> float:
	var x := sin(i * 127.1) * 43758.5
	return x - floorf(x)

func mountain_mesh(rad: float, hgt: float, seed: float, pal: Dictionary, fog_c: Color, fogk: float) -> ArrayMesh:
	var rings := 14
	var segs := 24
	var grid: Array = []
	for r in rings + 1:
		var t := float(r) / rings
		var row: Array = []
		for k in segs:
			var a := float(k) / segs * TAU
			var ridge := 1.0 + 0.32 * N2(cos(a) * 60.0 * 0.012, sin(a) * 60.0 * 0.012, 0, 1, seed)
			var radius := rad * pow(t, 0.92) * ridge
			var bx := cos(a) * radius
			var bz := sin(a) * radius
			var y := hgt * pow(1.0 - t, 1.25)
			y += N2(bx, y, bz, 0.012, seed) * hgt * 0.14 * (1.0 - t * 0.5)
			y += N2(bx, y, bz, 0.06, seed + 13.0) * hgt * 0.025
			var x := bx + N2(bz, y, 0, 0.012, seed) * rad * 0.05 * t
			var z := bz + N2(y, bx, 0, 0.012, seed + 3.0) * rad * 0.05 * t
			var elev := clampf(y / hgt, 0.0, 1.2)
			var e := elev + N2(bx, y * 1.5, bz, 0.018, seed + 7.0) * 0.22 + N2(bx, y, bz, 0.06, seed + 13.0) * 0.07
			var c := col(pal.base).lerp(col(pal.base2), N2(bx * 2.0, bz * 2.0, 0, 0.018, seed + 7.0) * 0.5 + 0.5)
			c = c.lerp(col(pal.mid), _smq(0.22, 0.38, e) * 0.6)
			var ca := col(pal.rock).lerp(col(pal.rock2), N2(bx, y, bz, 0.06, seed + 13.0) * 0.5 + 0.5)
			c = c.lerp(ca, _smq(0.34, 0.6, e))
			if hgt > float(pal.snowH):
				c = c.lerp(col(pal.snow), _smq(0.8, 0.95, e + 0.05 * N2(bx, y, bz, 0.06, seed + 13.0)))
			c = c.lerp(fog_c, fogk)
			row.append([Vector3(x, y, z), c])
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for r in rings:
		for k in segs:
			var k2 := (k + 1) % segs
			var A: Array = grid[r][k]
			var Bv: Array = grid[r][k2]
			var C: Array = grid[r + 1][k]
			var D: Array = grid[r + 1][k2]
			for v in [A, C, Bv, Bv, C, D]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()

var _mount_mat: StandardMaterial3D
func mount_mat() -> StandardMaterial3D:
	if _mount_mat == null:
		_mount_mat = StandardMaterial3D.new()
		_mount_mat.vertex_color_use_as_albedo = true
		_mount_mat.roughness = 0.95
		_mount_mat.disable_fog = true
		_mount_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_mount_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mount_mat

func _mountain_ring(pal_key_s: String, n: int, rmin: float, rmax: float, hmin: float, hmax: float, rads: Vector2, caps := false) -> void:
	var pal: Dictionary = MPAL[pal_key_s]
	var fog_c := MC(HW.fog)
	for i in n:
		var a := (i + rng.randf_range(-0.3, 0.3)) / n * TAU
		var d := rng.randf_range(rmin, rmax)
		var hgt := rng.randf_range(hmin, hmax)
		var rad := hgt * rng.randf_range(rads.x, rads.y)
		var f := 0.12 + (d - rmin) / (rmax - rmin) * 0.15
		var mi := _mesh_node(mountain_mesh(rad, hgt, i * 17.0 + rng.randf_range(0, 99), pal, fog_c, f), mount_mat())
		mi.position = Vector3(cos(a) * d, -30.0, sin(a) * d)
		mi.rotation.y = rng.randf_range(0, 6.28)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pano.add_child(mi)
		if caps:
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			sp.radial_segments = 12
			sp.rings = 6
			var cm := StandardMaterial3D.new()
			cm.albedo_color = Color.hex(0x3a9a3aff).lerp(fog_c, 0.2)
			cm.disable_fog = true
			cm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			var cap := _mesh_node(sp, cm)
			cap.scale = Vector3(rad * 2.3, hgt * 0.14, rad * 2.1)
			cap.position = Vector3(mi.position.x, -30.0 + hgt * 0.93, mi.position.z)
			pano.add_child(cap)

func _pano_layer(type: String, R: float, hmul: float, c_top: Color, fog_c: Color, mix: float, seed: float) -> void:
	var N := 360
	var top := c_top.lerp(fog_c, mix)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i in N + 1:
		var t := float(i) / N
		var a := t * TAU
		var h := 0.0
		if type == "dune":
			h = 0.25 + 0.18 * sin(a * 6.0 + seed) + 0.12 * sin(a * 17.0 + seed * 2.0) + 0.06 * sin(a * 43.0)
		elif type == "city":
			var b := floorf(t * 220.0)
			h = 0.15 + hsh(b + seed) * 0.9 * (1.0 if hsh(b * 7.0 + seed) > 0.3 else 0.4)
		elif type == "mush":
			var b2 := floorf(t * 40.0)
			var u := t * 40.0 - b2
			var w := 0.25 + hsh(b2 + seed) * 0.3
			h = 0.2 + ((0.5 + hsh(b2 * 3.0 + seed) * 0.7) * sqrt(maxf(0.0, 1.0 - pow((u - 0.5) / (w * 0.5), 2.0))) if absf(u - 0.5) < w * 0.5 else 0.1)
		h *= hmul
		pts.append([Vector3(cos(a) * R, -260.0, sin(a) * R), Vector3(cos(a) * R, h, sin(a) * R)])
	for i in N:
		var p0: Array = pts[i]
		var p1: Array = pts[i + 1]
		for v in [[p0[0], fog_c], [p1[0], fog_c], [p0[1], top], [p0[1], top], [p1[0], fog_c], [p1[1], top]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	var m := _unshaded(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	pano.add_child(_mesh_node(st.commit(), m))

func build_pano() -> void:
	if sf == null or not HW.has("pano"):
		return
	pano = Node3D.new()
	M.add_child(pano)
	var t := str(HW.pano)
	var fog_c := MC(HW.fog)
	var sd := rng.randf_range(1, 50)
	var base := col(sf.get("high", 0x555555))
	var mid := col(sf.get("mid", sf.get("high", 0x555555)))
	var tall := 420.0 if t == "berg" else (360.0 if t == "volcano" else (300.0 if t == "city" else (260.0 if t == "mush" else (200.0 if t == "stack" else 160.0))))
	if t == "berg":
		_mountain_ring("ice", 38, 1150, 1600, 230, 640, Vector2(0.8, 1.1))
		return
	if t == "stack":
		_mountain_ring("stack", 46, 1100, 1600, 180, 420, Vector2(0.28, 0.4), true)
		return
	if t == "volcano":
		_mountain_ring("lava", 38, 1150, 1600, 230, 640, Vector2(0.8, 1.1))
		for i in 10:
			var a := rng.randf() * TAU
			var l: Node3D = M.assets.glow(Color.hex(0xff5010ff), rng.randf_range(80, 160), 0.5)
			l.position = Vector3(cos(a) * 1500.0, rng.randf_range(300, 520), sin(a) * 1500.0)
			pano.add_child(l)
		return
	_pano_layer(t, 1750.0, tall * 1.25, Color.hex(0x181828ff) if t == "city" else base, fog_c, 0.45, sd)
	_pano_layer(t, 1300.0, tall * 0.8, Color.hex(0x10101cff) if t == "city" else mid, fog_c, 0.3, sd + 7.0)
	if t == "city":
		for i in 260:
			var a := rng.randf() * TAU
			var R := rng.randf_range(1300, 1700)
			var l: Node3D = M.assets.glow([Color.hex(0xff30c0ff), Color.hex(0x30e0ffff), Color.hex(0xffe080ff), Color.WHITE][rng.randi() % 4], rng.randf_range(4, 9), 0.9)
			l.position = Vector3(cos(a) * R, rng.randf_range(-40, 200), sin(a) * R)
			pano.add_child(l)


## Welt im Hyperraum ausblenden (nur Sterne/Streifen sichtbar)
var hyper := false
func visible_world(on: bool) -> void:
	hyper = not on
	for st in statics:
		(st.node as Node3D).visible = on
	if pano != null:
		pano.visible = on
	if sky_root != null:
		sky_root.visible = on
	M.env.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR
	M.env.background_color = Color.hex(0x02040eff)
	M.env.fog_enabled = on

# ---------------- Lichtstrahlen durch die Wolken (spawnShafts) ----------------
var shaft_meshes: Array = []
func spawn_shafts(s: float) -> void:
	return
	if sf == null or mood == "nacht" or str(HW.get("pano", "")) == "city":
		return
	if shaft_meshes.is_empty():
		for i in 4:
			var cy := CylinderMesh.new()
			cy.top_radius = [0.4, 1.2, 2.5, 0.15][i]
			cy.bottom_radius = [5.0, 3.5, 6.0, 2.0][i]
			cy.height = 1.0
			cy.radial_segments = [7, 10, 14, 6][i]
			cy.rings = 1
			cy.cap_top = false
			cy.cap_bottom = false
			shaft_meshes.append(cy)
	var n := 1 + int(rng.randf() * rng.randf() * 5.0)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x0 := side * rng.randf_range(BX * 1.2, BX * 2.6)
	var warm := mood == "abend"
	for k in n:
		var c: Color = [Color.hex(0xffc890ff), Color.hex(0xffb070ff)][rng.randi() % 2] if warm else [Color.hex(0xfff0d0ff), Color.WHITE, Color.hex(0xe0f0ffff), Color.hex(0xfff8e0ff)][rng.randi() % 4]
		var m := _unshaded(c, rng.randf_range(0.012, 0.045), true)
		var mi := _mesh_node(shaft_meshes[rng.randi() % 4], m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wdt := rng.randf_range(0.5, 2.6) * (2.2 if rng.randf() < 0.2 else 1.0)
		var h := rng.randf_range(35, 150)
		var ss := s + rng.randf_range(-30, 30)
		var tr: Transform3D = M.frame(ss)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(0, 3), rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3(wdt, h, wdt * rng.randf_range(0.6, 1.4)))
		mi.transform = Transform3D(tr.basis * b, tr.origin + tr.basis.x * (x0 + rng.randf_range(-14, 14)) + tr.basis.y * (BY + rng.randf_range(30, 90)) + tr.basis.y * (-h * 0.5))
		_add_static(mi, ss + 10.0, ss - 10.0)


# ---------------- Tunnel im Bergrücken: der Berg steht auf dem Boden und reicht über die ganze Breite ----------------
var tunnel_spans: Array = []   # [s0, s1, halbe Breite] – dort kein Bodendekor
## Farbe für Berge/Felsen auf Planeten: dieselbe Farbgebung wie das Gelände (Schluchtwände), plus Weltmerkmal oben
func terr_col(x: float, y: float, s: float, sd: float) -> Color:
	var gy := -(BY + 8.0)
	var h := y - gy
	var c := _ground_col(x, s, minf(h, 26.0))
	var gm := str(HW.get("gmat", ""))
	var pn := str(HW.get("pano", ""))
	var top := clampf((h - 30.0) / 40.0 + N2(x, y, s, 0.05, sd + 21.0) * 0.25, 0.0, 1.0)
	if gm == "ice":
		c = c.lerp(Color(0.92, 0.97, 1.0), top * 0.9)
	elif gm == "lava":
		c = c.lerp(Color(0.13, 0.1, 0.1), clampf(h / 40.0, 0.0, 0.85))
	elif pn == "stack":
		c = c.lerp(Color(0.23, 0.5, 0.22), top * 0.8)
	elif pn == "dune":
		var band := 0.5 + 0.5 * sin(h * 0.55 + N2(x, s, 0, 0.02, sd) * 3.0)
		c = c.lerp(c.darkened(0.25), band * 0.5)
	elif gm == "fungus":
		c = c.lerp(Color(0.3, 0.12, 0.38), top * 0.6)
	return c

var _terr_mat_i: StandardMaterial3D
func _terr_mat_in() -> StandardMaterial3D:
	if _terr_mat_i == null:
		_terr_mat_i = terr_mat().duplicate()
		_terr_mat_i.cull_mode = BaseMaterial3D.CULL_BACK
	return _terr_mat_i
var _terr_mat: StandardMaterial3D
func terr_mat() -> StandardMaterial3D:
	if _terr_mat == null:
		_terr_mat = ground_mat.duplicate()
		_terr_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_terr_mat.uv1_scale = Vector3.ONE * 0.07
	return _terr_mat

## Tunnel im Felsmassiv: ein geschlossener Felsblock (Steilwände, Schichtbänder, Plateau) mit einer Höhle,
## die als Meeresgrotte bzw. Felstor hindurchführt. Nach Vorbild echter Felstore: senkrechte, schichtig
## gebrochene Wände, überhängende Stirn über dem Höhlenmund, bewachsene/verschneite Oberkante, Geröll am Fuß.
func spawn_tunnel_mountain(s0: float, ln: float, key: String, ci: Callable, sd: float) -> void:
	var gy := -(BY + 8.0)
	var s1 := s0 + ln
	var gm := str(HW.get("gmat", ""))
	var pn := str(HW.get("pano", ""))
	var pal: Dictionary = M.W.get("pal", {})
	var rk1: Color = pal.get("rock", Color(0.5, 0.46, 0.42))
	var rk2: Color = pal.get("rock2", Color(0.4, 0.37, 0.34))
	var topc: Color = pal.get("mid", rk1)
	if gm == "ice" or bool(pal.get("snow_on", false)):
		topc = pal.get("snow", Color(0.95, 0.97, 1.0))
	if pn == "stack" or M.W.has("stacks") and gm != "ice":
		topc = Color(0.27, 0.5, 0.23) if not str(M.W.name).contains("WÜSTE") else pal.get("snow", topc)
	if gm == "fungus":
		topc = Color(0.3, 0.17, 0.4)
	if gm == "lava":
		topc = Color(0.09, 0.07, 0.065)
	var cmx := 1.0 + float(tvar.get("cham", 0.0)) * 0.7
	var iw := (BX + 7.0) * float(tprof.get("sx", 1.0)) * float(tvar.get("sxm", 1.0)) * cmx * 1.35
	var ih := (BY + 6.0) * float(tprof.get("sy", 1.0)) * float(tvar.get("sym", 1.0)) * cmx * 1.35
	var Wh := iw + rng.randf_range(20.0, 36.0)
	var Ht := ih + rng.randf_range(20.0, 42.0)
	var Dd := rng.randf_range(16.0, 26.0)
	var sh0 := s0 + Dd
	var sh1 := s1 - Dd
	tunnel_spans.append([s0 - 10.0, s1 + 10.0, Wh + 14.0])
	var outer := func(a: float, s: float) -> Vector2:
		var ca := cos(a)
		var sa := sin(a)
		var hs := 0.78 + 0.4 * (N2(s, 0.0, 0.0, 0.012, sd) * 0.5 + 0.5) + maxf(0.0, N2(s, 3.0, 0.0, 0.035, sd + 2.0)) * 0.35
		var p: Vector2
		if sa >= 0.0:
			# kastenförmig: steile Flanken, flaches Plateau
			p = Vector2(Wh * signf(ca) * pow(absf(ca), 0.5), Ht * hs * pow(sa, 0.4))
		else:
			p = Vector2(Wh * 1.12 * signf(ca) * pow(absf(ca), 0.35), lerpf(0.0, gy - 16.0, pow(-sa, 0.6)))
		var n := p.normalized()
		var big := N2(ca * 1.4, sa * 1.4, s * 0.02, 1.0, sd) * 7.0 + N2(p.x, p.y, s, 0.05, sd + 4.0) * 5.0
		var chunk := snappedf(N2(p.x, p.y, s, 0.1, sd + 7.0) * 2.5, 1.0) * 1.8
		p += n * (big + chunk) * (1.0 if sa > -0.3 else 0.4)
		var ip: Vector2 = inner_pt(a, s)
		var need := ip.length() + 9.0
		if p.length() < need:
			p = p.normalized() * need
		return p
	# Felsfarbe: Gestein mit Schichtbändern, Oberseiten bewachsen/verschneit, Höhlenmund abgedunkelt
	var rcol := func(x: float, y: float, s: float) -> Color:
		if gm == "ice":
			return massif_col(x, y, s, sd)
		if gm == "lava":
			# grobes Netz: nur Basalt mit Schichten, keine verschmierten Glutflecken
			var lb := Color(0.07, 0.058, 0.055).lerp(Color(0.15, 0.1, 0.085), N2(x, y, s, 0.05, sd) * 0.5 + 0.5)
			return lb.lerp(Color(0.04, 0.035, 0.035), 0.5 + 0.5 * sin(y * 0.8))
		var c := rk1.lerp(rk2, N2(x, y, s, 0.05, sd) * 0.5 + 0.5)
		var band := 0.5 + 0.5 * sin(y * 0.75 + N2(x, s, 0.0, 0.03, sd + 1.0) * 2.5)
		c = c.lerp(c.darkened(0.3), band * 0.45)
		if pn == "dune":
			c = c.lerp(Color(0.78, 0.5, 0.3), band * 0.35)
		return c
	var mat: Material = massif_mat(false) if (gm == "ice" or gm == "lava") else terr_mat()
	var emit := func(st: SurfaceTool, V: Array) -> void:
		# V: 3 × [Vector3 pos, Color, Vector3 hint(außen), float ao]
		var A: Vector3 = V[0][0]
		var B: Vector3 = V[1][0]
		var C: Vector3 = V[2][0]
		var n := (B - A).cross(C - A)
		if n.length_squared() < 1e-6:
			return
		n = n.normalized()
		var hint: Vector3 = V[0][2]
		var order := [0, 1, 2]
		if n.dot(hint) < 0.0:
			n = -n
			order = [0, 2, 1]
		var cen := (A + B + C) / 3.0
		var up := n.dot(Vector3.UP)
		var topf := clampf((up - 0.45) / 0.3, 0.0, 1.0)
		topf *= clampf(0.6 + N2(cen.x, cen.y, cen.z, 0.08, sd + 30.0), 0.0, 1.0) + 0.4
		for j in order:
			var c: Color = V[j][1]
			c = c.lerp(topc, clampf(topf, 0.0, 0.92))
			c = c.darkened(clampf(float(V[j][3]), 0.0, 0.7))
			st.set_color(c)
			st.add_vertex(V[j][0])
	var SEG := 48
	# Mantel
	var STEP := 5.0
	var NR := maxi(2, roundi((sh1 - sh0) / STEP))
	var r0 := 0
	# Ringe nur einmal berechnen und in kleinen Portionen pro Frame bauen (kein Ruckeln beim Erzeugen)
	var shell_row := func(r: int) -> Array:
		var sv := sh0 + (sh1 - sh0) * r / NR
		var trr: Transform3D = M.frame(sv)
		var row := []
		for k in SEG:
			var o: Vector2 = outer.call(k * TAU / SEG, sv)
			if o.y < gy - 14.0:
				o.y = gy - 14.0
			row.append([trr.origin + trr.basis.x * o.x + trr.basis.y * o.y, rcol.call(o.x, o.y, sv), trr.basis.x * o.x + trr.basis.y * o.y, 0.0])
		return row
	var prev: Array = shell_row.call(0)
	while r0 < NR:
		var r1 := mini(NR, r0 + 6)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for r in range(r0, r1):
			var nxt: Array = shell_row.call(r + 1)
			for k in SEG:
				var k2 := (k + 1) % SEG
				emit.call(st, [prev[k], nxt[k], prev[k2]])
				emit.call(st, [prev[k2], nxt[k], nxt[k2]])
			prev = nxt
		st.generate_normals()
		var mi := _mesh_node(st.commit(), mat)
		_add_static(mi, sh0 + (sh1 - sh0) * r1 / NR + 25.0, sh0 + (sh1 - sh0) * r0 / NR - 70.0)
		r0 = r1
		await get_tree().process_frame
	# Innenröhre
	var NRi := maxi(2, roundi(ln / 2.6))
	var ri := 0
	var tm := tunnel_mat(key)
	var smooth := key != "crystal" and key != "emerald" and key != "ice"
	# Höhlenschlund: am Mund im Schatten, nach innen heller (liest sich von außen als echte Höhle)
	var cim := func(x: float, y: float, s: float) -> Color:
		var c: Color = ci.call(x, y, s)
		var d := minf(s - s0, s1 - s)
		# innen insgesamt im Halbdunkel, am Mund tiefer Schatten
		return c.darkened(0.28 + 0.32 * (1.0 - clampf(d / 35.0, 0.0, 1.0)))
	while ri < NRi:
		var ri1 := mini(NRi, ri + 8)
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		if not smooth:
			st2.set_smooth_group(-1)
		for r in range(ri, ri1):
			var sa2 := s0 + ln * r / NRi
			var sb2 := s0 + ln * (r + 1) / NRi
			for k in 40:
				var aa := k * TAU / 40
				var ab := (k + 1) * TAU / 40
				_q(st2, [inner_pt(aa, sa2), sa2], [inner_pt(ab, sa2), sa2], [inner_pt(aa, sb2), sb2], [inner_pt(ab, sb2), sb2], cim)
		st2.generate_normals()
		_add_static(_mesh_node(st2.commit(), tm), s0 + ln * ri1 / NRi + 20.0, s0 + ln * ri / NRi - 70.0)
		ri = ri1
		await get_tree().process_frame
	_cave_lights(s0, s1, gm, pn)
	# Stirnwände: Höhlenmund → Felskante, mit Überhang, Schichtstufen und Blockbruch
	var NL := 12
	for pair in [[s0, 1.0, sh0], [s1, -1.0, sh1]]:
		var se: float = pair[0]
		var dir: float = pair[1]
		var sedge: float = pair[2]
		var trf: Transform3D = M.frame(se)
		var st3 := SurfaceTool.new()
		st3.begin(Mesh.PRIMITIVE_TRIANGLES)
		st3.set_smooth_group(-1)
		var FP := func(k: int, tt: float) -> Array:
			var a := k * TAU / SEG
			var i: Vector2 = inner_pt(a, se)
			var o: Vector2 = outer.call(a, sedge)
			var pt := i.lerp(o, tt)
			var mid := sin(tt * PI)
			var depth := pow(tt, 2.4) * Dd
			depth += (snappedf(N2(pt.x, pt.y, se, 0.08, sd + 11.0) * 2.5, 1.0) * 2.4 + N2(pt.x, pt.y, se, 0.22, sd + 15.0) * 1.3) * mid
			var lay := fposmod(pt.y + 60.0 + N2(pt.x, 0.0, se, 0.04, sd + 3.0) * 3.0, 7.5)
			depth += (2.2 if lay < 2.2 else 0.0) * mid
			if sin(a) > 0.2:
				# überhängende Stirn über dem Höhlenmund
				depth -= 6.0 * sin(a) * sin(minf(tt / 0.45, 1.0) * PI)
			if pt.y < gy - 14.0:
				pt.y = gy - 14.0
			var sv := se + dir * depth
			var ao := pow(1.0 - tt, 3.0) * 0.55
			var hint := trf.basis.z * dir * 1.5 + trf.basis.x * pt.x * 0.01 + trf.basis.y * pt.y * 0.01
			return [_w(sv, pt.x, pt.y), rcol.call(pt.x, pt.y, sv), hint, ao]
		var grid := []
		for l in NL + 1:
			var row := []
			var tt := pow(float(l) / NL, 1.3)
			for k in SEG:
				row.append(FP.call(k, tt))
			grid.append(row)
			if l % 4 == 3:
				await get_tree().process_frame
		for l in NL:
			for k in SEG:
				var k2 := (k + 1) % SEG
				emit.call(st3, [grid[l][k], grid[l + 1][k], grid[l][k2]])
				emit.call(st3, [grid[l][k2], grid[l + 1][k], grid[l + 1][k2]])
		st3.generate_normals()
		_add_static(_mesh_node(st3.commit(), mat), se + 25.0, se - 70.0)
		await get_tree().process_frame
		# Geröll am Fuß der Wand, seitlich der Flugbahn
		var kind := "w" if not by_kind["w"].is_empty() else "g"
		for k in rng.randi_range(4, 7):
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var x := side * rng.randf_range(BX + 12.0, Wh * 0.95)
			_lib_at(kind, se - dir * rng.randf_range(2.0, 14.0), x, ground_y(x, se) - 1.0, rng.randf_range(0.8, 1.6))
		_portal_deco(se, dir)

## Höhlenlicht: heller Tageslicht-Schein am Ausgang, leuchtende Punkte an den Wänden (je Welt)
func _cave_lights(s0: float, s1: float, gm: String, pn: String) -> void:
	var hz: Color = M.W.get("horizon", Color(0.8, 0.85, 0.9))
	for pair in [[s1, -1.0]]:
		var se: float = pair[0]
		var tr: Transform3D = M.frame(se)
		var day: Node3D = M.assets.glow(hz.lightened(0.35), BX * 3.2, 0.55)
		day.global_transform = Transform3D(Basis(), tr.origin + tr.basis.y * 2.0 - tr.basis.z * pair[1] * 6.0)
		_add_static(day, se + 15.0, se - 300.0)
	var lc := Color(0.4, 1.0, 0.9)
	match gm:
		"ice":
			lc = Color(0.45, 0.8, 1.0)
		"lava":
			lc = Color(1.0, 0.45, 0.1)
		"fungus":
			lc = Color(0.4, 1.0, 0.75)
	if pn == "dune":
		lc = Color(1.0, 0.75, 0.35)
	var s := s0 + rng.randf_range(10.0, 20.0)
	while s < s1 - 10.0:
		var a := rng.randf_range(0.0, TAU)
		if sin(a) < -0.6:
			a = PI - a
		var p := inner_pt(a, s) * 0.96
		var tr2: Transform3D = M.frame(s)
		var sz := rng.randf_range(1.6, 3.6)
		var g: Node3D = M.assets.glow(lc, sz, 0.85)
		g.global_transform = Transform3D(Basis(), tr2.origin + tr2.basis.x * p.x + tr2.basis.y * p.y)
		_add_static(g, s + 15.0, s - 60.0)
		# weicher Lichthof um den Punkt
		var h: Node3D = M.assets.glow(lc, sz * 4.5, 0.18)
		h.global_transform = g.global_transform
		_add_static(h, s + 15.0, s - 60.0)
		s += rng.randf_range(12.0, 22.0)

## Bibliotheksobjekt an fester Stelle (für Felsbrocken am Tunnel)
func _lib_at(kind: String, s: float, x: float, y: float, scl: float) -> void:
	var lst: Array = by_kind[kind]
	if lst.is_empty() or lib_scene == null:
		return
	var i: int = lst[rng.randi() % lst.size()]
	var src: Node3D = lib_nodes.get(i)
	if src == null:
		return
	var n: Node3D = src.duplicate()
	var tr: Transform3D = M.frame(s)
	var b := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, 6), rng.randf_range(-0.4, 0.4)))
	n.transform = Transform3D(tr.basis * b * n.transform.basis * Basis.from_scale(Vector3.ONE * scl), tr.origin + tr.basis.x * x + tr.basis.y * y)
	_add_static(n, s + 30.0, s - 30.0)

## Weltmerkmal am Höhleneingang
func _portal_deco(se: float, dir: float) -> void:
	var gm := str(HW.get("gmat", ""))
	var tr: Transform3D = M.frame(se)
	var top: Vector2 = inner_pt(PI / 2.0, se)
	if gm == "ice":
		# Eiszapfen am Überhang
		for k in 12:
			var x := rng.randf_range(-(BX + 4.0), BX + 4.0)
			var y := top.y * sqrt(maxf(0.0, 1.0 - pow(x / (BX + 7.0), 2.0))) + 1.0
			var h := rng.randf_range(2.5, 6.0)
			var ic := _mesh_node(_crystal_mesh(), M.assets.mat("M2.ice"))
			ic.transform = Transform3D(tr.basis * Basis.from_euler(Vector3(PI, 0, 0)) * Basis.from_scale(Vector3(1.3, h, 1.3)), tr.origin + tr.basis.x * x + tr.basis.y * (y - h * 0.4) + tr.basis.z * dir * 1.5)
			_add_static(ic, se + 10.0, se - 10.0)
	elif gm == "lava":
		# glühende Lavapfütze am Höhlenboden vor dem Eingang
		var bot: Vector2 = inner_pt(-PI / 2.0, se)
		for k in 3:
			var gl: Node3D = M.assets.glow(Color(1.0, 0.45, 0.1), rng.randf_range(10.0, 16.0), 0.45)
			gl.global_transform = Transform3D(Basis(), tr.origin + tr.basis.x * rng.randf_range(-BX, BX) + tr.basis.y * (bot.y + 3.0) + tr.basis.z * dir * 4.0)
			_add_static(gl, se + 10.0, se - 10.0)
	elif gm == "fungus":
		for k in 6:
			var a := rng.randf_range(0.2, PI - 0.2)
			var p := inner_pt(a, se) * 1.25
			var g := Node3D.new()
			var h := rng.randf_range(4, 9)
			var cy := CylinderMesh.new()
			cy.top_radius = h * 0.06
			cy.bottom_radius = h * 0.08
			cy.height = h
			var stem := _mesh_node(cy, M.assets.mat("M2.fungus"))
			stem.position.y = h / 2.0
			g.add_child(stem)
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			var cap := _mesh_node(sp, M.assets.mat("M.mushCap"))
			cap.scale = Vector3(h * 0.6, h * 0.22, h * 0.6)
			cap.position.y = h
			g.add_child(cap)
			g.add_child(M.assets.glow(Color.hex(0x60ffd0ff), h * 0.6, 0.35))
			g.transform = Transform3D(tr.basis, tr.origin + tr.basis.x * p.x + tr.basis.y * p.y)
			_add_static(g, se + 10.0, se - 10.0)

func in_tunnel_span(s: float, x: float) -> bool:
	for sp in tunnel_spans:
		if s > sp[0] - 80.0 and s < sp[1] + 25.0 and absf(x) < sp[2]:
			return true
	return false

# ---------------- Leben in der Ferne: vorbeiziehende Verbände und Frachter ----------------
var flyers: Array = []
var flyby_t := 6.0
func update_flyers(dt: float) -> void:
	if M.game == null or M.game.state != "play":
		return
	flyby_t -= dt
	if flyby_t <= 0.0 and str(HW.get("pano", "")) != "city":
		flyby_t = rng.randf_range(7.0, 14.0)
		_spawn_flyby()
	for i in range(flyers.size() - 1, -1, -1):
		var f: Dictionary = flyers[i]
		f.t += dt
		var n: Node3D = f.n
		n.global_position += f.v * dt
		if f.t > f.life:
			n.queue_free()
			flyers.remove_at(i)

func _spawn_flyby() -> void:
	var tr: Transform3D = M.frame(M.s + rng.randf_range(160.0, 320.0))
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var y := rng.randf_range(20.0, 70.0) if sf != null else rng.randf_range(-40.0, 60.0)
	var start := tr.origin + tr.basis.x * side * rng.randf_range(180.0, 260.0) + tr.basis.y * y
	var dir := (-tr.basis.x * side + -tr.basis.z * rng.randf_range(-0.3, 0.4)).normalized()
	var big := sf == null and rng.randf() < 0.35
	var names: Array = ["wreck_cruiser"] if big else ["fighter_green", "ally", "interceptor"]
	var nm: String = names[rng.randi() % names.size()]
	if not M.assets.has_model(nm):
		return
	var cnt := 1 if big else rng.randi_range(3, 6)
	var speed := 22.0 if big else rng.randf_range(70.0, 110.0)
	for k in cnt:
		var m: Node3D = M.assets.model(nm, false)
		M.add_child(m)
		var off := Vector3(-(k % 2) * 2.0 + 1.0, 0, 0) * (k / 2 + 1) * 6.0 * (0 if k == 0 else 1)
		m.global_position = start + tr.basis.y * rng.randf_range(-3, 3) + dir * (-k * 9.0) + tr.basis.z.cross(dir) * off.x
		m.look_at(m.global_position + dir, tr.basis.y)
		if nm != "ally":
			m.rotate_object_local(Vector3.UP, PI)
		if big:
			m.scale = Vector3.ONE * 0.8
		var fl: Node3D = M.assets.glow(Color(1.0, 0.6, 0.3) if not big else Color(0.6, 0.8, 1.0), 3.0 if not big else 14.0, 0.8)
		m.add_child(fl)
		fl.position = Vector3(0, 0, 3.0 if not big else 40.0)
		flyers.append({"n": m, "v": dir * speed, "t": 0.0, "life": 600.0 / speed})

# ---------------- Leben je Welt: Wale, Sandwürmer, Sporen, Schwebebahn und Reklame, Lavageysire ----------------
var life: Array = []   # {n, t, life, f: Callable(n, k)}
var life_t := 3.0
var spore_p: GPUParticles3D
var next_bill := 0.0

func update_life(dt: float) -> void:
	if sf == null or M.game == null:
		return
	var pn := str(HW.get("pano", ""))
	var gm := str(HW.get("gmat", ""))
	life_t -= dt
	if life_t <= 0.0:
		life_t = rng.randf_range(5.0, 9.0)
		if pn == "stack":
			_spawn_whale()
		elif pn == "dune":
			_spawn_worm()
		elif gm == "lava":
			_spawn_geyser()
		elif pn == "city":
			_spawn_train()
	if gm == "fungus" and spore_p == null:
		_make_spores()
	if spore_p != null:
		spore_p.global_transform = M.frame(M.s + 40.0)
	if pn == "city":
		while next_bill < M.s + 470.0:
			if not in_tunnel(next_bill):
				_spawn_billboard(next_bill)
			next_bill += rng.randf_range(35.0, 70.0)
	for i in range(life.size() - 1, -1, -1):
		var L: Dictionary = life[i]
		L.t += dt
		var k: float = L.t / L.life
		if k >= 1.0:
			(L.n as Node).queue_free()
			life.remove_at(i)
			continue
		(L.f as Callable).call(L.n, k)

func _spawn_whale() -> void:
	var s: float = M.s + rng.randf_range(140.0, 260.0)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * rng.randf_range(BX + 25.0, 150.0)
	var wy := -(BY + 8.0) + float(sf.get("waterY", 0.4))
	var g := Node3D.new()
	var body := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.5
	sp.height = 1.0
	body.mesh = sp
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.2, 0.27, 0.36)
	wm.roughness = 0.35
	wm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	wm.next_pass = M.outline_mat
	body.material_override = wm
	body.scale = Vector3(5.0, 4.2, 17.0)
	g.add_child(body)
	var belly := MeshInstance3D.new()
	belly.mesh = sp
	var bm2 := StandardMaterial3D.new()
	bm2.albedo_color = Color(0.78, 0.8, 0.82)
	bm2.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	belly.material_override = bm2
	belly.scale = Vector3(3.6, 2.4, 13.0)
	belly.position = Vector3(0, -1.0, -0.5)
	g.add_child(belly)
	for sx in [-1.0, 1.0]:
		var fl := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(5.0, 0.4, 2.2)
		fl.mesh = bx
		fl.material_override = wm
		fl.position = Vector3(sx * 4.0, -1.2, -3.0)
		fl.rotation = Vector3(0, sx * 0.4, sx * -0.4)
		g.add_child(fl)
	var tail := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(8.0, 0.4, 2.6)
	tail.mesh = tb
	tail.material_override = wm
	tail.position = Vector3(0, 0, 9.0)
	g.add_child(tail)
	M.add_child(g)
	var tr: Transform3D = M.frame(s)
	var dir := -1.0 if rng.randf() < 0.5 else 1.0
	var base := tr.origin + tr.basis.x * x + tr.basis.y * wy
	var fwd: Vector3 = -tr.basis.z * dir
	var up: Vector3 = tr.basis.y
	var splash := func(p: Vector3) -> void:
		var sg: Node3D = M.assets.glow(Color(0.85, 0.95, 1.0), 14.0, 0.7)
		M.add_child(sg)
		sg.global_position = p
		life.append({"n": sg, "t": 0.0, "life": 1.2, "f": func(n, kk): (n as Node3D).scale = Vector3.ONE * (1.0 + kk * 1.5) * 15.0})
	splash.call(base - fwd * 22.0)
	var done := [false]
	life.append({"n": g, "t": 0.0, "life": 3.4, "f": func(n, k):
		var u: float = k * 2.0 - 1.0
		var p: Vector3 = base + fwd * (u * 24.0) + up * ((1.0 - u * u) * 16.0 - 6.0)
		var v: Vector3 = (fwd * 24.0 + up * (-2.0 * u * 16.0)).normalized()
		(n as Node3D).global_position = p
		(n as Node3D).look_at(p + v, up)
		if k > 0.85 and not done[0]:
			done[0] = true
			splash.call(base + fwd * 22.0)})

func _spawn_worm() -> void:
	var s: float = M.s + rng.randf_range(150.0, 280.0)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * rng.randf_range(BX + 30.0, 140.0)
	var tr: Transform3D = M.frame(s)
	var gyw := ground_y(x, s)
	var base := tr.origin + tr.basis.x * x + tr.basis.y * gyw
	var fwd: Vector3 = (-tr.basis.z * (1.0 if rng.randf() < 0.5 else -1.0) + tr.basis.x * rng.randf_range(-0.5, 0.5)).normalized()
	var up: Vector3 = tr.basis.y
	var g := Node3D.new()
	M.add_child(g)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.55, 0.42, 0.3)
	wm.roughness = 0.9
	wm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	wm.next_pass = M.outline_mat
	wm.albedo_texture = M.assets.tex("T_rock_map")
	wm.uv1_triplanar = true
	wm.uv1_scale = Vector3.ONE * 0.3
	var sp := SphereMesh.new()
	sp.radius = 0.5
	sp.height = 1.0
	var segs: Array = []
	for k in 14:
		var m := MeshInstance3D.new()
		m.mesh = sp
		m.material_override = wm
		m.scale = Vector3.ONE * (7.0 - k * 0.15)
		g.add_child(m)
		segs.append(m)
	var mouth := MeshInstance3D.new()
	mouth.mesh = sp
	mouth.material_override = _unshaded(Color(0.35, 0.05, 0.03))
	mouth.scale = Vector3.ONE * 4.0
	segs[0].add_child(mouth)
	mouth.position = Vector3(0, 0, -0.35)
	for k in 3:
		var dust: Node3D = M.assets.glow(Color(0.85, 0.7, 0.45), 30.0, 0.35)
		dust.position = base + fwd * (k * 20.0 - 20.0)
		g.add_child(dust)
	life.append({"n": g, "t": 0.0, "life": 4.5, "f": func(n, k):
		for i in segs.size():
			var u: float = clampf(k * 1.6 - i * 0.045, 0.0, 1.0) * 2.0 - 1.0
			var p: Vector3 = base + fwd * (u * 40.0) + up * ((1.0 - u * u) * 26.0 - 5.0)
			(segs[i] as Node3D).global_position = p
			(segs[i] as Node3D).visible = u > -0.999 and u < 0.999})

func _spawn_geyser() -> void:
	var s: float = M.s + rng.randf_range(140.0, 260.0)
	var x := (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(BX + 25.0, 120.0)
	var tr: Transform3D = M.frame(s)
	var base := tr.origin + tr.basis.x * x + tr.basis.y * ground_y(x, s)
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 30.0
	pm.initial_velocity_max = 48.0
	pm.gravity = Vector3(0, -30, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.85, 0.4))
	gr.set_color(1, Color(0.5, 0.08, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = M.assets.tex("glowTex")
	q.material = m
	p.draw_pass_1 = q
	p.process_material = pm
	p.amount = 140
	p.lifetime = 2.2
	p.visibility_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 120, 120))
	M.add_child(p)
	p.global_position = base
	var gl: Node3D = M.assets.glow(Color(1.0, 0.45, 0.1), 26.0, 0.6)
	p.add_child(gl)
	life.append({"n": p, "t": 0.0, "life": 4.0, "f": func(n, k): (n as GPUParticles3D).emitting = k < 0.55})

func _make_spores() -> void:
	spore_p = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(70, 25, 60)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 2.5
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.scale_min = 0.4
	pm.scale_max = 1.1
	var gr := Gradient.new()
	gr.set_color(0, Color(0.4, 1.0, 0.85, 0.0))
	gr.add_point(0.3, Color(0.5, 1.0, 0.9, 0.9))
	gr.set_color(gr.get_point_count() - 1, Color(1.0, 0.4, 0.9, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = M.assets.tex("glowTex")
	q.material = m
	spore_p.draw_pass_1 = q
	spore_p.process_material = pm
	spore_p.amount = 260
	spore_p.lifetime = 6.0
	spore_p.local_coords = false
	spore_p.visibility_aabb = AABB(Vector3(-200, -100, -200), Vector3(400, 200, 400))
	M.add_child(spore_p)

var _bill_tex: Array = []
func _bill_texture(i: int) -> Texture2D:
	if _bill_tex.is_empty():
		var cols := [Color(1.0, 0.2, 0.75), Color(0.2, 0.9, 1.0), Color(1.0, 0.85, 0.2), Color(0.4, 1.0, 0.5)]
		for c in cols:
			var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.03, 0.02, 0.06))
			var r2 := RandomNumberGenerator.new()
			r2.seed = _bill_tex.size() * 31 + 7
			img.fill_rect(Rect2i(0, 0, 128, 4), c)
			img.fill_rect(Rect2i(0, 60, 128, 4), c)
			for k in 5:
				var w := r2.randi_range(8, 30)
				img.fill_rect(Rect2i(8 + k * 24, r2.randi_range(14, 26), w, r2.randi_range(6, 20)), c.lerp(Color.WHITE, r2.randf() * 0.4))
			img.fill_rect(Rect2i(8, 46, r2.randi_range(40, 110), 5), c * 0.8)
			_bill_tex.append(ImageTexture.create_from_image(img))
	return _bill_tex[i % _bill_tex.size()]

func _spawn_billboard(s: float) -> void:
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * rng.randf_range(BX + 18.0, 90.0)
	var gy := ground_y(x, s)
	var h := rng.randf_range(22.0, 45.0)
	var g := Node3D.new()
	var pole := _mesh_node(BoxMesh.new(), M.assets.mat("M.stationDark"))
	(pole.mesh as BoxMesh).size = Vector3(1.4, h, 1.4)
	pole.position.y = h / 2.0
	g.add_child(pole)
	var panel := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(18, 9)
	panel.mesh = qm
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_texture = _bill_texture(rng.randi())
	pm.albedo_color = Color(1.6, 1.6, 1.6)
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	panel.material_override = pm
	panel.position = Vector3(0, h + 4.5, 0)
	panel.rotation.y = -side * 0.5
	g.add_child(panel)
	var tr: Transform3D = M.frame(s)
	g.transform = Transform3D(tr.basis, tr.origin + tr.basis.x * x + tr.basis.y * gy)
	_add_static(g, s + 20.0, s - 20.0)

func _spawn_train() -> void:
	# Schwebebahn: Fahrbahn auf Stützen, darauf ein Zug, der vorbeirauscht
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * rng.randf_range(55.0, 80.0)
	var y := -(BY + 8.0) + rng.randf_range(26.0, 34.0)
	var s0: float = M.s + 120.0
	var dmat: Material = M.assets.mat("M.stationDark")
	for k in 9:
		var ss: float = s0 + k * 30.0
		var tr: Transform3D = M.frame(ss)
		var g := Node3D.new()
		var beam := _mesh_node(BoxMesh.new(), dmat)
		(beam.mesh as BoxMesh).size = Vector3(4.0, 1.4, 31.0)
		g.add_child(beam)
		var post := _mesh_node(BoxMesh.new(), dmat)
		(post.mesh as BoxMesh).size = Vector3(1.6, y + BY + 8.0, 1.6)
		post.position.y = -(y + BY + 8.0) / 2.0
		g.add_child(post)
		var strip := _mesh_node(BoxMesh.new(), _unshaded(Color(0.2, 0.9, 1.0) * 1.4))
		(strip.mesh as BoxMesh).size = Vector3(4.2, 0.2, 31.0)
		strip.position.y = -0.8
		g.add_child(strip)
		g.transform = Transform3D(tr.basis, tr.origin + tr.basis.x * x + tr.basis.y * y)
		_add_static(g, ss + 20.0, ss - 20.0)
	var train := Node3D.new()
	var cars := 4
	for c in cars:
		var car := _mesh_node(BoxMesh.new(), M.assets.mat("M.bldg"))
		(car.mesh as BoxMesh).size = Vector3(3.6, 3.2, 12.0)
		car.position = Vector3(0, 2.4, c * 12.6)
		train.add_child(car)
		var win := _mesh_node(BoxMesh.new(), _unshaded(Color(1.0, 0.85, 0.5) * 1.3))
		(win.mesh as BoxMesh).size = Vector3(3.7, 0.8, 10.0)
		win.position = Vector3(0, 2.8, c * 12.6)
		train.add_child(win)
	M.add_child(train)
	var start_s: float = s0 + 300.0
	var dir := -1.0
	life.append({"n": train, "t": 0.0, "life": 6.0, "f": func(n, k):
		var ss2: float = start_s + dir * k * 380.0
		var tr2: Transform3D = M.frame(ss2)
		(n as Node3D).transform = Transform3D(tr2.basis, tr2.origin + tr2.basis.x * x + tr2.basis.y * y)})


## Höhlendeko je Höhlenart (an der Wand, lokale y-Achse zeigt in die Höhle)
func _cave_deco(g: Node3D, deco: String, st: Dictionary, a: float, nl: int) -> void:
	var lc := col(st.light)
	match deco:
		"algae":
			# leuchtende Algenfäden und Seepocken, unten kleine Wasserlachen
			var ceiling := sin(a) > 0.2
			var am := _unshaded(Color(0.3, 1.0, 0.9) * 1.2, 0.85, true)
			for k in rng.randi_range(3, 7):
				var h := rng.randf_range(2.0, 7.0) if ceiling else rng.randf_range(0.8, 2.0)
				var strand := _mesh_node(BoxMesh.new(), am)
				(strand.mesh as BoxMesh).size = Vector3(0.12, 1.0, 0.12)
				strand.scale = Vector3(1, h, 1)
				strand.position = Vector3(rng.randf_range(-2, 2), h * 0.5, rng.randf_range(-2, 2))
				strand.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				g.add_child(strand)
			for k in 3:
				var b := _mesh_node(_crystal_mesh(), M.assets.mat("M.rock2"))
				b.scale = Vector3(1.2, 0.8, 1.2)
				b.position = Vector3(rng.randf_range(-2.5, 2.5), 0.3, rng.randf_range(-2.5, 2.5))
				g.add_child(b)
			if not ceiling and rng.randf() < 0.6:
				var cy := CylinderMesh.new()
				cy.top_radius = rng.randf_range(2, 4)
				cy.bottom_radius = cy.top_radius
				cy.height = 0.1
				var w := _mesh_node(cy, water_mat if water_mat != null else _unshaded(Color(0.1, 0.4, 0.6), 0.7))
				g.add_child(w)
		"sand":
			# Sandfälle aus Spalten und Sandhügel
			if sin(a) > 0.3 and rng.randf() < 0.5:
				var p := GPUParticles3D.new()
				var pm := ParticleProcessMaterial.new()
				pm.direction = Vector3(0, 1, 0)
				pm.spread = 4.0
				pm.initial_velocity_min = 4.0
				pm.initial_velocity_max = 7.0
				pm.gravity = Vector3(0, 9, 0)
				pm.scale_min = 0.6
				pm.scale_max = 1.3
				pm.color = Color(0.95, 0.8, 0.55, 0.6)
				var q := QuadMesh.new()
				q.size = Vector2(0.7, 0.7)
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
				m.vertex_color_use_as_albedo = true
				m.albedo_texture = M.assets.tex("glowTex")
				q.material = m
				p.draw_pass_1 = q
				p.process_material = pm
				p.amount = 60
				p.lifetime = 3.5
				p.local_coords = true
				p.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 50, 20))
				g.add_child(p)
			else:
				var sp := SphereMesh.new()
				sp.radius = 0.5
				sp.height = 1.0
				var mound := _mesh_node(sp, ground_mat if ground_mat != null else M.assets.mat("M.rock"))
				mound.scale = Vector3(rng.randf_range(5, 9), rng.randf_range(1.2, 2.5), rng.randf_range(5, 9))
				g.add_child(mound)
		"arcs":
			# Elektrische Entladungen zwischen Felsspitzen, blaues Flackerlicht
			var spk := _mesh_node(_crystal_mesh(), M.assets.mat("M.rock2"))
			spk.scale = Vector3(1.4, rng.randf_range(3, 6), 1.4)
			spk.position.y = 1.5
			g.add_child(spk)
			var lm := _unshaded(Color(0.6, 0.85, 1.0) * 1.6, 0.9, true)
			var pts: Array = [Vector3(0, spk.scale.y, 0)]
			var tip := Vector3(rng.randf_range(-6, 6), rng.randf_range(4, 9), rng.randf_range(-6, 6))
			for k in 5:
				pts.append(pts[0].lerp(tip, (k + 1) / 6.0) + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)))
			pts.append(tip)
			for k in pts.size() - 1:
				var p0: Vector3 = pts[k]
				var p1: Vector3 = pts[k + 1]
				var seg := _mesh_node(BoxMesh.new(), lm)
				(seg.mesh as BoxMesh).size = Vector3(0.12, 1.0, 0.12)
				var up := (p1 - p0).normalized()
				var sd := up.cross(Vector3(0.3, 0.5, 0.8)).normalized()
				seg.transform = Transform3D(Basis(sd, up * p0.distance_to(p1), sd.cross(up)), (p0 + p1) * 0.5)
				g.add_child(seg)
			g.set_meta("flicker", true)
			if nl % 3 == 0:
				var ol := OmniLight3D.new()
				ol.light_color = lc
				ol.light_energy = 1.4
				ol.omni_range = 22.0
				ol.position.y = 4.0
				g.add_child(ol)
		"void":
			# schwebende violette Lichtkugeln und dunkle Splitter
			for k in rng.randi_range(2, 4):
				var sh := _mesh_node(_crystal_mesh(), _unshaded(Color(0.05, 0.02, 0.08)))
				sh.scale = Vector3(1.0, rng.randf_range(3, 8), 1.0)
				sh.rotation = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
				sh.position = Vector3(rng.randf_range(-2, 2), 1.5, rng.randf_range(-2, 2))
				g.add_child(sh)
			var orb: Node3D = M.assets.glow(lc, rng.randf_range(3, 6), 0.8)
			orb.position.y = rng.randf_range(4, 8)
			g.add_child(orb)
		"mush":
			for k in rng.randi_range(3, 6):
				var h := rng.randf_range(0.8, 2.4)
				var cy2 := CylinderMesh.new()
				cy2.top_radius = h * 0.08
				cy2.bottom_radius = h * 0.1
				cy2.height = h
				var stem := _mesh_node(cy2, M.assets.mat("M2.fungus"))
				var ox := rng.randf_range(-2, 2)
				var oz := rng.randf_range(-2, 2)
				stem.position = Vector3(ox, h / 2.0, oz)
				g.add_child(stem)
				var sp2 := SphereMesh.new()
				sp2.radius = 0.5
				sp2.height = 1.0
				var cap := _mesh_node(sp2, _unshaded(Color(0.4, 1.0, 0.85) * 1.2))
				cap.scale = Vector3(h * 0.6, h * 0.22, h * 0.6)
				cap.position = Vector3(ox, h, oz)
				g.add_child(cap)
			if nl % 2 == 0:
				var gl: Node3D = M.assets.glow(lc, rng.randf_range(4, 7), 0.4)
				gl.position.y = 2.0
				g.add_child(gl)


## natürliches Hindernis (statt aufgestapelter Brocken) passend zur Welt; Ursprung = Fuß, Höhe h, Breite w
func natural_column(h: float, w: float) -> Node3D:
	var g := Node3D.new()
	var gm := str(HW.get("gmat", ""))
	var pn := str(HW.get("pano", ""))
	if pn == "city":
		var b := _mesh_node(BoxMesh.new(), M.assets.mat("M.bldg"))
		(b.mesh as BoxMesh).size = Vector3(w * 1.2, h, w * 1.2)
		b.position.y = h / 2.0
		g.add_child(b)
		var band := _mesh_node(BoxMesh.new(), _unshaded([Color(1, 0.2, 0.75), Color(0.2, 0.9, 1), Color(1, 0.85, 0.2)][rng.randi() % 3] * 1.4))
		(band.mesh as BoxMesh).size = Vector3(w * 1.25, 0.5, w * 1.25)
		band.position.y = h * rng.randf_range(0.6, 0.95)
		g.add_child(band)
		return g
	if gm == "fungus":
		var cy := CylinderMesh.new()
		cy.top_radius = w * 0.22
		cy.bottom_radius = w * 0.32
		cy.height = h
		var stem := _mesh_node(cy, M.assets.mat("M2.fungus"))
		stem.position.y = h / 2.0
		stem.rotation.z = rng.randf_range(-0.08, 0.08)
		g.add_child(stem)
		var sp := SphereMesh.new()
		sp.radius = 0.5
		sp.height = 1.0
		var cap := _mesh_node(sp, M.assets.mat("M.mushCap"))
		cap.scale = Vector3(w * 2.2, w * 0.7, w * 2.0)
		cap.position.y = h
		g.add_child(cap)
		return g
	var mat: Material = rock_mat_for_world()
	if gm == "lava":
		mat = M.assets.mat("M.rock2")
	var main := _mesh_node(spire_mesh(), mat)
	main.scale = Vector3(w * rng.randf_range(0.9, 1.2), h * 1.12, w * rng.randf_range(0.8, 1.1))
	main.rotation = Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(0, TAU), rng.randf_range(-0.06, 0.06))
	main.position.y = h * 0.44
	g.add_child(main)
	# kleinere Nachbarnadeln am Fuß, unregelmäßig verteilt
	for k in rng.randi_range(1, 3):
		var sm := _mesh_node(spire_mesh(), mat)
		var hh := h * rng.randf_range(0.2, 0.45)
		sm.scale = Vector3(w * 0.5, hh, w * 0.45)
		sm.rotation = Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0, TAU), rng.randf_range(-0.25, 0.25))
		var a := rng.randf_range(0, TAU)
		sm.position = Vector3(cos(a) * w * 0.7, hh * 0.4, sin(a) * w * 0.7)
		g.add_child(sm)
	if gm == "ice":
		for k in 4:
			var ic := _mesh_node(_crystal_mesh(), M.assets.mat("M2.ice"))
			ic.scale = Vector3(1.2, rng.randf_range(3, 7), 1.2)
			ic.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
			ic.position = Vector3(rng.randf_range(-w, w) * 0.6, rng.randf_range(0, h * 0.6), rng.randf_range(-w, w) * 0.6)
			g.add_child(ic)
	elif gm == "lava":
		var gl: Node3D = M.assets.glow(Color(1.0, 0.4, 0.08), w * 1.8, 0.45)
		gl.position.y = 1.5
		g.add_child(gl)
	elif pn == "stack":
		var sp2 := SphereMesh.new()
		sp2.radius = 0.5
		sp2.height = 1.0
		var top := _mesh_node(sp2, M.assets.mat("M.grass") if M.assets.info.has("M.grass") else _unshaded(Color(0.25, 0.55, 0.25)))
		top.scale = Vector3(w * 1.6, w * 0.4, w * 1.5)
		top.position.y = h * 0.98
		g.add_child(top)
	elif pn == "dune":
		# Felsenhut: harte Deckplatte auf der Sandsteinnadel
		var sp3 := SphereMesh.new()
		sp3.radius = 0.5
		sp3.height = 1.0
		var hat := _mesh_node(sp3, M.assets.mat("M.rock2"))
		hat.scale = Vector3(w * 1.7, w * 0.55, w * 1.5)
		hat.position.y = h * 0.97
		g.add_child(hat)
	return g


## Auswüchse auf dem Tunnel-Asteroiden je Welt (Kristalle, Smaragde, Blitzableiter-Spitzen, Glutstellen …)
func _asteroid_spikes(kind: String, s0: float, ln: float, outer: Callable, crack: Color) -> void:
	if kind == "":
		return
	for k in int(ln / 9.0):
		var s := s0 + rng.randf_range(15.0, ln - 15.0)
		var a := rng.randf_range(0, TAU)
		var p: Vector2 = outer.call(a, s)
		var dir := p.normalized()
		var tr: Transform3D = M.frame(s)
		var up: Vector3 = (tr.basis.x * dir.x + tr.basis.y * dir.y).normalized()
		var sd2 := up.cross(-tr.basis.z).normalized()
		var bas := Basis(sd2, up, sd2.cross(up)).orthonormalized()
		var g := Node3D.new()
		match kind:
			"crys", "emer":
				var cm: Material = M.assets.mat("M2.crysG") if kind == "emer" else M.assets.mat("M2.crysA" if rng.randf() < 0.5 else "M2.crysB")
				for j in rng.randi_range(2, 5):
					var c := _mesh_node(_crystal_mesh(), cm)
					var h := rng.randf_range(5, 16)
					c.basis = Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, 6), rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3(rng.randf_range(1.5, 3.0), h, rng.randf_range(1.5, 3.0)))
					c.position = Vector3(rng.randf_range(-3, 3), h * 0.35, rng.randf_range(-3, 3))
					g.add_child(c)
				g.add_child(M.assets.glow(crack, 12.0, 0.35))
			"rods":
				var r := _mesh_node(_crystal_mesh(), M.assets.mat("M.rock2"))
				r.scale = Vector3(1.6, rng.randf_range(10, 22), 1.6)
				r.position.y = r.scale.y * 0.4
				g.add_child(r)
				var gl: Node3D = M.assets.glow(crack, 6.0, 0.7)
				gl.position.y = r.scale.y * 0.85
				g.add_child(gl)
			"void":
				if rng.randf() < 0.5:
					var gl2: Node3D = M.assets.glow(crack, rng.randf_range(16, 30), 0.3)
					g.add_child(gl2)
			"glow":
				var gl3: Node3D = M.assets.glow(crack, rng.randf_range(6, 11), 0.18)
				g.add_child(gl3)
		g.transform = Transform3D(bas, tr.origin + tr.basis.x * p.x + tr.basis.y * p.y - up * 1.5)
		_add_static(g, s + 30.0, s - 30.0)


## durchgehender, unregelmäßiger Felsgrat (Trennwand der Weggabelung), entlang -z, Länge L
func divider_wall(L: float, hw: float, y0: float, y1: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NZ := 24
	var NP := 12
	var sd := rng.randf_range(0, 99)
	var prof := func(i: int, j: int) -> Vector3:
		var z := -float(i) / NZ * L
		var e := minf(float(i), float(NZ - i)) / 3.0
		var endk := clampf(e, 0.25, 1.0)
		var u := float(j) / NP
		# Querschnitt: links hoch, über den Grat, rechts runter
		var a := u * PI
		var w := hw * (1.0 + 0.45 * N2(z, 0, 0, 0.06, sd)) * endk
		var crest := (y1 - y0) * (0.75 + 0.35 * N2(z, 1, 0, 0.04, sd + 3.0)) * (0.6 + 0.4 * endk)
		var x := -cos(a) * w * (1.0 + 0.25 * N2(z, u * 5.0, 0, 0.3, sd + 5.0))
		var y := y0 + sin(a) * crest + absf(N2(z, u * 3.0, 0, 0.15, sd + 7.0)) * 3.0 * sin(a)
		return Vector3(x, y, z)
	for i in NZ:
		for j in NP:
			var A: Vector3 = prof.call(i, j)
			var B: Vector3 = prof.call(i, j + 1)
			var C: Vector3 = prof.call(i + 1, j)
			var D: Vector3 = prof.call(i + 1, j + 1)
			for v in [A, C, B, B, C, D]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m2: Material = mat
	if mat is StandardMaterial3D:
		m2 = (mat as StandardMaterial3D).duplicate()
		(m2 as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m2
	return mi


## Farbe der Durchflug-Felsen je Welt
func massif_col(x: float, y: float, s: float, sd: float) -> Color:
	var gm := str(HW.get("gmat", ""))
	if gm == "ice":
		# Eisfels: weiß-blau, tiefblaue Spalten
		var n := N2(x, y, s, 0.06, sd + 3.0)
		var c := Color(0.82, 0.92, 1.0).lerp(Color(0.55, 0.75, 0.95), clampf(n * 0.8 + 0.3, 0.0, 1.0))
		if absf(N2(x, y, s, 0.05, sd + 9.0)) < 0.06:
			c = Color(0.15, 0.4, 0.75)
		return c
	if gm == "lava":
		# Lavafels: schwarzer Basalt mit glühenden Rissen
		var c2 := Color(0.065, 0.055, 0.055).lerp(Color(0.14, 0.1, 0.09), N2(x, y, s, 0.08, sd) * 0.5 + 0.5)
		var v := absf(N2(x, y, s, 0.045, sd + 17.0))
		if v < 0.03:
			c2 = Color(1.0, 0.36, 0.04).lerp(Color(1.0, 0.75, 0.3), 1.0 - v / 0.03)
		return c2
	return terr_col(x, y, s, sd)

var _mass_mats := {}
func massif_mat(inner: bool) -> Material:
	var key := "i" if inner else "o"
	if _mass_mats.has(key):
		return _mass_mats[key]
	var gm := str(HW.get("gmat", ""))
	var m: Material
	if gm == "lava":
		var sm := ShaderMaterial.new()
		sm.shader = load("res://tunnel2.gdshader") if not inner else load("res://tunnel.gdshader")
		sm.set_shader_parameter("glow", 1.1)
		sm.set_shader_parameter("rough", 0.75)
		sm.set_shader_parameter("detail", M.assets.tex("T_rock_map"))
		m = sm
	elif gm == "ice":
		var im := StandardMaterial3D.new()
		im.vertex_color_use_as_albedo = true
		im.roughness = 0.15
		im.metallic = 0.1
		im.metallic_specular = 0.9
		im.rim_enabled = true
		im.rim = 0.5
		im.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		im.specular_mode = BaseMaterial3D.SPECULAR_TOON
		im.cull_mode = BaseMaterial3D.CULL_BACK if inner else BaseMaterial3D.CULL_DISABLED
		var nt: Texture2D = M.assets.normal_from_bump("T_rock_bump", 1.5)
		if nt != null:
			im.normal_enabled = true
			im.normal_texture = nt
			im.normal_scale = 0.5
			im.uv1_triplanar = true
			im.uv1_world_triplanar = true
			im.uv1_scale = Vector3.ONE * 0.06
		m = im
	else:
		m = _terr_mat_in() if inner else terr_mat()
	_mass_mats[key] = m
	return m

## Weltmerkmal am Durchflug-Felsen
func _massif_deco(s: float, D: float, hx: float, hy: float, rx: float, ry: float, top: float, outer: Callable) -> void:
	var gm := str(HW.get("gmat", ""))
	var pn := str(HW.get("pano", ""))
	var tr: Transform3D = M.frame(s)
	if gm == "ice":
		# Eiszapfen am Bogen und Eiskristalle obendrauf
		for k in rng.randi_range(6, 11):
			var x := hx + rng.randf_range(-rx * 0.8, rx * 0.8)
			var y := hy + ry * sqrt(maxf(0.0, 1.0 - pow((x - hx) / rx, 2.0))) * 0.95
			var h := rng.randf_range(1.5, 4.5)
			var ic := _mesh_node(_crystal_mesh(), M.assets.mat("M2.ice"))
			var zz := rng.randf_range(-D * 0.4, D * 0.4)
			var t2: Transform3D = M.frame(s + zz)
			ic.transform = Transform3D(t2.basis * Basis.from_euler(Vector3(PI, 0, 0)) * Basis.from_scale(Vector3(0.9, h, 0.9)), t2.origin + t2.basis.x * x + t2.basis.y * (y - h * 0.45))
			_add_static(ic, s + 20.0, s - 20.0)
		for k in rng.randi_range(3, 6):
			var a := rng.randf_range(0.4, PI - 0.4)
			var p: Vector2 = outer.call(a, s)
			var cr := _mesh_node(_crystal_mesh(), M.assets.mat("M2.ice"))
			var h2 := rng.randf_range(4.0, 10.0)
			cr.transform = Transform3D(tr.basis * Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))) * Basis.from_scale(Vector3(2.0, h2, 2.0)), tr.origin + tr.basis.x * p.x + tr.basis.y * (p.y + h2 * 0.3))
			_add_static(cr, s + 20.0, s - 20.0)
	elif gm == "lava":
		# Lava tropft aus dem Bogen, Glut am Fuß
		var gl: Node3D = M.assets.glow(Color(1.0, 0.42, 0.08), rx * 2.6, 0.45)
		gl.global_transform = Transform3D(Basis(), tr.origin + tr.basis.x * hx + tr.basis.y * (hy - ry))
		_add_static(gl, s + 10.0, s - 10.0)
		for k in 3:
			var x2 := hx + rng.randf_range(-rx * 0.6, rx * 0.6)
			var g2: Node3D = M.assets.glow(Color(1.0, 0.55, 0.15), rng.randf_range(2.5, 4.0), 0.8)
			g2.global_transform = Transform3D(Basis(), tr.origin + tr.basis.x * x2 + tr.basis.y * (hy + ry * 0.85))
			_add_static(g2, s + 10.0, s - 10.0)
	elif pn == "stack" or gm == "fungus":
		# grüne Kuppe (Meeresbogen) bzw. Pilze obendrauf
		for k in rng.randi_range(3, 6):
			var a2 := rng.randf_range(0.5, PI - 0.5)
			var p2: Vector2 = outer.call(a2, s + rng.randf_range(-D * 0.3, D * 0.3))
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			var bush := _mesh_node(sp, M.assets.mat("M.mushCap") if gm == "fungus" else _unshaded(Color(0.2, 0.45, 0.2)))
			if gm != "fungus":
				var bm := StandardMaterial3D.new()
				bm.albedo_color = Color(0.22, 0.5, 0.22)
				bm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				bush.material_override = bm
			var r := rng.randf_range(3.0, 6.0)
			bush.scale = Vector3(r * 1.6, r * 0.6, r * 1.4)
			bush.global_transform = Transform3D(tr.basis * Basis.from_scale(bush.scale), tr.origin + tr.basis.x * p2.x + tr.basis.y * (p2.y - 0.5))
			_add_static(bush, s + 20.0, s - 20.0)
