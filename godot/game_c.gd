extends "res://game_f.gd"
## Strang C: Bonus-Ringe, Laserzäune, Energiekristall-Büschel, Gittertore, Warp-Tor am Weltende,
## Schrottfelder und Korallen-Riffe – jeweils im Look der Welt, Varianten wechseln sich ab.

var next_ring := 0.0
var next_fence := 0.0
var next_grid := 0.0
var next_scrap := 0.0
var next_reef := 0.0
var crys_t := 6.0
var feat_until := 0.0        # bis hierhin ist die Strecke durch ein Objekt belegt
var rings: Array = []        # {s, x, y, R, node, glow, set, done}
var fences: Array = []       # {s, beams:[{a,b,on,...}], t, done, mode}
var ggates: Array = []       # {s, bars:[node], open, opening, cores, done, ow, oh}
var last_var := {}           # Art -> letzte Variante (keine Wiederholung)
var _cmats := {}

const REEF_WORLDS := ["KRISTALLNEBEL", "SMARAGDGÜRTEL", "GEWITTERNEBEL", "EREIGNISHORIZONT", "ASTEROIDENGÜRTEL KEPLER"]
const SCRAP_WORLDS := ["SCHIFFSFRIEDHOF", "ORBITALSTATION ORION", "ASTEROIDENGÜRTEL KEPLER"]

func setup(main) -> void:
	super.setup(main)
	var a := 0.0 if M.autotest else 1.0
	next_ring = M.s + 300.0 * a + 40.0
	next_fence = M.s + 700.0 * a + 140.0
	next_grid = M.s + 1300.0 * a + 250.0
	next_scrap = M.s + 900.0 * a + 360.0
	if M.has_meta("cshot"):
		crys_t = 1.0

# ---------------------------------------------------------------- Weltstil
func sty() -> String:
	match str(M.W.name):
		"GEFRORENER OZEAN NIFL": return "ice"
		"LAVAPLANET SURTR": return "lava"
		"KRISTALLNEBEL": return "crys"
		"OZEANWELT THALASSA": return "ocean"
		"PILZWALD MYKOS": return "fungus"
		"WÜSTENPLANET ARRAKON": return "desert"
		"SMARAGDGÜRTEL": return "emer"
		"SCHIFFSFRIEDHOF": return "wreck"
		"ORBITALSTATION ORION": return "station"
		"GEWITTERNEBEL": return "storm"
		"NEONSTADT VEGA-9": return "neon"
		"EREIGNISHORIZONT": return "void"
		"SONNENKORONA HELIOS": return "sun"
	return "rock"

func accent() -> Color:
	match sty():
		"ice": return Color(0.55, 0.85, 1.0)
		"lava": return Color(1.0, 0.45, 0.1)
		"crys": return Color(0.8, 0.45, 1.0)
		"ocean": return Color(0.3, 1.0, 0.85)
		"fungus": return Color(0.4, 1.0, 0.75)
		"desert": return Color(1.0, 0.75, 0.35)
		"emer": return Color(0.3, 1.0, 0.5)
		"wreck": return Color(1.0, 0.6, 0.2)
		"station": return Color(0.3, 0.7, 1.0)
		"storm": return Color(0.55, 0.8, 1.0)
		"neon": return Color(1.0, 0.25, 0.8)
		"void": return Color(0.7, 0.35, 1.0)
		"sun": return Color(1.0, 0.75, 0.2)
	return Color(0.6, 1.0, 0.35)

## festes Baumaterial der Welt
func solid() -> Material:
	var k := sty()
	if _cmats.has(k):
		return _cmats[k]
	var m: Material
	match k:
		"ice": m = pbr(Color(0.78, 0.9, 1.0), 0.1, 0.12, Color(0.3, 0.6, 1.0), 0.25)
		"lava": m = pbr(Color(0.08, 0.065, 0.06), 0.1, 0.9)
		"ocean": m = pbr(Color(0.92, 0.45, 0.42), 0.0, 0.7)
		"desert": m = pbr(Color(0.8, 0.56, 0.33), 0.0, 0.95)
		"fungus": m = pbr(Color(0.85, 0.8, 0.72), 0.0, 0.8)
		"crys": m = pbr(Color(0.45, 0.25, 0.6), 0.3, 0.2, Color(0.5, 0.2, 0.8), 0.4)
		"emer": m = pbr(Color(0.15, 0.4, 0.22), 0.3, 0.25, Color(0.1, 0.6, 0.25), 0.4)
		"wreck": m = rust_mat
		"station": m = station_mat
		"storm": m = pbr(Color(0.35, 0.37, 0.45), 0.8, 0.35)
		"neon": m = pbr(Color(0.1, 0.1, 0.13), 0.8, 0.3)
		"void": m = pbr(Color(0.1, 0.06, 0.14), 0.6, 0.3)
		"sun": m = pbr(Color(0.9, 0.7, 0.3), 0.9, 0.3)
		_: m = pbr(Color(0.7, 0.72, 0.75), 0.7, 0.35)
	_cmats[k] = m
	return m

