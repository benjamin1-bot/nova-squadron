extends "res://game_x.gd"
## Zusatz-Spielinhalte: zerstörbare Umgebung, Bodengeschütze je Welt, Aufgaben je Welt,
## Zeitlupe beim Boss-Abschuss, Schiffswahl, Wetter mit Wirkung, mehr Weggabelungen

const SHIPS := [
	{"id": "prism", "n": "PRISMWING", "d": "Ausgewogen", "cost": 0, "model": "ship", "hull": 1.0, "spd": 1.0, "fire": 1.0, "acc": Color(1.0, 0.45, 0.12)},
	{"id": "smaragd", "n": "SMARAGD", "d": "Schnell und wendig, weniger Panzerung", "cost": 120, "model": "ally", "hull": 0.8, "spd": 1.25, "fire": 1.1, "acc": Color(0.2, 0.9, 0.45)},
	{"id": "bollwerk", "n": "BOLLWERK", "d": "Schwer gepanzert, feuert stärker, träger", "cost": 220, "model": "ship", "hull": 1.4, "spd": 0.85, "fire": 0.9, "acc": Color(0.85, 0.15, 0.2)},
]

## Aufgaben je Welt (drei Sterne)
func challenges() -> Array:
	return [
		{"id": "kills", "n": "40 Gegner abschießen", "goal": 40},
		{"id": "props", "n": "8 Umgebungsziele zerstören", "goal": 8},
		{"id": "nohit", "n": "eine Welle ohne Treffer überstehen", "goal": 1},
	]

var ch := {"kills": 0, "props": 0, "nohit": 0}
var wave_dmg := 0.0
var prop_t := 4.0
var turret_t := 9.0
var slowmo_t := 0.0

func setup(main) -> void:
	super.setup(main)
	var sel := ship_def()
	M.speed_mul = float(sel.spd)
	M.fire_mul = float(sel.fire)

func ship_def() -> Dictionary:
	var id := str(M.get_save().get("shipsel", "prism"))
	for s in SHIPS:
		if s.id == id:
			return s
	return SHIPS[0]

# ---------- Treffer/Abschüsse für Aufgaben ----------
func kill_enemy(e: Dictionary, by_ram: bool) -> void:
	var was: bool = e.alive
	super.kill_enemy(e, by_ram)
	if not was:
		return
	if not e.env and not e.has("haz"):
		ch.kills += 1
	if e.get("prop", false) or e.type == "wturret":
		ch.props += 1
	if e.has("boss"):
		_boss_slowmo()

func damage_player(d: float, force := false) -> void:
	var sel := ship_def()
	super.damage_player(d / float(sel.hull), force)
	wave_dmg += d

func start_wave() -> void:
	if wave > 0 and wave_dmg <= 0.0 and state == "play":
		ch.nohit = 1
	wave_dmg = 0.0
	super.start_wave()

# ---------- Zeitlupe beim Boss-Abschuss ----------
func _boss_slowmo() -> void:
	Engine.time_scale = 0.25
	slowmo_t = 1.4
	M.flash_fx = 0.6

func update(dt: float) -> void:
	super.update(dt)
	if slowmo_t > 0.0:
		slowmo_t -= dt / maxf(0.05, Engine.time_scale)
		if slowmo_t <= 0.0:
			Engine.time_scale = 1.0
		else:
			Engine.time_scale = lerpf(1.0, 0.25, clampf(slowmo_t / 1.4, 0.0, 1.0))
	if state != "play" or boss != null or passage != null or warp_t >= 0:
		return
	var tn: Dictionary = M._in_tunnel(M.s + 120.0)
	if not tn.is_empty():
		return
	prop_t -= dt
	if prop_t <= 0.0:
		prop_t = rand(3.5, 6.5)
		spawn_prop()
	if wave >= 2:
		turret_t -= dt
		if turret_t <= 0.0:
			turret_t = rand(7.0, 12.0)
			spawn_gturret()

