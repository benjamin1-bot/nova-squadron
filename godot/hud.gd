extends Control
## Spiel-HUD im Design der HTML-Version: Metallrahmen-Lebensbalken oben mittig, Punkte, Kombo-Balken,
## Welle/Weltname oben links, Boss-Balken senkrecht links, runde Daumen-Knöpfe und Zielfeld unten rechts.

var M  # main.gd
var G  # game
const K := 1.5  # CSS-Pixel -> HUD-Einheiten
var aim_id := -1
var aim := Vector2.ZERO
var btns := {}   # name -> {c: Vector2 (Mitte), r, col, icon, sub, f}
var pressed := {}
var font: Font

var pops: Array = []  # {p: Vector2, t, life, txt, col, fs}

func pop_at(wpos: Vector3, txt: String, col: Color, fs: float, life := 1.0) -> void:
	var cam: Camera3D = M.cam
	if cam == null or cam.is_position_behind(wpos):
		return
	var sp := cam.unproject_position(wpos)
	var s := _vs()
	sp = Vector2(clampf(sp.x, 40, s.x - 40), clampf(sp.y, 40, s.y - 40))
	pops.append({"p": sp, "t": 0.0, "life": life, "txt": txt, "col": col, "fs": fs})
	if pops.size() > 24:
		pops.pop_front()

func score_pop(e: Dictionary, pts: int) -> void:
	var big := pts >= 500
	var env: bool = e.get("env", false)
	var col := Color("#e8c8a0") if env else (Color("#ffc040") if big else Color("#ff8a1a"))
	var wp: Vector3 = e.get("wp", Vector3.ZERO)
	pop_at(wp, _fmt(pts), col, (18.0 if big else (11.0 if env else 13.0)) * K, 1.4 if big else 1.0)

func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

func setup(main, game) -> void:
	M = main
	G = game
	font = ThemeDB.fallback_font
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _vs() -> Vector2:
	return get_viewport_rect().size

func _layout() -> void:
	var s := _vs()
	var br := Vector2(s.x - 15.0, s.y - 15.0)
	var mk := func(right: float, bottom: float, size: float) -> Vector2:
		return Vector2(br.x - (right + size / 2.0) * K, br.y - (bottom + size / 2.0) * K)
	btns = {
		"roll": {"c": mk.call(136, 2, 66), "r": 33 * K, "col": Color(0.37, 0.89, 1.0), "icon": "↻", "sub": "ROLLE", "f": G.do_roll},
		"mis": {"c": mk.call(124, 84, 78), "r": 39 * K, "col": Color(1.0, 0.65, 0.24), "icon": "◆", "sub": str(G.nmis), "f": G.fire_missiles},
		"nuke": {"c": mk.call(34, 140, 66), "r": 33 * K, "col": Color(1.0, 0.9, 0.24), "icon": "☢", "sub": str(G.nukes), "f": G.fire_nuke},
		"od": {"c": mk.call(206, 44, 66), "r": 33 * K, "col": Color(0.78, 0.66, 1.0), "icon": "⚡", "sub": "%d%%" % int(G.sp_meter) if G.od <= 0 else "AN", "f": G.try_overdrive},
	}
	if G.has_method("pause_game"):
		btns["pause"] = {"c": Vector2(s.x - 18.0 * K - 20.0 * K, 10.0 * K + 20.0 * K), "r": 20 * K, "col": Color(0.37, 0.89, 1.0), "icon": "❚❚", "sub": "", "f": G.pause_game, "sq": true}

func aim_center() -> Vector2:
	var s := _vs()
	return Vector2(s.x - 15.0 - 64.0 * K, s.y - 15.0 - 64.0 * K)