func dark() -> Material:
	return mats.get("eDark", wreck_mat)

## Variante wählen, die nicht der letzten entspricht
func pick_var(kind: String, opts: Array) -> String:
	var o := opts.duplicate()
	if o.size() > 1 and last_var.has(kind):
		o.erase(last_var[kind])
	var v: String = pick(o)
	last_var[kind] = v
	return v

func _free(sv: float, ln: float) -> bool:
	if sv < feat_until or M._near_tunnel(sv, ln + 60.0):
		return false
	if M.W.has("city"):
		return false
	return true

func _claim(sv: float, ln: float) -> void:
	feat_until = sv + ln + 120.0

# ---------------------------------------------------------------- Hauptschleife
func update(dt: float) -> void:
	super.update(dt)
	_upd_rings(dt)
	_upd_fences(dt)
	_upd_ggates(dt)
	_cshot_step()
	if state != "play" or passage != null or warp_t >= 0:
		return
	if boss != null:
		if REEF_WORLDS.has(str(M.W.name)) and M.s > next_reef:
			next_reef = M.s + rand(45, 75)
			_reef_cluster(M.s + 420.0)
		return
	var ahead: float = M.s + 260.0
	if M.s > next_ring and _free(ahead, 160.0):
		next_ring = M.s + rand(900, 1500)
		spawn_ring_set(ahead)
	elif M.s > next_fence and wave >= (0 if M.autotest else 1) and _free(ahead, 40.0):
		next_fence = M.s + rand(1100, 1700)
		spawn_fence(ahead)
	elif M.s > next_grid and wave >= (0 if M.autotest else 2) and _free(ahead, 30.0):
		next_grid = M.s + rand(1600, 2400)
		spawn_grid_gate(ahead)
	elif SCRAP_WORLDS.has(str(M.W.name)) and M.s > next_scrap and _free(ahead, 180.0):
		next_scrap = M.s + rand(1300, 2000)
		spawn_scrap(ahead, 180.0)
	crys_t -= dt
	if crys_t <= 0.0:
		crys_t = rand(5.0, 9.0)
		if M._in_tunnel(M.s + 260.0).is_empty():
			spawn_crys_bush()

# ================================================================ 1. Bonus-Ringe
func ring_node(R: float) -> Node3D:
	var g := Node3D.new()
	var ac := accent()
	var k := sty()
	var tube := 0.45
	match k:
		"desert":
			# Sandstein-Ring aus gemauerten Blöcken
			for i in 9:
				var a := i / 9.0 * TAU
				g.add_child(mk("box", solid(), R * 0.72, 1.4, 1.6, cos(a) * R, sin(a) * R, 0, 0, 0, a + PI / 2))
				g.add_child(mk("box", dark(), R * 0.74, 0.25, 1.65, cos(a) * (R + 0.35), sin(a) * (R + 0.35), 0, 0, 0, a + PI / 2))
		"crys", "emer":
			g.add_child(torus(R, 0.25, TAU, dark(), 36, 6))
			for i in 11:
				var a := i / 11.0 * TAU + rand(-0.1, 0.1)
				var c := mk("cone4", bm(ac, 1.8), 0.7, rand(1.6, 2.8), 0.7, cos(a) * R, sin(a) * R, 0, 0, 0, a - PI / 2 + rand(-0.3, 0.3))
				g.add_child(c)
		"fungus":
			g.add_child(torus(R, 0.3, TAU, solid(), 36, 6))
			for i in 7:
				var a := i / 7.0 * TAU + rand(-0.2, 0.2)
				var cap := mk("sphere", M.assets.mat("M.mushCap"), rand(0.9, 1.4), 0.45, rand(0.9, 1.4), cos(a) * (R + 0.4), sin(a) * (R + 0.4), 0, 0, 0, a - PI / 2)
				g.add_child(cap)
		"neon":
			g.add_child(torus(R, 0.18, TAU, bm(ac, 3.0), 48, 6))
			g.add_child(torus(R + 0.9, 0.12, TAU, bm(Color(0.25, 0.9, 1.0), 3.0), 48, 6))
			tube = 0.2
		_:
			g.add_child(torus(R, tube, TAU, solid(), 40, 8))
			g.add_child(torus(R - 0.35, 0.14, TAU, bm(ac, 2.2), 40, 6))
			match k:
				"ice":
					for i in 10:
						var a := i / 10.0 * TAU + rand(-0.15, 0.15)
						g.add_child(mk("cone", solid(), 0.5, rand(1.2, 2.6), 0.5, cos(a) * (R + 1.0), sin(a) * (R + 1.0), 0, 0, 0, a - PI / 2))
				"ocean":
					for i in 12:
						var a := i / 12.0 * TAU + rand(-0.2, 0.2)
						var cc: Color = pick([Color(1.0, 0.5, 0.45), Color(1.0, 0.8, 0.3), Color(0.9, 0.35, 0.6)])
						g.add_child(mk("sphere", pbr(cc, 0.0, 0.7), rand(0.35, 0.7), rand(0.35, 0.9), rand(0.35, 0.7), cos(a) * (R + 0.4), sin(a) * (R + 0.4), rand(-0.3, 0.3)))
				"lava":
					for i in 6:
						var a := i / 6.0 * TAU + rand(-0.3, 0.3)
						var gl := glow(ac, rand(1.5, 2.5), 0.7)
						gl.position = Vector3(cos(a) * R, sin(a) * R, 0.6)
						g.add_child(gl)
				_:
					for i in 4:
						var a := i / 4.0 * TAU + PI / 4
						g.add_child(mk("box", dark(), 1.6, 1.0, 1.4, cos(a) * R, sin(a) * R, 0, 0, 0, a))
					for i in 8:
						var a := i / 8.0 * TAU
						var gl := glow(ac, 1.2, 0.9)
						gl.position = Vector3(cos(a) * (R + 0.5), sin(a) * (R + 0.5), 0.5)
						g.add_child(gl)
	var halo := glow(ac, R * 2.6, 0.12)
	g.add_child(halo)
	g.set_meta("halo", halo)
	return g

