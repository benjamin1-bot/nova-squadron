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
var ground_mat: StandardMaterial3D
var water_mat: StandardMaterial3D
var lava_mat: StandardMaterial3D
var grid_mat: StandardMaterial3D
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
	_make_mats()
	next_ground = M.s - 40.0
	next_decor = M.s + 15.0
	next_pillar = M.s + 250.0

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

func vnoise(x: float, y: float, z: float) -> float:
	var xi := int(floorf(x))
	var yi := int(floorf(y))
	var zi := int(floorf(z))
	var xf := x - xi
	var yf := y - yi
	var zf := z - zi
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var w := zf * zf * (3.0 - 2.0 * zf)
	var a := lerpf(lerpf(hash3(xi, yi, zi), hash3(xi + 1, yi, zi), u), lerpf(hash3(xi, yi + 1, zi), hash3(xi + 1, yi + 1, zi), u), v)
	var b := lerpf(lerpf(hash3(xi, yi, zi + 1), hash3(xi + 1, yi, zi + 1), u), lerpf(hash3(xi, yi + 1, zi + 1), hash3(xi + 1, yi + 1, zi + 1), u), v)
	return lerpf(a, b, w)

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
func _from_lib(kind: String, s: float) -> void:
	var lst: Array = by_kind[kind]
	if lst.is_empty() or lib_scene == null:
		return
	var i: int = lst[rng.randi() % lst.size()]
	var r: Dictionary = recs[i]
	var src := lib_scene.get_node_or_null("P_%d" % i)
	if src == null:
		return
	var n: Node3D = src.duplicate()
	var x: float = r.x
	var y: float = r.dy
	if sf != null:
		y += ground_y(x, s)
	var tr: Transform3D = M.frame(s)
	var rot: Array = r.rot
	var b := Basis.from_euler(Vector3(rot[0], rot[1], rot[2]), EULER_ORDER_XYZ)
	n.transform = Transform3D(tr.basis * b * n.transform.basis, tr.origin + tr.basis.x * x + tr.basis.y * y)
	var ln: float = float(r.get("len", 0.0))
	_add_static(n, s + ln + 30.0, s - 30.0)

func spawn_decor(s: float) -> void:
	if sf == null:
		_from_lib("d", s)
		return
	_from_lib("g", s)
	if HW.has("decor") and not M.get("calm_decor"):
		for k in 2:
			_from_lib("g", s + rng.randf_range(-3, 3))
	if float(sf.get("canyon", 0.0)) >= 0.5 and (str(HW.get("gmat", "")) != "fungus" or rng.randf() < 0.3):
		_from_lib("w", s)

func in_tunnel(sv: float) -> bool:
	return not M._in_tunnel(sv).is_empty()

func update(_dt: float) -> void:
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
	while next_decor < ahead:
		if not in_tunnel(next_decor):
			spawn_decor(next_decor)
		next_decor += rng.randf_range(4.0, 9.0)
	for i in range(statics.size() - 1, -1, -1):
		var st: Dictionary = statics[i]
		if st.s < M.s - 60.0:
			(st.node as Node).queue_free()
			statics.remove_at(i)
		else:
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

func pal_col(pal: Dictionary, e: float, n1: float, n2: float) -> Color:
	var c := col(pal.base).lerp(col(pal.base2), n1 * 0.5 + 0.5)
	c = c.lerp(col(pal.mid), _smq(0.22, 0.38, e) * 0.6)
	var ca := col(pal.rock).lerp(col(pal.rock2), n2 * 0.5 + 0.5)
	c = c.lerp(ca, _smq(0.34, 0.6, e))
	if float(pal.snowH) < 200.0:
		c = c.lerp(col(pal.snow), _smq(0.82, 0.97, e))
	return c

var bore_mat: StandardMaterial3D
func _bore_mat() -> StandardMaterial3D:
	if bore_mat == null:
		bore_mat = StandardMaterial3D.new()
		bore_mat.vertex_color_use_as_albedo = true
		bore_mat.roughness = 0.9
		bore_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		bore_mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
		bore_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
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
		var r1 := mini(NR, r0 + 22)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for r in range(r0, r1):
			var sa: float = ring_s.call(r)
			var sb: float = ring_s.call(r + 1)
			for k in SEG:
				var k2 := (k + 1) % SEG
				var aa := k * TAU / SEG
				var ab := k2 * TAU / SEG
				var a: Vector2 = inner.call(aa, sa)
				var b: Vector2 = inner.call(ab, sa)
				var c: Vector2 = inner.call(aa, sb)
				var d: Vector2 = inner.call(ab, sb)
				_q(st, [a, sa], [b, sa], [c, sb], [d, sb], ci)
				var A: Vector2 = outer.call(aa, sa)
				var Bo: Vector2 = outer.call(ab, sa)
				var C: Vector2 = outer.call(aa, sb)
				var D: Vector2 = outer.call(ab, sb)
				_q(st, [Bo, sa], [A, sa], [D, sb], [C, sb], co)
		st.generate_normals()
		var mi := _mesh_node(st.commit(), mat)
		_add_static(mi, ring_s.call(r1) + 20.0, ring_s.call(r0) - 70.0)
		r0 = r1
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
	var hx := cx + rng.randf_range(-W * 0.18, W * 0.18)
	var hy := rng.randf_range(-BY * 0.35, BY * 0.4)
	var pal: Dictionary = MPAL[pal_key()]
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
		return Vector2(x, maxf(y, gy - 12.0))
	var col_out := func(x: float, y: float, ss: float) -> Color:
		return pal_col(pal, (y - gy) / (Hm * 1.1) + N2(x, y * 1.5, ss, 0.05, sd + 7.0) * 0.18, N2(x, ss, 0, 0.05, sd + 9.0), N2(x, y, ss, 0.12, sd + 11.0))
	var col_in := func(x: float, y: float, ss: float) -> Color:
		var c: Color = col_out.call(x, y, ss)
		return Color(c.r * 0.72, c.g * 0.72, c.b * 0.72)
	bore_body({"s0": s - D / 2.0, "len": D, "inner": inner, "outer": outer, "col_in": col_in, "col_out": col_out, "sd": sd, "seg": 32, "step": 3.0, "lip": 2.5, "nl": 6})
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