# ---------- zerstörbare Umgebung ----------
func _prop_node() -> Node3D:
	var g := Node3D.new()
	var gm := str(M.world.HW.get("gmat", ""))
	var pn := str(M.world.HW.get("pano", ""))
	if not M.W.planet:
		# Erzbrocken / Kristallhaufen im All
		var r := MeshInstance3D.new()
		r.mesh = M.rock_meshes[rng.randi() % M.rock_meshes.size()]
		r.material_override = M.assets.mat("M.rock")
		r.scale = Vector3.ONE * rand(2.2, 3.2)
		g.add_child(r)
		var cm: Material = M.assets.mat("M2.crysA" if rng.randf() < 0.5 else "M2.crysB")
		for k in 5:
			var c := MeshInstance3D.new()
			c.mesh = M.world._crystal_mesh()
			c.material_override = cm
			var v := Vector3(rand(-1, 1), rand(-1, 1), rand(-1, 1)).normalized()
			c.basis = Basis(v.cross(Vector3(0.3, 0.9, 0.1)).normalized(), v, v.cross(v.cross(Vector3(0.3, 0.9, 0.1)).normalized())).orthonormalized() * Basis.from_scale(Vector3(0.8, rand(2.0, 3.5), 0.8))
			c.position = v * 2.4
			g.add_child(c)
		g.add_child(glow(Color(0.6, 0.5, 1.0), 6, 0.5))
		return g
	var mat: Material = M.world.rock_mat_for_world()
	if gm == "ice":
		mat = M.assets.mat("M2.ice")
	elif pn == "city":
		# Leuchtreklame-Mast
		g.add_child(mk("box", M.assets.mat("M.bldg"), 2.2, 14, 2.2, 0, 7, 0))
		g.add_child(mk("box", bm(Color(1.0, 0.2, 0.75), 2.5), 6, 3.4, 0.4, 0, 13, 0))
		g.add_child(glow(Color(1.0, 0.3, 0.8), 9, 0.5))
		g.get_child(2).position.y = 13
		return g
	elif gm == "fungus":
		g.add_child(mk("cyl", M.assets.mat("M2.fungus"), 1.4, 12, 1.4, 0, 6, 0))
		var cap := mk("sphere", M.assets.mat("M.mushCap"), 8, 3, 8, 0, 12, 0)
		g.add_child(cap)
		return g
	var r2 := MeshInstance3D.new()
	r2.mesh = M.world.spire_mesh()
	r2.material_override = mat
	var h := rand(12, 18)
	r2.scale = Vector3(h * 0.25, h, h * 0.25)
	r2.position.y = h * 0.42
	g.add_child(r2)
	if gm == "lava":
		var gl := glow(Color(1.0, 0.45, 0.1), 7, 0.5)
		gl.position.y = 2
		g.add_child(gl)
	return g

func spawn_prop() -> void:
	var g := _prop_node()
	var z := -rand(260, 330)
	var x := rand(-BX * 0.85, BX * 0.85)
	var e := add_enemy("thrown", g, {"hp": 6.0, "maxhp": 6.0, "radius": 3.2, "score": 150, "collide": 18.0, "env": true, "prop": true, "bs": 1.0})
	e.x = x
	e.z = z
	e.spin = Vector3.ZERO
	if M.W.planet:
		e.y = M.world.ground_y(x, M.s - z) - 1.0
	else:
		e.y = rand(-BY * 0.6, BY * 0.6)
		e.spin = Vector3(rand(-0.4, 0.4), rand(-0.4, 0.4), 0)
	e.vz = M.speed