func spawn_ring_set(s0: float) -> void:
	var n := rng.randi_range(4, 7)
	var pat := pick_var("ring", ["bogen", "welle", "spirale", "s_kurve", "steigung"])
	var R := rand(4.6, 6.0)
	var cx := rand(-BX * 0.4, BX * 0.4)
	var cy := rand(-BY * 0.3, BY * 0.3)
	var dir := -1.0 if rng.randf() < 0.5 else 1.0
	var gap := rand(22.0, 30.0)
	var cset := {"n": n, "got": 0}
	for i in n:
		var t := float(i) / maxf(1.0, n - 1.0)
		var x := 0.0
		var y := 0.0
		match pat:
			"bogen":
				x = cx + dir * (t - 0.5) * BX * 1.1
				y = cy + sin(t * PI) * BY * 0.55 - BY * 0.2
			"welle":
				x = cx + sin(t * TAU * 1.2) * BX * 0.45
				y = cy + cos(t * TAU * 0.8) * BY * 0.25
			"spirale":
				x = cx * 0.4 + cos(t * TAU * 1.1) * BX * 0.42
				y = cy * 0.4 + sin(t * TAU * 1.1) * BY * 0.42
			"s_kurve":
				x = dir * sin((t - 0.5) * PI) * BX * 0.55
				y = cy + sin(t * TAU) * BY * 0.2
			_:
				x = cx + dir * sin(t * PI * 0.8) * BX * 0.3
				y = -BY * 0.55 + t * BY * 1.1
		x = clampf(x, -BX + R * 0.5, BX - R * 0.5)
		y = clampf(y, -BY + R * 0.4, BY - R * 0.4)
		var ss := s0 + i * gap
		var g := ring_node(R)
		var tr: Transform3D = M.frame(ss)
		M.add_child(g)
		g.global_transform = Transform3D(tr.basis * Basis.from_euler(Vector3(rand(-0.12, 0.12), rand(-0.12, 0.12), rand(0, TAU))), tr.origin + tr.basis.x * x + tr.basis.y * y)
		rings.append({"s": ss, "x": x, "y": y, "R": R, "node": g, "set": cset, "done": false, "pop": 0.0})
	_claim(s0, n * gap)
	if not seen.has("rings"):
		seen["rings"] = true
		toast("BONUS-RINGE – DURCHFLIEGEN!", accent())