func _process(_dt: float) -> void:
	if G == null:
		return
	_layout()
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if G == null or not visible:
		return
	if intro_on:
		if (ev is InputEventScreenTouch or ev is InputEventMouseButton or ev is InputEventKey or ev is InputEventJoypadButton) and ev.pressed and intro_t > 0.4:
			_end_intro()
			get_viewport().set_input_as_handled()
		return
	if get_tree().paused:
		return
	if ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		var pos: Vector2 = ev.position
		var idx: int = ev.index if ev is InputEventScreenTouch else 0
		if ev.pressed:
			if pos.distance_to(aim_center()) < 64.0 * K * 1.1:
				aim_id = idx
				_set_aim(pos)
				get_viewport().set_input_as_handled()
				return
			for k in btns:
				var b: Dictionary = btns[k]
				if pos.distance_to(b.c) < b.r * 1.08:
					pressed[k] = 0.12
					(b.f as Callable).call()
					get_viewport().set_input_as_handled()
					return
		elif idx == aim_id:
			aim_id = -1
	elif (ev is InputEventScreenDrag and ev.index == aim_id) or (ev is InputEventMouseMotion and aim_id == 0 and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
		_set_aim(ev.position)
		get_viewport().set_input_as_handled()

func _set_aim(p: Vector2) -> void:
	var d := (p - aim_center()) / (64.0 * K)
	if d.length() > 1.0:
		d = d.normalized()
	aim = Vector2(clampf(d.x * 1.05, -1, 1), clampf(-d.y * 1.05, -1, 1))
	M.aim = aim

# ---------------- Zeichnen ----------------
func _grad_poly(pts: PackedVector2Array, top: float, bot: float, stops: Array) -> void:
	# senkrechter Verlauf über mehrere Farbstufen [t, Color]
	var cols := PackedColorArray()
	for p in pts:
		var t := clampf((p.y - top) / maxf(1.0, bot - top), 0.0, 1.0)
		cols.append(_stop(stops, t))
	draw_polygon(pts, cols)

func _stop(stops: Array, t: float) -> Color:
	for i in range(1, stops.size()):
		if t <= stops[i][0]:
			var a: Array = stops[i - 1]
			var b: Array = stops[i]
			return (a[1] as Color).lerp(b[1], (t - a[0]) / maxf(0.0001, b[0] - a[0]))
	return stops[stops.size() - 1][1]

func _band(x0: float, x1: float, y0: float, y1: float, slant: float, stops: Array) -> void:
	# Trapez mit Verlauf, in waagrechte Streifen zerlegt, damit Farbstufen sauber sind
	var n := 8
	for i in n:
		var ta := float(i) / n
		var tb := float(i + 1) / n
		var ya := lerpf(y0, y1, ta)
		var yb := lerpf(y0, y1, tb)
		var ia := slant * ta
		var ib := slant * tb
		var pts := PackedVector2Array([Vector2(x0 + ia, ya), Vector2(x1 - ia, ya), Vector2(x1 - ib, yb), Vector2(x0 + ib, yb)])
		draw_polygon(pts, PackedColorArray([_stop(stops, ta), _stop(stops, ta), _stop(stops, tb), _stop(stops, tb)]))

func _text(t: String, pos: Vector2, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, width := -1.0, shadow := true) -> void:
	if align == HORIZONTAL_ALIGNMENT_CENTER and width < 0.0:
		pos.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
		align = HORIZONTAL_ALIGNMENT_LEFT
	if shadow:
		draw_string_outline(font, pos + Vector2(0, 2), t, align, width, size, 4, Color(0, 0, 0, 0.75))
	draw_string(font, pos, t, align, width, size, col)

var nuke_fx := 0.0
var nova_fx := 0.0
var _last_mult := 1
var combo_t := 0.0

## Sterne live: erfüllte Weltaufgaben + 4. Stern für saubere Treffer und wenig Schaden
func live_stars() -> int:
	var n := 0
	if G.has_method("challenges"):
		var chd = G.get("ch")
		if chd is Dictionary:
			for c in G.challenges():
				if int(chd.get(c.id, 0)) >= int(c.goal):
					n += 1
	var st = G.get("st")
	if st is Dictionary and int(st.get("shots", 0)) > 20:
		var acc := float(st.get("hits", 0)) / maxf(1.0, float(st.shots))
		if acc >= 0.35 and float(st.get("dmg", 0)) < 160.0:
			n += 1
	return mini(4, n)

# ---------------- Funkspruch (Textbox unten, Schreibmaschinen-Effekt) ----------------
var radio_txt := ""
var radio_who := ""
var radio_t := 0.0
func radio(who: String, txt: String) -> void:
	radio_who = who
	radio_txt = txt
	radio_t = 0.0

func _draw_radio(s: Vector2) -> void:
	if radio_txt == "":
		return
	radio_t += get_process_delta_time()
	var life := 2.2 + radio_txt.length() * 0.045
	if radio_t > life:
		radio_txt = ""
		return
	var a := clampf(radio_t / 0.2, 0.0, 1.0) * clampf((life - radio_t) / 0.4, 0.0, 1.0)
	var bw := minf(s.x * 0.46, 560.0 * K)
	var bh := 40.0 * K
	var r := Rect2(s.x * 0.36 - bw / 2.0, s.y - bh - 16.0 * K, bw, bh)
	draw_rect(r, Color(0.02, 0.08, 0.12, 0.72 * a))
	draw_rect(r, Color(0.37, 0.89, 1.0, 0.6 * a), false, 1.5)
	draw_rect(Rect2(r.position, Vector2(4.0 * K, bh)), Color(0.37, 0.89, 1.0, 0.85 * a))
	_text("◉ " + radio_who, r.position + Vector2(12.0 * K, 14.0 * K), int(9 * K), Color(0.45, 0.95, 1.0, a), HORIZONTAL_ALIGNMENT_LEFT, -1, false)
	var nch := mini(radio_txt.length(), int(radio_t * 45.0))
	_text(radio_txt.substr(0, nch), r.position + Vector2(12.0 * K, 31.0 * K), int(12 * K), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_LEFT, -1, false)

# ---------------- Level-Intro: Kinobalken, Weltname, „Tippen zum Starten“ ----------------
var intro_on := false
var intro_t := 0.0
func intro() -> void:
	intro_on = true
	intro_t = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

func _end_intro() -> void:
	intro_on = false
	get_tree().paused = false
	radio("KOMMANDO", "Sektor erreicht. Viel Glück da draußen, Pilot!")

func _draw_intro(s: Vector2) -> void:
	intro_t += get_process_delta_time()
	var k := clampf(intro_t / 0.5, 0.0, 1.0)
	var bh := s.y * 0.14 * k
	draw_rect(Rect2(0, 0, s.x, bh), Color(0, 0, 0, 0.95))
	draw_rect(Rect2(0, s.y - bh, s.x, bh), Color(0, 0, 0, 0.95))
	draw_rect(Rect2(0, s.y * 0.38, s.x, s.y * 0.2), Color(0, 0, 0, 0.35 * k))
	var nm := str(M.W.name)
	_text(nm, Vector2(0, s.y * 0.48), int(30 * K), Color(1, 1, 1, k), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_text("SEKTOR %d" % (int(M.widx) + 1), Vector2(0, s.y * 0.41), int(11 * K), Color(0.5, 0.92, 1.0, k), HORIZONTAL_ALIGNMENT_CENTER, s.x, false)
	var bl := 0.45 + 0.55 * absf(sin(intro_t * 3.0))
	_text("TIPPEN ZUM STARTEN", Vector2(0, s.y * 0.55), int(13 * K), Color(1.0, 0.85, 0.35, bl * k), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	if intro_t > 12.0:
		_end_intro()
func _vignette(s: Vector2, col: Color, a: float, depth: float) -> void:
	# Rand-Glühen wie box-shadow inset
	var n := 10
	for i in n:
		var t := float(i) / n
		var d := depth * t
		var c := Color(col.r, col.g, col.b, a * (1.0 - t) * 0.22)
		draw_rect(Rect2(d, d, s.x - d * 2.0, depth / n), c)
		draw_rect(Rect2(d, s.y - d - depth / n, s.x - d * 2.0, depth / n), c)
		draw_rect(Rect2(d, d + depth / n, depth / n, s.y - d * 2.0 - depth / n * 2.0), c)
		draw_rect(Rect2(s.x - d - depth / n, d + depth / n, depth / n, s.y - d * 2.0 - depth / n * 2.0), c)

func _draw() -> void:
	if G == null:
		return
	var s := _vs()
	if M.dmg_fx > 0.0:
		_vignette(s, Color(1.0, 0.08, 0.12), M.dmg_fx * 0.95, 150.0 * K)
		# harter roter Rand-Blitz
		var ea: float = clampf(M.dmg_fx, 0.0, 1.0) * 0.75
		var ew := 7.0 * K
		draw_rect(Rect2(0, 0, s.x, ew), Color(1.0, 0.1, 0.1, ea))
		draw_rect(Rect2(0, s.y - ew, s.x, ew), Color(1.0, 0.1, 0.1, ea))
		draw_rect(Rect2(0, 0, ew, s.y), Color(1.0, 0.1, 0.1, ea))
		draw_rect(Rect2(s.x - ew, 0, ew, s.y), Color(1.0, 0.1, 0.1, ea))
	if nova_fx > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.6, 0.3, 1.0, nova_fx * 0.35))
		nova_fx = maxf(0.0, nova_fx - get_process_delta_time() * 1.5)
	if M.flash_fx > 0.0:
		var fk: float = minf(1.0, M.flash_fx)
		draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.78, 0.35, fk * 0.4))
		draw_circle(s / 2.0, s.x * 0.45, Color(1.0, 0.98, 0.9, fk * 0.6))
		draw_circle(s / 2.0, s.x * 0.25, Color(1.0, 1.0, 1.0, fk * 0.5))
		M.flash_fx = maxf(0.0, M.flash_fx - get_process_delta_time() * 1.2)
	# ---- schlanker Lebensbalken oben mittig (ARC-Stil) ----
	var w := minf(s.x * 0.34, 420.0 * K)
	var x0 := (s.x - w) / 2.0
	var y0 := 8.0 * K
	var h := 8.0 * K
	draw_rect(Rect2(x0 - 2.0, y0 - 2.0, w + 4.0, h + 4.0), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(x0, y0, w, h), Color(0.08, 0.12, 0.1, 0.85))
	var hp: float = clampf(M.hull / 100.0, 0.0, 1.0)
	var hc := Color("#3dff5c")
	if hp < 0.3:
		hc = Color("#ff3a2a")
	elif hp < 0.6:
		hc = Color("#ffc020")
	if hp > 0.0:
		draw_rect(Rect2(x0, y0, w * hp, h), hc.darkened(0.25))
		draw_rect(Rect2(x0, y0, w * hp, h * 0.45), hc.lightened(0.25))
	# Segmentstriche wie im Original
	for i in range(1, 10):
		var sx := x0 + w * i / 10.0
		draw_line(Vector2(sx, y0), Vector2(sx, y0 + h), Color(0, 0, 0, 0.35), 1.0)
	draw_rect(Rect2(x0 - 2.0, y0 - 2.0, w + 4.0, h + 4.0), Color(0.6, 0.75, 0.7, 0.7), false, 1.5)
	var sh: float = clampf(M.shield / 100.0, 0.0, 1.0)
	if sh > 0.0:
		draw_rect(Rect2(x0, y0 + h + 3.0, w * sh, 2.5 * K), Color("#7ff4ff"))
	# ---- Punkte mit Zahnrad-Symbol darunter ----
	var sc := "⚙ %06d" % int(G.score)
	_text(sc, Vector2(0, y0 + h + 24.0 * K), int(17 * K), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	# ---- Kombo groß in Orange, springt bei jedem Anstieg ----
	var mult: int = int(G.mult)
	if mult > _last_mult and mult > 1:
		combo_t = 1.0
	_last_mult = mult
	combo_t = maxf(0.0, combo_t - get_process_delta_time() * 1.6)
	if mult > 1:
		var pop := 1.0 + combo_t * 0.8
		var ca := 0.55 + 0.45 * combo_t
		_text("x%d" % mult, Vector2(s.x / 2.0 + w * 0.5 + 34.0 * K, y0 + h + 22.0 * K), int(26 * K * pop), Color(1.0, 0.58, 0.12, ca), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
		var ck: float = clampf(float(G.get("mult_t") if G.get("mult_t") != null else 0.0) / 3.0, 0.0, 1.0)
		draw_rect(Rect2(s.x / 2.0 + w * 0.5 + 14.0 * K, y0 + h + 28.0 * K, 40.0 * K * ck, 2.5 * K), Color(1.0, 0.6, 0.15, 0.8))
	# ---- Sterne live oben links, darunter Welle/Welt klein ----
	var nstar := live_stars()
	for i in 4:
		var on := i < nstar
		_text("★" if on else "☆", Vector2(14.0 * K + i * 21.0 * K, 24.0 * K), int(20 * K), Color(1.0, 0.82, 0.25) if on else Color(0.85, 0.9, 0.95, 0.75), HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	_text("WELLE %d · %s" % [int(G.wave), str(M.W.name)], Vector2(14.0 * K, 38.0 * K), int(8 * K), Color(0.78, 0.92, 1.0, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, false)
	# ---- schmale senkrechte Balken links: Schild und Overdrive ----
	var vy0 := s.y * 0.3
	var vy1 := s.y * 0.66
	var vbars := [[sh, Color("#7ff4ff")], [clampf(float(G.sp_meter) / 100.0, 0.0, 1.0) if G.od <= 0 else 1.0, Color("#b890ff")]]
	for i in vbars.size():
		var vx := 8.0 * K + i * 9.0 * K
		var vk: float = vbars[i][0]
		var vc: Color = vbars[i][1]
		draw_rect(Rect2(vx - 1.0, vy0 - 1.0, 5.0 * K + 2.0, vy1 - vy0 + 2.0), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(vx, vy0, 5.0 * K, vy1 - vy0), Color(0.1, 0.12, 0.16, 0.7))
		draw_rect(Rect2(vx, vy1 - (vy1 - vy0) * vk, 5.0 * K, (vy1 - vy0) * vk), vc)
	# ---- Funkspruch unten ----
	_draw_radio(s)
	# ---- Boss-Balken senkrecht links ----
	if G.boss != null and G.boss_bar != null and G.boss_bar.visible:
		var bx := 30.0 * K
		var by0 := s.y * 0.22 + 36.0 * K
		var by1 := s.y * 0.76
		_text("☠", Vector2(bx - 10.0 * K, by0 - 8.0 * K), int(30 * K), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1)
		var fw := 26.0 * K
		draw_rect(Rect2(bx, by0, fw, by1 - by0), Color("#b8bec6"))
		draw_rect(Rect2(bx + fw * 0.55, by0, fw * 0.45, by1 - by0), Color("#6a727c"))
		draw_rect(Rect2(bx + 4.0 * K, by0 + 4.0 * K, fw - 8.0 * K, by1 - by0 - 8.0 * K), Color("#1a1d22"))
		var bk: float = clampf(G.boss_bar.value / maxf(1.0, G.boss_bar.max_value), 0.0, 1.0)
		var fh := (by1 - by0 - 8.0 * K) * bk
		draw_rect(Rect2(bx + 4.0 * K, by1 - 4.0 * K - fh, (fw - 8.0 * K) * 0.5, fh), Color("#ff7a6a"))
		draw_rect(Rect2(bx + 4.0 * K + (fw - 8.0 * K) * 0.5, by1 - 4.0 * K - fh, (fw - 8.0 * K) * 0.5, fh), Color("#c80a0a"))
	# ---- Pfeile zu Gegnern außerhalb des Bildes ----
	var cam: Camera3D = M.cam
	var na := 0
	if G.state == "play" and cam != null:
		for e in G.enemies:
			if na >= 8:
				break
			if not e.alive or e.get("env", false) or e.has("boss"):
				continue
			var wp: Vector3 = e.get("wp", Vector3.ZERO)
			var behind := cam.is_position_behind(wp)
			var sp := cam.unproject_position(wp)
			var nx := (sp.x / s.x) * 2.0 - 1.0
			var ny := -((sp.y / s.y) * 2.0 - 1.0)
			if behind:
				nx = -nx
				ny = -ny
			if not behind and absf(nx) < 0.95 and absf(ny) < 0.95:
				continue
			var ang := atan2(ny, nx)
			var c := Vector2(s.x / 2.0 + cos(ang) * s.x * 0.44, s.y / 2.0 - sin(ang) * s.y * 0.4)
			var dir := Vector2(cos(ang), -sin(ang))
			var nrm := Vector2(-dir.y, dir.x)
			var L := 18.0 * K
			var Wd := 9.0 * K
			draw_colored_polygon(PackedVector2Array([c + dir * L * 0.5, c - dir * L * 0.5 + nrm * Wd, c - dir * L * 0.5 - nrm * Wd]), Color(1.0, 0.23, 0.36, 0.35))
			draw_colored_polygon(PackedVector2Array([c + dir * L * 0.42, c - dir * L * 0.42 + nrm * Wd * 0.8, c - dir * L * 0.42 - nrm * Wd * 0.8]), Color(1.0, 0.27, 0.35, 0.9))
			na += 1
		# Lebensbalken über angeschlagenen, zähen Gegnern
		for e in G.enemies:
			if not e.alive or e.has("boss") or float(e.maxhp) < 4.0 or float(e.hp) >= float(e.maxhp):
				continue
			var wp2: Vector3 = e.get("wp", Vector3.ZERO)
			if cam.is_position_behind(wp2):
				continue
			var sp2 := cam.unproject_position(wp2) - Vector2(0, 26.0 * K)
			var bw := 34.0 * K
			draw_rect(Rect2(sp2 - Vector2(bw / 2.0, 0), Vector2(bw, 4.0 * K)), Color(0, 0, 0, 0.6))
			var hk := clampf(float(e.hp) / float(e.maxhp), 0.0, 1.0)
			draw_rect(Rect2(sp2 - Vector2(bw / 2.0, 0), Vector2(bw * hk, 4.0 * K)), Color("#ff5a3a").lerp(Color("#ffd040"), hk))
	# ---- Punkte-Einblendungen ----
	var dtp := get_process_delta_time()
	for i in range(pops.size() - 1, -1, -1):
		var pp: Dictionary = pops[i]
		pp.t += dtp
		var k: float = pp.t / pp.life
		if k >= 1.0:
			pops.remove_at(i)
			continue
		var pc: Color = pp.col
		_text(pp.txt, pp.p - Vector2(0, k * 36.0 * K), int(pp.fs), Color(pc.r, pc.g, pc.b, 1.0 - k * k), HORIZONTAL_ALIGNMENT_CENTER, -1, true)
	# ---- Fadenkreuz wie HTML: grün, rot sobald ein Ziel erfasst ist oder getroffen wird ----
	if G.state == "play" and cam != null and M.ship.visible:
		var tr: Transform3D = M.frame(M.s)
		var fw: Vector3 = -tr.basis.z
		var dirw: Vector3 = (fw + tr.basis.x * (M.aim.x * 0.32 + M.tilt_x * 0.25) + tr.basis.y * (M.aim.y * 0.26 + M.tilt_y * 0.25)).normalized()
		var sw: Vector3 = M.ship.global_position
		var far_p: Vector3 = sw + dirw * 60.0
		if G.auto_aim and G.lock != null:
			far_p = G.lock.wp
		var near_p: Vector3 = sw + dirw * 22.0
		G.hit_t = maxf(0.0, G.hit_t - get_process_delta_time())
		var red: bool = G.lock != null or G.hit_t > 0.0
		var cc := Color("#ff2a2a") if red else Color("#3dff5c")
		var ch: Texture2D = M.assets.tex("chTex")
		var gt: Texture2D = M.assets.tex("glowTex")
		if not cam.is_position_behind(far_p):
			var fp := cam.unproject_position(far_p)
			var gs := s.y * 0.075 * (1.0 + 0.1 * sin(Time.get_ticks_msec() * 0.008))
			if gt != null:
				draw_texture_rect(gt, Rect2(fp - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false, Color(cc.r, cc.g, cc.b, 0.22))
			var cs := s.y * 0.05
			if ch != null:
				draw_texture_rect(ch, Rect2(fp - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), false, Color(cc.r * 1.3, cc.g * 1.3, cc.b * 1.3))
			else:
				draw_arc(fp, cs * 0.4, 0, TAU, 32, cc, 2.0)
		if not cam.is_position_behind(near_p):
			var np := cam.unproject_position(near_p)
			var ns := s.y * 0.024
			if ch != null:
				draw_texture_rect(ch, Rect2(np - Vector2(ns, ns) * 0.5, Vector2(ns, ns)), false, Color(0.56, 0.96, 1.0, 0.7))
	# ---- Zielfeld ----
	var ac := aim_center()
	var ar := 64.0 * K
	draw_circle(ac, ar, Color(0.02, 0.1, 0.05, 0.45))
	draw_circle(ac, ar * 0.7, Color(0.08, 0.27, 0.14, 0.25))
	draw_arc(ac, ar, 0, TAU, 64, Color(0.27, 1.0, 0.43, 0.6), 2.0 * K, true)
	draw_line(ac - Vector2(ar * 0.8, 0), ac + Vector2(ar * 0.8, 0), Color(0.27, 1.0, 0.43, 0.35), 2.0)
	draw_line(ac - Vector2(0, ar * 0.8), ac + Vector2(0, ar * 0.8), Color(0.27, 1.0, 0.43, 0.35), 2.0)
	var kp := ac + Vector2(M.aim.x, -M.aim.y) * ar * 0.64
	draw_circle(kp, 23.0 * K, Color(0.08, 0.24, 0.12, 0.4))
	draw_circle(kp, 23.0 * K * 0.18 / 0.5, Color(0.31, 1.0, 0.43, 0.55))
	draw_arc(kp, 23.0 * K, 0, TAU, 40, Color("#50ff70"), 3.0 * K, true)
	# ---- runde Knöpfe ----
	for k in btns:
		var b: Dictionary = btns[k]
		var c: Color = b.col
		var p: float = pressed.get(k, 0.0)
		var r: float = b.r * (0.9 if p > 0.0 else 1.0)
		var off := false
		if k == "roll":
			off = G.roll_cd > 0
		elif k == "mis":
			off = G.nmis <= 0
		elif k == "nuke":
			off = G.nukes <= 0
		elif k == "od":
			off = G.sp_meter < 100 and G.od <= 0
		var a := 0.35 if off else 1.0
		var ready: bool = k == "od" and G.sp_meter >= 100 and G.od <= 0
		if b.get("sq", false):
			var rc := Rect2(b.c - Vector2(r, r), Vector2(r, r) * 2.0)
			draw_rect(rc, Color(0.03, 0.09, 0.15, 0.55))
			draw_rect(rc, Color(0.37, 0.89, 1.0, 0.45), false, 1.5)
		else:
			for i in 6:
				var t := float(i) / 6.0
				var cc := Color(c.r * 0.35, c.g * 0.35, c.b * 0.35, 0.6).lerp(Color(0.02, 0.06, 0.12, 0.6), t)
				if ready:
					cc = Color(0.67, 0.43, 1.0, 0.85).lerp(Color(0.24, 0.08, 0.47, 0.6), t)
				draw_circle(b.c - Vector2(0, r * 0.15 * (1.0 - t)), r * (1.0 - t * 0.5) if i == 0 else r * (1.0 - t * 0.55), Color(cc.r, cc.g, cc.b, cc.a * a))
			draw_circle(b.c, r * 1.12, Color(c.r, c.g, c.b, 0.08 * a))
			draw_arc(b.c, r, 0, TAU, 48, Color(c.r, c.g, c.b, 0.65 * a), 2.0 * K, true)
		var fs := int(22 * K * (r / (33.0 * K)) * 0.85) if k != "pause" else int(15 * K)
		_text(str(b.icon), b.c + Vector2(0, fs * 0.25 - (4.0 * K if b.sub != "" else -fs * 0.1)), fs, Color(c.r, c.g, c.b, a) if not ready else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1, false)
		if b.sub != "":
			_text(str(b.sub), b.c + Vector2(0, r * 0.62), int((13 if k == "mis" else (12 if k == "nuke" else (10 if k == "od" else 8))) * K), Color(c.r, c.g, c.b, a), HORIZONTAL_ALIGNMENT_CENTER, -1, false)
	for k in pressed.keys():
		pressed[k] = pressed[k] - get_process_delta_time()
		if pressed[k] <= 0:
			pressed.erase(k)
	if intro_on:
		_draw_intro(s)