# ---------- Bodengeschütze je Welt ----------
func _turret_node() -> Node3D:
	var g := Node3D.new()
	var gm := str(M.world.HW.get("gmat", ""))
	var pn := str(M.world.HW.get("pano", ""))
	var dark: Material = M.assets.mat("M.eDark")
	var red: Material = M.assets.mat("M.eRed")
	if gm == "ice":
		# Eiskrabbe auf einer Scholle
		g.add_child(mk("sphere", M.assets.mat("M.eHull"), 5, 2.2, 4, 0, 1.4, 0))
		for sx in [-1.0, 1.0]:
			for k in 3:
				g.add_child(mk("box", dark, 0.4, 0.4, 3.2, sx * (2.2 + k * 0.4), 0.6, -1.2 + k * 1.2, 0, sx * 0.6, 0))
			g.add_child(mk("box", red, 0.8, 0.8, 2.6, sx * 2.0, 1.6, 2.4, 0, sx * 0.3, 0))
	elif gm == "lava":
		# Lavawurm: Segmente ragen aus dem Boden
		for k in 5:
			var seg := mk("sphere", M.assets.mat("M.eHull"), 2.6 - k * 0.25, 2.6 - k * 0.25, 2.6 - k * 0.25, 0, 1.0 + k * 1.9, -k * 0.4)
			g.add_child(seg)
		g.add_child(mk("sphere", red, 1.2, 1.2, 1.2, 0, 10.5, 0.6))
		g.add_child(glow(Color(1.0, 0.4, 0.1), 7, 0.7))
		g.get_child(g.get_child_count() - 1).position.y = 10
	elif pn == "city":
		g.add_child(mk("box", M.assets.mat("M.bldg"), 6, 12, 6, 0, 6, 0))
		g.add_child(mk("cyl", dark, 2.4, 1.6, 2.4, 0, 12.8, 0))
		g.add_child(mk("box", red, 0.6, 0.6, 3.2, 0, 13.4, 1.6))
	else:
		g.add_child(mk("cyl", dark, 3.6, 2.0, 3.6, 0, 1.0, 0))
		g.add_child(mk("sphere", M.assets.mat("M.eHull"), 3.0, 2.4, 3.0, 0, 2.6, 0))
		for sx in [-0.6, 0.6]:
			g.add_child(mk("box", red, 0.4, 0.4, 3.4, sx, 3.0, 1.8))
	return g

func spawn_gturret() -> void:
	var g := _turret_node()
	var z := -rand(280, 340)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var x := side * rand(BX * 0.6, BX * 1.1)
	var e := add_enemy("wturret", g, {"hp": 10.0, "maxhp": 10.0, "radius": 3.6, "score": 300, "collide": 20.0, "env": false})
	e.x = x
	e.z = z
	e.y = M.world.ground_y(x, M.s - z) - 0.5 if M.W.planet else rand(-BY * 0.7, BY * 0.7)
	e.fire_t = rand(0.8, 1.6)
	if not M.W.planet:
		e.spin = Vector3(0, 0.6, 0)

func update_special(e: Dictionary, dt: float, px: float) -> void:
	if e.type != "wturret":
		super.update_special(e, dt, px)
		return
	e.z += M.speed * dt
	if e.has("spin"):
		e.rot += e.spin * dt
	if e.z > 40:
		e.gone = true
		return
	if e.z < -45 and e.z > -230:
		e.fire_t -= dt
		if e.fire_t <= 0:
			e.fire_t = rand(1.3, 2.2) * [1.4, 1.0, 0.8][M.diff]
			var top := Vector3(e.x, e.y + (12.0 if M.W.planet else 0.0), e.z)
			var tgt := Vector3(M.ship_x, M.ship_y, 0)
			var v := (tgt - top).normalized() * (34 + wave * 0.6)
			spawn_ebullet(top.x, top.y, top.z, v)

# ---------- Aufgaben auswerten ----------
func world_cleared() -> void:
	if state == "play" and not M.get_meta_val("dev_endless", false):
		var done := 0
		var txt := ""
		for c in challenges():
			var ok: bool = int(ch.get(c.id, 0)) >= int(c.goal)
			if ok:
				done += 1
			txt += ("★ " if ok else "☆ ") + str(c.n) + "\n"
		var stars: Dictionary = M.get_save().get("stars", {})
		stars[M.W.name] = maxi(int(stars.get(M.W.name, 0)), done)
		M.put_save("stars", stars)
		give_crystals(done * 5)
		toast("AUFGABEN %d/3  " % done + "★".repeat(done) + "☆".repeat(3 - done), Color(1.0, 0.85, 0.3))
	super.world_cleared()

## aktueller Stand für die Pause/HUD-Anzeige
func challenge_text() -> String:
	var t := ""
	for c in challenges():
		var v := mini(int(ch.get(c.id, 0)), int(c.goal))
		t += ("★ " if v >= int(c.goal) else "☆ ") + "%s  (%d/%d)\n" % [c.n, v, int(c.goal)]
	return t