func _upd_rings(dt: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		var r: Dictionary = rings[i]
		var g: Node3D = r.node
		if r.pop > 0.0:
			r.pop += dt
			g.scale = Vector3.ONE * (1.0 + r.pop * 2.5)
			var h: Node3D = g.get_meta("halo")
			h.scale = Vector3.ONE * r.R * 2.6 * (1.0 + r.pop * 4.0)
			if r.pop > 0.35:
				g.queue_free()
				rings.remove_at(i)
			continue
		if not r.done and state == "play" and M.s >= r.s:
			r.done = true
			var d: float = Vector2(M.ship_x - r.x, M.ship_y - r.y).length()
			if d < r.R - 0.4:
				r.set.got += 1
				r.pop = 0.01
				add_score(100 * int(r.set.got) * mult)
				M.audio.sfx("cube", -4.0, 0.1)
				sparks(g.global_position, accent(), 14)
				if r.set.got == r.set.n:
					M.hull = minf(100.0, M.hull + 10.0)
					give_crystals(2)
					add_score(1500)
					toast("ALLE RINGE! +1500 · +10 HÜLLE · ◆2", accent())
		if r.s < M.s - 30.0 and r.pop <= 0.0:
			g.queue_free()
			rings.remove_at(i)

# ================================================================ 2. Laserzäune
func _mast(h: float) -> Node3D:
	var g := Node3D.new()
	var ac := accent()
	match sty():
		"ice":
			g.add_child(mk("box", solid(), 2.2, h, 2.2, 0, h / 2, 0, 0, 0.3, 0.04))
			g.add_child(mk("cone", solid(), 2.4, 3.0, 2.4, 0, h + 1.4, 0))
		"lava":
			g.add_child(mk("cyl", solid(), 2.6, h, 2.6, 0, h / 2, 0))
			for k in 3:
				var gl := glow(ac, 2.0, 0.6)
				gl.position = Vector3(0, h * (0.25 + k * 0.3), 1.4)
				g.add_child(gl)
		"ocean":
			g.add_child(mk("cyl", M.world.rock_mat_for_world() if M.world != null else solid(), 2.6, h, 2.2, 0, h / 2, 0))
			for k in 4:
				g.add_child(mk("sphere", solid(), rand(0.4, 0.8), rand(0.4, 0.8), rand(0.4, 0.8), rand(-1.2, 1.2), rand(1, h), 1.0))
		"desert":
			g.add_child(mk("box", solid(), 2.6, h, 2.6, 0, h / 2, 0))
			g.add_child(mk("cone4", solid(), 3.2, 3.2, 3.2, 0, h + 1.5, 0, 0, PI / 4, 0))
		"fungus":
			g.add_child(mk("cyl", M.assets.mat("M2.fungus"), 1.6, h, 1.6, 0, h / 2, 0))
			g.add_child(mk("sphere", M.assets.mat("M.mushCap"), 2.6, 1.0, 2.6, 0, h, 0))
		"neon":
			g.add_child(mk("box", solid(), 1.6, h, 1.6, 0, h / 2, 0))
			g.add_child(mk("box", bm(ac, 3.0), 0.3, h * 0.9, 1.7, 0.7, h / 2, 0))
		_:
			g.add_child(mk("box", solid(), 1.8, h, 1.8, 0, h / 2, 0))
			g.add_child(mk("box", dark(), 2.4, 1.2, 2.4, 0, h * 0.2, 0))
			g.add_child(mk("box", dark(), 2.4, 1.2, 2.4, 0, h * 0.8, 0))
	return g

func spawn_fence(sv: float) -> void:
	var f := {"s": sv, "t": 0.0, "beams": [], "done": false, "z": -999.0}
	var mode := pick_var("fence", ["luecke_unten", "luecke_oben", "luecke_mitte", "schwenk", "blink", "senkrecht"])
	f.mode = mode
	var col := accent().lerp(Color(0.4, 0.7, 1.0), 0.35)
	var X := BX + 4.0
	var bot := -BY - 3.0
	var top := BY + 3.0
	if M.W.planet:
		bot = ground_y(0, sv) + 1.0
	var vertical := mode == "senkrecht"
	# Masten
	if vertical:
		for sy in [-1.0, 1.0]:
			var m := _mast(2.0 * X)
			stat(m, sv, -X, (BY + 4.0) * sy, Vector3(0, 0, -PI / 2), 40.0)
	else:
		for sx in [-1.0, 1.0]:
			var h := top - bot + 3.0
			var m := _mast(h)
			stat(m, sv + rand(-1.5, 1.5), sx * X, bot, Vector3(0, rand(-0.3, 0.3), 0), 40.0)
	# Strahlen: Lücke ~ 1/3 des Flugbereichs
	var gap_c := 0.0
	match mode:
		"luecke_unten": gap_c = -BY * 0.55
		"luecke_oben": gap_c = BY * 0.55
		"luecke_mitte", "blink": gap_c = rand(-BY * 0.3, BY * 0.3)
		"senkrecht": gap_c = rand(-BX * 0.5, BX * 0.5)
		_: gap_c = 0.0
	var span := (2.0 * BX) if vertical else (top - bot)
	var lo := -BX if vertical else bot
	var gw := (BX * 0.62) if vertical else (BY * 0.6)
	var nb := 7 if vertical else 6
	for i in nb:
		var p := lo + (i + 0.5) / nb * span
		if absf(p - gap_c) < gw * 0.5 and mode != "schwenk":
			continue
		var o := MeshInstance3D.new()
		o.mesh = shapes.cyl
		o.material_override = glow_line_mat(col)
		var ii := MeshInstance3D.new()
		ii.mesh = shapes.cyl
		var im := glow_line_mat(col.lerp(Color.WHITE, 0.6))
		im.albedo_color.a = 1.0
		ii.material_override = im
		M.add_child(o)
		M.add_child(ii)
		f.beams.append({"p": p, "o": o, "i": ii, "on": true, "ph": i * 0.7})
	f.vertical = vertical
	f.X = X
	f.gap = gap_c
	f.gw = gw
	f.lo = lo
	f.span = span
	fences.append(f)
	_claim(sv, 10.0)
	if not seen.has("fence"):
		seen["fence"] = true
		toast("LASERZAUN – LÜCKE SUCHEN!", col)

func _upd_fences(dt: float) -> void:
	for i in range(fences.size() - 1, -1, -1):
		var f: Dictionary = fences[i]
		f.t += dt
		var pz: float = f.z
		f.z = M.s - f.s
		var far: bool = f.z < -470.0
		var cross: bool = state == "play" and pz < 0 and f.z >= 0 and not f.done
		for b in f.beams:
			var p: float = b.p
			if f.mode == "schwenk":
				# alle Strahlen wandern gemeinsam, die Lücke wandert mit
				p = f.lo + fposmod(b.p - f.lo + f.t * 6.0, f.span)
				b.on = absf(p - (f.lo + fposmod(f.gap - f.lo + f.t * 6.0, f.span))) > f.gw * 0.5
			elif f.mode == "blink":
				b.on = fmod(f.t + b.ph, 2.4) < 1.6
			b.cur = p
			var vis: bool = b.on and not far
			b.o.visible = vis
			b.i.visible = vis
			if vis:
				var a: Vector3
				var c: Vector3
				if f.vertical:
					a = Vector3(p, -BY - 4.0, f.z)
					c = Vector3(p, BY + 4.0, f.z)
				else:
					a = Vector3(-f.X, p, f.z)
					c = Vector3(f.X, p, f.z)
				beam_between(b.o, a, c, 0.3 + 0.05 * sin(time * 30.0))
				beam_between(b.i, a, c, 0.09)
			if cross and b.on:
				var d: float = absf((M.ship_x if f.vertical else M.ship_y) - p)
				if d < 1.3:
					f.done = true
					damage_player(20, true)
					M.audio.sfx("clang", -4.0)
		if f.z > 30.0:
			for b in f.beams:
				b.o.queue_free()
				b.i.queue_free()
			fences.remove_at(i)

# ================================================================ 3. Energiekristall-Büschel
func spawn_crys_bush() -> void:
	var g := Node3D.new()
	var ac := accent()
	var k := sty()
	var base_m: Material = M.assets.mat("M.rock")
	if M.W.planet and M.world != null:
		base_m = M.world.rock_mat_for_world()
	if k == "ice":
		base_m = solid()
	var r := MeshInstance3D.new()
	r.mesh = M.rock_meshes[rng.randi() % M.rock_meshes.size()]
	r.material_override = base_m
	var sc := rand(1.8, 2.8)
	r.scale = Vector3(sc * rand(0.9, 1.3), sc * rand(0.6, 0.9), sc * rand(0.9, 1.3))
	g.add_child(r)
	var cm := bm(ac, 2.0)
	var n := rng.randi_range(5, 9)
	var up := Vector3.UP
	for i in n:
		var v := (up + Vector3(rand(-0.9, 0.9), rand(-0.2, 0.4), rand(-0.9, 0.9))).normalized()
		if not M.W.planet:
			v = Vector3(rand(-1, 1), rand(-1, 1), rand(-1, 1)).normalized()
		var side := v.cross(Vector3(0.3, 0.1, 0.9)).normalized()
		var bas := Basis(side, v, side.cross(v)).orthonormalized()
		var c := MeshInstance3D.new()
		c.mesh = M.world._crystal_mesh() if M.world != null else shapes.cone4
		c.material_override = cm
		var hh := rand(1.6, 3.4)
		c.transform = Transform3D(bas * Basis.from_scale(Vector3(rand(0.6, 1.0), hh, rand(0.6, 1.0))), v * sc * 0.7 + v * hh * 0.45)
		g.add_child(c)
	g.add_child(glow(ac, 7.0, 0.35))
	var e := add_enemy("thrown", g, {"hp": 4.0, "maxhp": 4.0, "radius": 3.2, "score": 120, "collide": 18.0, "env": true, "prop": true, "bs": 1.0})
	e.x = rand(-BX * 0.85, BX * 0.85)
	e.z = -rand(260, 320)
	e.spin = Vector3.ZERO
	if M.W.planet:
		e.y = (M.world.ground_y(e.x, M.s - e.z) if M.world != null else M.GY) - 0.5
	else:
		e.y = rand(-BY * 0.6, BY * 0.6)
		e.spin = Vector3(rand(-0.3, 0.3), rand(-0.3, 0.3), 0)
	e.vz = M.speed
	e.on_kill = func():
		give_crystals(2)
		if is_instance_valid(g):
			sparks(g.global_position, ac, 18)
			pop_txt(g.global_position + Vector3(0, 3, 0), "◆ +2", ac)
	if not seen.has("crysbush"):
		seen["crysbush"] = true
		toast("ENERGIEKRISTALLE – ABSCHIESSEN!", ac)

func pop_txt(p: Vector3, t: String, c: Color) -> void:
	if hud2 != null:
		hud2.pop_at(p, t, c, 26.0, 1.2)

# ================================================================ 4. Gittertore
func spawn_grid_gate(sv: float) -> void:
	var ow := BX + 3.0
	var oh := BY + 3.0
	var ac := accent()
	var v := pick_var("ggate", ["senk", "waag", "diag"])
	var g := Node3D.new()
	var sm := solid()
	var cy := 0.0
	if M.W.planet:
		cy = 0.0
	# Rahmen: dicke Pfosten + Sturz, je nach Welt verziert
	var th := 4.0
	g.add_child(mk("box", sm, th, 2 * oh + 2 * th, 5, -ow - th / 2, 0, 0))
	g.add_child(mk("box", sm, th, 2 * oh + 2 * th, 5, ow + th / 2, 0, 0))
	g.add_child(mk("box", sm, 2 * ow + 2 * th, th, 5, 0, oh + th / 2, 0))
	g.add_child(mk("box", sm, 2 * ow + 2 * th, th, 5, 0, -oh - th / 2, 0))
	if M.W.planet:
		# Pfosten bis zum Boden
		var gy := ground_y(0, sv)
		var hh := absf(-oh - th - gy) + 4.0
		for sx in [-1.0, 1.0]:
			g.add_child(mk("box", sm, th * 0.8, hh, 4, sx * (ow + th / 2), -oh - th - hh / 2 + 1.0, 0))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var gl := glow(ac, 3.0, 0.8)
			gl.position = Vector3(sx * (ow + th / 2), sy * (oh + th / 2), 3.0)
			g.add_child(gl)
	match sty():
		"ice":
			for i in 8:
				g.add_child(mk("cone", sm, 0.8, rand(2, 4), 0.8, rand(-ow, ow), -oh - th - 1.0, 0, PI, 0, 0))
		"ocean", "fungus":
			for i in 6:
				g.add_child(mk("sphere", M.assets.mat("M.mushCap") if sty() == "fungus" else pbr(Color(1.0, 0.5, 0.45), 0, 0.7), rand(0.8, 1.5), rand(0.5, 1.0), rand(0.8, 1.5), rand(-ow, ow), oh + th, 0))
		"desert":
			for i in 5:
				g.add_child(mk("box", dark(), 2 * ow + 2 * th + 0.2, 0.3, 5.1, 0, oh + th * (0.1 + i * 0.2) - th / 2 + 0.5, 0))
	stat(g, sv, 0, cy, Vector3.ZERO, 40.0)
	# leuchtende Stäbe
	var gate := {"s": sv, "bars": [], "open": 0.0, "opening": false, "done": false, "z": -999.0, "v": v, "ow": ow, "oh": oh, "cores": []}
	var bm2 := bm(ac, 2.6)
	var nb := 9 if v != "waag" else 6
	for i in nb:
		var b := MeshInstance3D.new()
		b.mesh = shapes.box
		b.material_override = bm2
		M.add_child(b)
		gate.bars.append({"n": b, "k": (i + 0.5) / nb})
	# Kerne (Schalter) – leuchtende Kugeln an den Pfosten
	for k in 2:
		var cg := Node3D.new()
		cg.add_child(mk("sphere", bm(ac.lerp(Color.WHITE, 0.3), 3.0), 1.3, 1.3, 1.3))
		cg.add_child(mk("cyl", dark(), 2.6, 1.0, 2.6, 0, 0, 0, PI / 2))
		cg.add_child(glow(ac, 6.0, 0.8))
		var e := add_enemy("switch", cg, {"hp": 3.0, "maxhp": 3.0, "radius": 2.6, "score": 150, "collide": 0.0, "env": false})
		e.z = -600.0
		e.on_kill = func():
			if not gate.opening:
				gate.opening = true
				toast("GITTERTOR ÖFFNET SICH", Color(0.5, 1.0, 0.6))
				for c in gate.cores:
					if c.alive:
						c.alive = false
		gate.cores.append(e)
	ggates.append(gate)
	_claim(sv, 10.0)
	if not seen.has("ggate"):
		seen["ggate"] = true
		toast("GITTERTOR – KERNE TREFFEN!", ac)

func _upd_ggates(dt: float) -> void:
	for i in range(ggates.size() - 1, -1, -1):
		var gt: Dictionary = ggates[i]
		var pz: float = gt.z
		gt.z = M.s - gt.s
		if gt.opening:
			gt.open = minf(1.0, gt.open + dt * 1.2)
		var far: bool = gt.z < -470.0
		var ow: float = gt.ow
		var oh: float = gt.oh
		for b in gt.bars:
			var n: MeshInstance3D = b.n
			n.visible = not far and gt.open < 0.98
			if not n.visible:
				continue
			var k: float = b.k
			var tr: Transform3D = M.frame(gt.s)
			var o: float = gt.open
			match gt.v:
				"senk":
					# Stäbe fahren nach oben in den Sturz
					var x := -ow + k * 2.0 * ow
					var hh := 2.0 * oh * (1.0 - o)
					n.global_transform = Transform3D(tr.basis * Basis.from_scale(Vector3(0.5, maxf(0.05, hh), 0.5)), tr.origin + tr.basis.x * x + tr.basis.y * (oh - hh / 2.0))
				"waag":
					var y := -oh + k * 2.0 * oh
					var ww := 2.0 * ow * (1.0 - o)
					var sd := -1.0 if int(k * 6) % 2 == 0 else 1.0
					n.global_transform = Transform3D(tr.basis * Basis.from_scale(Vector3(maxf(0.05, ww), 0.5, 0.5)), tr.origin + tr.basis.x * (sd * (ow - ww / 2.0)) + tr.basis.y * y)
				_:
					# Rautengitter: Stäbe drehen sich beim Öffnen weg
					var x2 := -ow + k * 2.0 * ow
					var b2 := tr.basis * Basis.from_euler(Vector3(0, 0, (0.55 if int(k * 9) % 2 == 0 else -0.55) + o * 1.4)) * Basis.from_scale(Vector3(0.45, 2.0 * oh * 1.15 * (1.0 - o * 0.8), 0.45))
					n.global_transform = Transform3D(b2, tr.origin + tr.basis.x * x2)
		for k2 in gt.cores.size():
			var e: Dictionary = gt.cores[k2]
			if e.alive:
				var sd2 := -1.0 if k2 == 0 else 1.0
				e.x = sd2 * (ow - 2.5)
				e.y = rand(-0.05, 0.05) + (oh - 3.5) * (-sd2 if gt.v == "diag" else 1.0) * 0.7
				e.z = gt.z + 1.6
		if state == "play" and pz < 0 and gt.z >= 0 and not gt.done and gt.open < 0.6:
			gt.done = true
			damage_player(28, true)
			trauma = 1.0
			M.audio.sfx("clang", -2.0)
		if gt.z > 30.0:
			for b in gt.bars:
				b.n.queue_free()
			for e in gt.cores:
				e.gone = true
				e.alive = false
			ggates.remove_at(i)

# ================================================================ 5. Warp-Tor am Weltende
func world_cleared() -> void:
	if state == "play" and not M.get_meta_val("dev_endless", false):
		spawn_warp_gate(M.s + M.speed * 3.3)
	super.world_cleared()

func spawn_warp_gate(sv: float) -> void:
	var g := Node3D.new()
	var ac := accent()
	var R := maxf(BX, BY) + 16.0
	g.add_child(torus(R, 2.2, TAU, solid(), 64, 10))
	g.add_child(torus(R - 2.6, 0.5, TAU, bm(ac, 2.5), 64, 6))
	g.add_child(torus(R + 2.8, 0.7, TAU, dark(), 64, 6))
	# Gondeln mit Triebwerkslicht
	var ng := rng.randi_range(4, 6)
	for i in ng:
		var a := i / float(ng) * TAU + rand(-0.1, 0.1)
		var pod := Node3D.new()
		pod.add_child(mk("box", solid(), 5.0, 3.4, 7.0))
		pod.add_child(mk("cyl", dark(), 2.4, 4.0, 2.4, 0, 0, 3.0, PI / 2))
		var fl := glow(Color(1.0, 0.6, 0.25), 4.0, 0.9)
		fl.position = Vector3(0, 0, 5.4)
		pod.add_child(fl)
		pod.position = Vector3(cos(a) * (R + 4.5), sin(a) * (R + 4.5), 0)
		pod.rotation.z = a
		g.add_child(pod)
	# Wirbel: rotierende Bogensegmente + heller Kern
	var sw := Node3D.new()
	sw.name = "swirl"
	for k in 5:
		var arc := torus(R * (0.25 + k * 0.15), 0.35, PI * rand(0.5, 0.9), bm(ac.lerp(Color.WHITE, k * 0.12), 2.8), 32, 5)
		arc.rotation.z = rand(0, TAU)
		arc.position.z = -k * 0.6
		sw.add_child(arc)
	sw.add_child(glow(ac.lerp(Color.WHITE, 0.5), R * 1.4, 0.55))
	sw.add_child(glow(Color.WHITE, R * 0.5, 0.8))
	g.add_child(sw)
	stat(g, sv, 0, 0, Vector3.ZERO, 60.0)
	var tw := g.create_tween().set_loops()
	tw.tween_property(sw, "rotation:z", TAU, 2.5).as_relative()

# ================================================================ 6a. Schrottfelder
func spawn_scrap(s0: float, ln: float) -> void:
	var v := pick_var("scrap", ["traeger", "container", "platten"])
	var ms: Array = [wreck_mat, rust_mat, station_mat, dark()]
	var sv := s0
	while sv < s0 + ln:
		# Kulisse außerhalb des Flugbereichs
		for k in rng.randi_range(2, 4):
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var x := side * rand(BX + 6, BX + 45)
			var y := rand(-BY - 15, BY + 15)
			var n := _scrap_piece(v if rng.randf() < 0.6 else pick(["traeger", "container", "platten"]), ms)
			stat(n, sv + rand(-6, 6), x, y, Vector3(rand(-1, 1), rand(-1, 1), rand(-1, 1)), 30.0)
		# gelegentlich Hindernis im Flugbereich (Lücke bleibt immer)
		if rng.randf() < 0.45:
			if rng.randf() < 0.5:
				# Querträger auf einer Höhe
				var y2 := rand(-BY * 0.7, BY * 0.7)
				var tr := mk("box", pick(ms), 2 * BX + 30, 1.4, 1.8)
				var gg := Node3D.new()
				gg.add_child(tr)
				gg.add_child(mk("box", dark(), 2 * BX + 30, 0.4, 2.0, 0, 0.9, 0))
				stat(gg, sv, 0, y2, Vector3(0, 0, rand(-0.06, 0.06)), 30.0)
				add_obst(sv, 0, y2, BX + 15, 0.9, 1.0)
			else:
				var x2 := rand(-BX * 0.7, BX * 0.7)
				var y3 := rand(-BY * 0.6, BY * 0.6)
				var c := _scrap_piece("container", ms)
				stat(c, sv, x2, y3, Vector3(0, rand(-0.3, 0.3), 0), 30.0)
				add_obst(sv, x2, y3, 3.2, 2.0, 4.0)
		sv += rand(16, 28)
	_claim(s0, ln)
	if not seen.has("scrap"):
		seen["scrap"] = true
		toast("SCHROTTFELD – VORSICHT!", Color(1.0, 0.7, 0.35))

func _scrap_piece(kind: String, ms: Array) -> Node3D:
	var g := Node3D.new()
	match kind:
		"traeger":
			var L := rand(14, 34)
			g.add_child(mk("box", pick(ms), 1.4, 1.4, L))
			for i in int(L / 4):
				g.add_child(mk("box", dark(), 1.8, 0.25, 0.25, 0, 0.6, -L / 2 + i * 4 + 2, 0, 0, 0.7))
		"container":
			var cc: Color = pick([Color(0.75, 0.3, 0.15), Color(0.2, 0.4, 0.6), Color(0.8, 0.65, 0.2), Color(0.3, 0.45, 0.3)])
			g.add_child(mk("box", pbr(cc, 0.5, 0.6), 5.5, 3.4, 7.0))
			for i in 5:
				g.add_child(mk("box", dark(), 5.6, 0.2, 0.25, 0, rand(-1.5, 1.5), -3.0 + i * 1.5))
		_:
			g.add_child(mk("box", pick(ms), rand(6, 14), 0.5, rand(5, 10)))
			g.add_child(mk("box", dark(), rand(3, 6), 1.2, 0.6, rand(-2, 2), 0.6, 0))
			if rng.randf() < 0.4:
				var gl := glow(Color(1.0, 0.55, 0.2), 2.0, 0.8)
				gl.position = Vector3(rand(-3, 3), 0.6, 0)
				g.add_child(gl)
	return g

# ================================================================ 6b. Korallen-Riff (Bosskulisse)
func _reef_cluster(sv: float) -> void:
	var tc := Color(0.15, 0.85, 0.8).lerp(accent(), 0.25)
	var body := pbr(tc.darkened(0.4), 0.2, 0.5, tc, 0.35)
	var tip := bm(tc.lerp(Color.WHITE, 0.3), 2.2)
	for side in [-1.0, 1.0]:
		var g := Node3D.new()
		var n := rng.randi_range(5, 9)
		for i in n:
			var p := Vector3(rand(-14, 14), rand(-16, 16), rand(-10, 10))
			var blob := mk("sphere", body, rand(2, 5), rand(2, 6), rand(2, 5), p.x, p.y, p.z)
			g.add_child(blob)
			for k in rng.randi_range(2, 5):
				var d := Vector3(rand(-1, 1), rand(-1, 1), rand(-1, 1)).normalized()
				var sd2 := d.cross(Vector3(0.2, 0.9, 0.3)).normalized()
				var bas := Basis(sd2, d, sd2.cross(d)).orthonormalized()
				var hh := rand(3, 9)
				var sp := MeshInstance3D.new()
				sp.mesh = shapes.cone4
				sp.material_override = body if k % 2 else tip
				sp.transform = Transform3D(bas * Basis.from_scale(Vector3(rand(0.8, 1.6), hh, rand(0.8, 1.6))), p + d * (2.5 + hh * 0.45))
				g.add_child(sp)
		if rng.randf() < 0.6:
			var gl := glow(tc, rand(10, 18), 0.3)
			g.add_child(gl)
		stat(g, sv + rand(-15, 15), side * rand(BX + 30, BX + 75), rand(-BY - 10, BY + 10), Vector3(rand(0, TAU), rand(0, TAU), 0), 40.0)

# ================================================================ Autotest-Bilder
var _cs_done := {}
func _cshot_step() -> void:
	if not M.has_meta("cshot"):
		return
	for p in [[230.0, "ringe"], [450.0, "zaun"], [620.0, "tor"], [800.0, "schrott"]]:
		var key: String = p[1]
		if M.s > float(p[0]) and not _cs_done.has(key):
			_cs_done[key] = true
			_cs_shot(key)
	if M.s > 860.0 and not _cs_done.has("end"):
		_cs_done["end"] = true
		_cs_shot("warp_start")
		spawn_warp_gate(M.s + 120.0)
	if M.s > 900.0 and not _cs_done.has("w2"):
		_cs_done["w2"] = true
		_cs_quit()

func _cs_shot(tag: String) -> void:
	await M._screenshot("c_" + tag)

func _cs_quit() -> void:
	await M._screenshot("c_warptor")
	M.get_tree().quit()
