extends CanvasLayer
## Hauptmenü, Hangar, Weltauswahl, Einstellungen, Anleitung, Bestenliste, Pause

var M
var root: Control
var panel: Panel
var title: Label
var content: VBoxContainer

const UPG := [
	{"k": "armor", "n": "PANZERUNG", "d": "−10 % Schaden je Stufe"},
	{"k": "regen", "n": "SCHILDGENERATOR", "d": "Schild lädt 25 % schneller"},
	{"k": "gun", "n": "GRUNDWAFFE", "d": "+15 % Schaden"},
	{"k": "mis", "n": "RAKETENSCHACHT", "d": "+2 Raketen"},
	{"k": "roll", "n": "MANÖVRIERDÜSEN", "d": "Rolle 20 % schneller bereit"},
	{"k": "nuke", "n": "ATOMLAGER", "d": "+1 Atombombe zum Start je 2 Stufen"},
]
const UPCOST := [180, 420, 800, 1300]
const DIFFS := ["LEICHT", "NORMAL", "SCHWER"]

func setup(main) -> void:
	M = main
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

func _style(bg: Color, border: Color, rad := 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func btn(txt: String, f: Callable, w := 420.0, h := 64.0, fs := 26) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _style(Color(0.04, 0.1, 0.18, 0.78), Color(0.35, 0.85, 1.0, 0.85)))
	b.add_theme_stylebox_override("hover", _style(Color(0.08, 0.2, 0.32, 0.85), Color(0.5, 0.95, 1.0, 1.0)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.15, 0.4, 0.55, 0.9), Color(0.7, 1.0, 1.0, 1.0)))
	b.add_theme_stylebox_override("disabled", _style(Color(0.05, 0.06, 0.08, 0.6), Color(0.3, 0.35, 0.4, 0.6)))
	b.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0))
	b.pressed.connect(func():
		M.audio.sfx("cube", -6.0, 0.0)
		f.call())
	return b

func lab(txt: String, fs := 22, col := Color(0.85, 0.95, 1.0)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func clear() -> void:
	for c in root.get_children():
		c.queue_free()

func _frame(t: String, w := 760.0, h := 600.0) -> VBoxContainer:
	clear()
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.02, 0.05, 0.1, 0.82), Color(0.35, 0.85, 1.0, 0.7), 22))
	p.position = Vector2((1280 - w) / 2, (720 - h) / 2)
	p.size = Vector2(w, h)
	root.add_child(p)
	var v := VBoxContainer.new()
	v.position = Vector2(20, 16)
	v.size = Vector2(w - 40, h - 32)
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	p.add_child(v)
	v.add_child(lab(t, 38, Color(0.55, 0.95, 1.0)))
	return v

func _back(v: VBoxContainer) -> void:
	var c := CenterContainer.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(c)
	c.add_child(btn("ZURÜCK", show_main, 300, 58))

# ---------- Hauptmenü ----------
func _vs() -> Vector2:
	return root.get_viewport_rect().size

func _sbtn(txt: String, f: Callable, bg: Color, border: Color, fc: Color, w: float, h: float, fs: int, glow := Color(0, 0, 0, 0), rad := 14) -> Button:
	var b := btn(txt, f, w, h, fs)
	var n := _style(bg, border, rad)
	if glow.a > 0.0:
		n.shadow_color = glow
		n.shadow_size = 14
	var hv := n.duplicate() as StyleBoxFlat
	hv.bg_color = bg.lightened(0.12)
	var pr := n.duplicate() as StyleBoxFlat
	pr.bg_color = bg.darkened(0.15)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)
	return b

## Hauptmenü im Aufbau der HTML-Version: links Titel und Knöpfe, rechts Spielstände mit Namen und Schwierigkeit
func show_main() -> void:
	clear()
	visible = true
	var vs := _vs()
	var K := vs.y / 585.0
	var lx := vs.x * 0.04
	var lw := vs.x * 0.42
	var cx := lx + lw / 2.0
	var t := lab("PRISM\nWING", int(46 * K), Color(0.5, 0.85, 1.0))
	t.add_theme_constant_override("outline_size", int(10 * K))
	t.add_theme_color_override("font_outline_color", Color(0.05, 0.2, 0.4, 0.8))
	t.add_theme_constant_override("line_spacing", int(-10 * K))
	t.position = Vector2(lx, 62 * K)
	t.size = Vector2(lw, 110 * K)
	root.add_child(t)
	var st := lab("F L U G   D U R C H   D A S   T R Ü M M E R F E L D", int(14 * K), Color(0.75, 0.82, 0.92, 0.85))
	st.position = Vector2(lx - 40, 176 * K)
	st.size = Vector2(lw + 80, 24 * K)
	root.add_child(st)
	var ln := ColorRect.new()
	ln.color = Color(0.37, 0.89, 1.0, 0.35)
	ln.position = Vector2(cx - 50 * K, 210 * K)
	ln.size = Vector2(100 * K, 2)
	root.add_child(ln)
	var s: Dictionary = M.get_save()
	var ng := _sbtn("N E U E S   S P I E L", func(): M.start_game(int(s.get("world", 0))), Color(0.47, 0.86, 1.0), Color(0.75, 0.95, 1.0), Color(0.04, 0.08, 0.14), 310 * K, 56 * K, int(22 * K), Color(0.37, 0.89, 1.0, 0.35))
	ng.position = Vector2(cx - 155 * K, 233 * K)
	root.add_child(ng)
	var hg := _sbtn("⚒  H A N G A R\n◆ %d KRISTALLE · UPGRADES" % int(s.get("cr", 0)), show_hangar, Color(1.0, 0.76, 0.3), Color(1.0, 0.88, 0.55), Color(0.2, 0.1, 0.02), 362 * K, 76 * K, int(17 * K), Color(1.0, 0.7, 0.2, 0.3))
	hg.position = Vector2(cx - 181 * K, 309 * K)
	root.add_child(hg)
	var small := [["★  REKORDE", show_scores], ["?  ANLEITUNG", show_help], ["⚙  OPTIONEN", show_settings], ["✦  ENTWICKLER", show_worlds]]
	for i in 4:
		var sb := _sbtn(small[i][0], small[i][1], Color(0.03, 0.12, 0.18, 0.55), Color(0.37, 0.89, 1.0, 0.45), Color(0.7, 0.9, 1.0), 252 * K, 44 * K, int(14 * K), Color(0, 0, 0, 0), 10)
		sb.position = Vector2(cx - 258 * K + (i % 2) * 264 * K, 398 * K + (i / 2) * 54 * K)
		root.add_child(sb)
	# Spielstände
	var px := vs.x * 0.465
	var pw := vs.x * 0.51
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.04, 0.1, 0.18, 0.55), Color(0.37, 0.89, 1.0, 0.3), 14))
	p.position = Vector2(px, 205 * K)
	p.size = Vector2(pw, 184 * K)
	root.add_child(p)
	var sl := lab("S P I E L S T A N D", int(13 * K), Color(0.7, 0.85, 0.95, 0.8))
	sl.position = Vector2(px, 212 * K)
	sl.size = Vector2(pw, 22 * K)
	root.add_child(sl)
	var cur: int = M.cur_slot()
	var bw := (pw - 48 * K) / 3.0
	for i in 3:
		var d: Dictionary = M.get_slot(i)
		var used := d.has("name") or d.has("hs") or d.has("world")
		var top := ("▶ " + str(d.get("name", "PILOT %d" % (i + 1)))) if used else "+ NEU"
		var bot := ("WELT %d · ◆ %d" % [int(d.get("world", 0)) + 1, int(d.get("cr", 0))]) if used else "PLATZ %d" % (i + 1)
		var idx := i
		var on := i == cur
		var b := _sbtn(top + "\n" + bot, func():
			M.set_slot(idx)
			show_main(), Color(0.28, 0.24, 0.1, 0.55) if on else Color(0.05, 0.1, 0.2, 0.6), Color(1.0, 0.85, 0.4, 0.9) if on else Color(0.37, 0.89, 1.0, 0.3), Color(1.0, 0.95, 0.85), bw, 72 * K, int(15 * K), Color(0, 0, 0, 0), 12)
		b.position = Vector2(px + 16 * K + i * (bw + 8 * K), 243 * K)
		root.add_child(b)
	var le := LineEdit.new()
	le.text = str(s.get("name", "PILOT %d" % (cur + 1)))
	le.max_length = 10
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	le.add_theme_font_size_override("font_size", int(17 * K))
	le.add_theme_stylebox_override("normal", _style(Color(0.02, 0.06, 0.12, 0.7), Color(1.0, 0.85, 0.4, 0.6), 10))
	le.add_theme_stylebox_override("focus", _style(Color(0.02, 0.06, 0.12, 0.8), Color(1.0, 0.9, 0.5, 0.9), 10))
	le.position = Vector2(px + pw * 0.16, 328 * K)
	le.size = Vector2(pw * 0.43, 44 * K)
	le.text_changed.connect(func(tx: String): M.put_save("name", tx.to_upper()))
	root.add_child(le)
	var pen := lab("✎", int(20 * K), Color(1.0, 0.85, 0.4))
	pen.position = Vector2(px + pw * 0.6, 334 * K)
	pen.size = Vector2(30 * K, 30 * K)
	root.add_child(pen)
	var dif := int(s.get("diff", 1))
	var db := _sbtn("⚔  " + DIFFS[dif], func():
		M.put_save("diff", (dif + 1) % 3)
		show_main(), Color(0.03, 0.12, 0.18, 0.55), Color(0.37, 0.89, 1.0, 0.45), Color(0.7, 0.9, 1.0), pw * 0.23, 48 * K, int(15 * K), Color(0, 0, 0, 0), 10)
	db.position = Vector2(px + pw * 0.67, 326 * K)
	root.add_child(db)

# ---------- Hangar ----------
func show_hangar() -> void:
	var v := _frame("HANGAR", 960, 700)
	var s: Dictionary = M.get_save()
	var cr := int(s.get("cr", 0))
	v.add_child(lab("◆ %d KRISTALLE  –  Kristalle gibt es für Bosse, große Gegner und komplette Würfelreihen" % cr, 18, Color(1.0, 0.85, 0.4)))
	# Schiffswahl
	var shipsel := str(s.get("shipsel", "prism"))
	var owned: Array = s.get("ships", ["prism"])
	var sr := HBoxContainer.new()
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_theme_constant_override("separation", 12)
	v.add_child(sr)
	for sd in M.game.SHIPS if M.game != null else []:
		var sid: String = sd.id
		var has := owned.has(sid)
		var label := "%s\n%s\n%s" % [sd.n, sd.d, ("◉ GEWÄHLT" if sid == shipsel else ("WÄHLEN" if has else "◆ %d KAUFEN" % int(sd.cost)))]
		var acc: Color = sd.acc
		var b := _sbtn(label, func():
			var s3: Dictionary = M.get_save()
			var ow: Array = s3.get("ships", ["prism"])
			if not ow.has(sid):
				if int(s3.get("cr", 0)) < int(sd.cost):
					return
				M.put_save("cr", int(s3.get("cr", 0)) - int(sd.cost))
				ow.append(sid)
				M.put_save("ships", ow)
			M.put_save("shipsel", sid)
			show_hangar(), Color(acc.r * 0.25, acc.g * 0.25, acc.b * 0.25, 0.7), acc if sid == shipsel else Color(acc.r, acc.g, acc.b, 0.45), Color(1, 1, 1), 270, 92, 15, Color(0, 0, 0, 0), 12)
		sr.add_child(b)
	v.add_child(lab("Das gewählte Schiff gilt ab dem nächsten Start.", 13, Color(0.6, 0.75, 0.85)))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	var up: Dictionary = s.get("up", {})
	for u in UPG:
		var lv := int(up.get(u.k, 0))
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(420, 80)
		var info := Label.new()
		info.text = "%s  %s\n%s" % [u.n, "●".repeat(lv) + "○".repeat(4 - lv), u.d]
		info.add_theme_font_size_override("font_size", 17)
		info.custom_minimum_size = Vector2(270, 70)
		row.add_child(info)
		var cost: int = UPCOST[lv] if lv < 4 else 0
		var key: String = u.k
		var buy := func():
			var s2: Dictionary = M.get_save()
			var up2: Dictionary = s2.get("up", {})
			var l2 := int(up2.get(key, 0))
			if l2 >= 4 or int(s2.get("cr", 0)) < UPCOST[l2]:
				return
			M.put_save("cr", int(s2.get("cr", 0)) - UPCOST[l2])
			up2[key] = l2 + 1
			M.put_save("up", up2)
			show_hangar()
		var b := btn("MAX" if lv >= 4 else "◆ %d" % cost, buy, 140, 58, 20)
		b.disabled = lv >= 4 or cr < cost
		row.add_child(b)
		g.add_child(row)
	_back(v)

# ---------- Weltauswahl ----------
func show_worlds() -> void:
	var v := _frame("ENTWICKLER-MODUS", 1000, 660)
	v.add_child(lab("WELT WÄHLEN · TESTLÄUFE ZÄHLEN NICHT FÜR HIGHSCORE/SPEICHERSTAND", 15, Color(0.62, 0.78, 0.88)))
	var tg := HBoxContainer.new()
	tg.alignment = BoxContainer.ALIGNMENT_CENTER
	tg.add_theme_constant_override("separation", 12)
	v.add_child(tg)
	var endless: bool = M.get_meta_val("dev_endless", false)
	var god: bool = M.get_meta_val("dev_god", false)
	tg.add_child(btn("∞ ENDLOS: " + ("AN" if endless else "AUS"), func():
		M.put_meta_val("dev_endless", not endless)
		show_worlds(), 300, 50, 18))
	tg.add_child(btn("UNVERWUNDBAR: " + ("AN" if god else "AUS"), func():
		M.put_meta_val("dev_god", not god)
		show_worlds(), 340, 50, 18))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for i in M.WORLDS.size():
		var idx: int = i
		g.add_child(btn(M.WORLDS[i].name, func(): M.start_game(idx), 310, 62, 17))
	_back(v)

# ---------- Einstellungen ----------
func show_settings() -> void:
	var v := _frame("OPTIONEN", 640, 640)
	var s: Dictionary = M.get_save()
	var mus: bool = s.get("music", true)
	var snd: bool = s.get("sound", true)
	var dif := int(s.get("diff", 1))
	var c := VBoxContainer.new()
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 14)
	v.add_child(c)
	c.add_child(btn("MUSIK: " + ("AN" if mus else "AUS"), func():
		M.put_save("music", not mus)
		M.audio.set_music(not mus)
		show_settings()))
	c.add_child(btn("EFFEKTE: " + ("AN" if snd else "AUS"), func():
		M.put_save("sound", not snd)
		M.audio.sfx_on = not snd
		show_settings()))
	var gm := str(M.get_meta_val("gfx", "AUTO"))
	c.add_child(btn("GRAFIK: " + gm, func():
		var order := ["AUTO", "HOCH", "MITTEL", "NIEDRIG"]
		M.put_meta_val("gfx", order[(order.find(gm) + 1) % 4])
		show_settings()))
	var aa: bool = s.get("auto", false)
	c.add_child(btn("◎ AUTO-ZIELEN: " + ("AN" if aa else "AUS"), func():
		M.put_save("auto", not aa)
		show_settings()))
	c.add_child(btn("SCHWIERIGKEIT: " + DIFFS[dif], func():
		M.put_save("diff", (dif + 1) % 3)
		show_settings()))
	c.add_child(btn("FORTSCHRITT ZURÜCKSETZEN", func():
		M.put_save("world", 0)
		show_settings()))
	_back(v)

# ---------- Anleitung ----------
func show_help() -> void:
	var v := _frame("ANLEITUNG", 960, 640)
	var t := lab("""STEUERN: Mit dem Finger auf der linken Bildschirmhälfte ziehen. Das Schiff schießt automatisch und visiert Gegner vor dir an (grüner Kreis).

RAKETEN: suchen sich die stärksten Gegner. Sie laden sich langsam wieder auf.
☢ ATOMBOMBE: zerstört alle Gegner und Schüsse im Bild.
ROLLE: kurz unverwundbar gegen Schüsse und schneller zur Seite.

POWER-UPS: LASER (blau), STREUFEUER (grün), PLASMA (pink) – mehrfach einsammeln für höhere Stufen. Treffer kosten Stufen.
Reparatur, Schutzschild, Raketen und Atombomben gibt es ebenfalls.

BOSSE: Erst die markierten Waffen zerstören, dann den Kern (gelb). Das Panzertor öffnet sich regelmäßig.
PASSAGEN: Grüne Schalter abschießen öffnet Tore und schaltet Laser ab.
ENERGIEWÜRFEL: Alle einer Reihe einsammeln gibt Kristalle für den Hangar.""", 19)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.custom_minimum_size = Vector2(900, 440)
	v.add_child(t)
	_back(v)

# ---------- Bestenliste ----------
func show_scores() -> void:
	var v := _frame("★ HIGHSCORES", 640, 600)
	var hs: Array = M.get_meta_val("hst", [])
	var txt := ""
	for i in mini(10, hs.size()):
		txt += "%2d.   %-10s %8d   Welle %d\n" % [i + 1, str(hs[i][2]) if hs[i].size() > 2 else "-", int(hs[i][0]), int(hs[i][1])]
	if txt == "":
		txt = "Noch keine Einträge – los geht's!"
	v.add_child(lab(txt, 24))
	_back(v)

# ---------- Pause / Game Over / Sektor-Auswertung im HTML-Design ----------
func _overlay(alpha := 0.6) -> Control:
	clear()
	visible = true
	var bg := ColorRect.new()
	bg.color = Color(0.008, 0.03, 0.08, alpha)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	return bg

func _big(txt: String, f: Callable, alt := false) -> Button:
	var K := _vs().y / 585.0
	if alt:
		return _sbtn(txt, f, Color(0, 0, 0, 0.0), Color(0.37, 0.89, 1.0, 0.5), Color(0.37, 0.89, 1.0), 300 * K, 50 * K, int(18 * K), Color(0, 0, 0, 0), 26)
	return _sbtn(txt, f, Color(0.47, 0.86, 1.0), Color(0.75, 0.95, 1.0), Color(0.02, 0.07, 0.11), 300 * K, 50 * K, int(18 * K), Color(0.37, 0.89, 1.0, 0.35), 26)

func _title(txt: String, fs: float, y: float) -> void:
	var K := _vs().y / 585.0
	var l := lab(txt, int(fs * K), Color(0.55, 0.9, 1.0))
	l.add_theme_constant_override("outline_size", int(8 * K))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.25, 0.45, 0.8))
	l.position = Vector2(0, y * K)
	l.size = Vector2(_vs().x, fs * K * 2.4)
	root.add_child(l)

func _col_at(x: float, y: float, items: Array) -> void:
	var K := _vs().y / 585.0
	var yy := y * K
	for it in items:
		var c: Control = it
		c.position = Vector2(x - c.custom_minimum_size.x / 2.0, yy)
		root.add_child(c)
		yy += c.custom_minimum_size.y + 12 * K

func show_pause() -> void:
	_overlay(0.7)
	var vs := _vs()
	_title("PAUSE", 40, 40)
	if M.game != null and M.game.has_method("challenge_text"):
		var ctl := lab(M.game.challenge_text(), int(14 * (_vs().y / 585.0)), Color(1.0, 0.88, 0.5))
		ctl.position = Vector2(0, 118 * (_vs().y / 585.0))
		ctl.size = Vector2(_vs().x, 60 * (_vs().y / 585.0))
		root.add_child(ctl)
	var s: Dictionary = M.get_save()
	var mus: bool = s.get("music", true)
	var opts := HBoxContainer.new()
	opts.custom_minimum_size = Vector2(420, 40)
	opts.alignment = BoxContainer.ALIGNMENT_CENTER
	opts.add_theme_constant_override("separation", 10)
	opts.add_child(_sbtn("♫ MUSIK: " + ("AN" if mus else "AUS"), func():
		M.put_save("music", not mus)
		M.audio.set_music(not mus)
		show_pause(), Color(0.04, 0.12, 0.2, 0.6), Color(0.37, 0.89, 1.0, 0.4), Color(0.75, 0.91, 1.0), 200, 40, 15, Color(0, 0, 0, 0), 10))
	var gm := str(M.get_meta_val("gfx", "AUTO"))
	opts.add_child(_sbtn("GRAFIK: " + gm, func():
		var order := ["AUTO", "HOCH", "MITTEL", "NIEDRIG"]
		M.put_meta_val("gfx", order[(order.find(gm) + 1) % 4])
		M.apply_gfx()
		show_pause(), Color(0.04, 0.12, 0.2, 0.6), Color(0.37, 0.89, 1.0, 0.4), Color(0.75, 0.91, 1.0), 200, 40, 15, Color(0, 0, 0, 0), 10))
	_col_at(vs.x / 2.0, 205, [_big("W E I T E R", func():
		clear()
		get_tree().paused = false), _big("N E U S T A R T", func():
		get_tree().paused = false
		M.start_game(M.widx), true), _big("H A U P T M E N Ü", func():
		get_tree().paused = false
		M.to_menu(), true), opts])

## Game Over wie die HTML-Version: links Punkte, Welle, Rekord und Namenseintrag, rechts die Rekordliste
func show_over(score: int, wave: int) -> void:
	_overlay(0.72)
	var vs := _vs()
	var K := vs.y / 585.0
	var hs: Array = M.get_meta_val("hst", [])
	var rank := 0
	for e in hs:
		if int(e[0]) >= score:
			rank += 1
	var lx := vs.x * 0.3
	_title("JÄGER\nVERLOREN", 44, 30)
	for l in root.get_children():
		if l is Label:
			l.position.x = lx - vs.x / 2.0
	var st := lab("PUNKTE", int(15 * K), Color(0.86, 0.94, 1.0, 0.9))
	var sc := lab(str(score), int(30 * K), Color.WHITE)
	var wv := lab("ERREICHTE WELLE  %d" % wave, int(15 * K), Color(0.86, 0.94, 1.0, 0.9))
	var rk := lab(("NEUER REKORD!" if rank == 0 and score > 0 else ("PLATZ %d DER BESTENLISTE" % (rank + 1) if rank < 10 else "")), int(15 * K), Color(1.0, 0.82, 0.29))
	for c in [st, sc, wv, rk]:
		c.custom_minimum_size = Vector2(420 * K, 30 * K)
	var name_row := HBoxContainer.new()
	name_row.custom_minimum_size = Vector2(380 * K, 44 * K)
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var le := LineEdit.new()
	le.text = str(M.get_save().get("name", "PILOT %d" % (M.cur_slot() + 1)))
	le.max_length = 10
	le.custom_minimum_size = Vector2(200 * K, 40 * K)
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	le.add_theme_font_size_override("font_size", int(16 * K))
	le.add_theme_stylebox_override("normal", _style(Color(0.02, 0.06, 0.12, 0.7), Color(1.0, 0.85, 0.4, 0.6), 10))
	name_row.add_child(le)
	var saved := [false]
	name_row.add_child(_sbtn("EINTRAGEN", func():
		if saved[0]:
			return
		saved[0] = true
		M.put_save("name", le.text.to_upper())
		M.record_score(score, wave)
		show_over_list(), Color(0.04, 0.12, 0.2, 0.6), Color(1.0, 0.78, 0.47, 0.6), Color(1.0, 0.82, 0.29), 140 * K, 40 * K, int(14 * K), Color(0, 0, 0, 0), 10))
	var items: Array = [st, sc, wv, rk]
	if rank < 10 and score > 0:
		items.append(name_row)
	else:
		M.record_score(score, wave)
	items.append(_big("N O C H M A L", func(): M.start_game(M.widx)))
	items.append(_big("M E N Ü", func(): M.to_menu(), true))
	_col_at(lx, 140, items)
	show_over_list()

func show_over_list() -> void:
	var vs := _vs()
	var K := vs.y / 585.0
	var old := root.get_node_or_null("hstlist")
	if old:
		old.free()
	var hs: Array = M.get_meta_val("hst", [])
	var txt := "★ BESTENLISTE\n\n"
	for i in mini(10, hs.size()):
		txt += "%2d.  %-10s  %8d\n" % [i + 1, str(hs[i][2]) if hs[i].size() > 2 else "-", int(hs[i][0])]
	var l := lab(txt, int(15 * K), Color(0.85, 0.95, 1.0))
	l.name = "hstlist"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.position = Vector2(vs.x * 0.58, 90 * K)
	l.size = Vector2(vs.x * 0.36, 420 * K)
	root.add_child(l)

## kleine, halbdurchsichtige Sektor-Auswertung oben (wie #resov)
func show_results(medal: int, rows: Array) -> void:
	var vs := _vs()
	var K := vs.y / 585.0
	var p := Panel.new()
	p.name = "resov"
	p.add_theme_stylebox_override("panel", _style(Color(0.016, 0.04, 0.094, 0.45), Color(0.37, 0.89, 1.0, 0.4), 16))
	var w := 300 * K * 0.85
	p.position = Vector2(vs.x / 2.0 - w / 2.0, vs.y * 0.18)
	p.size = Vector2(w, (60 + rows.size() * 18) * K)
	p.modulate.a = 0.85
	root.add_child(p)
	visible = true
	var cols := [Color(0.6, 0.6, 0.6), Color(0.82, 0.54, 0.29), Color(0.85, 0.9, 0.95), Color(1.0, 0.82, 0.29)]
	var tl := lab("SEKTOR GESICHERT", int(13 * K), Color(0.5, 0.91, 1.0))
	tl.position = Vector2(0, 6 * K)
	tl.size = Vector2(w, 20 * K)
	p.add_child(tl)
	var md := lab(["—", "● BRONZE", "● SILBER", "● GOLD"][medal], int(20 * K), cols[medal])
	md.position = Vector2(0, 24 * K)
	md.size = Vector2(w, 26 * K)
	p.add_child(md)
	for i in rows.size():
		var a := lab(str(rows[i][0]), int(11 * K), Color(0.85, 0.94, 1.0))
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		a.position = Vector2(14 * K, (54 + i * 18) * K)
		a.size = Vector2(w * 0.6, 18 * K)
		p.add_child(a)
		var b := lab(str(rows[i][1]), int(11 * K), Color.WHITE)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.position = Vector2(w * 0.4 - 14 * K, (54 + i * 18) * K)
		b.size = Vector2(w * 0.6, 18 * K)
		p.add_child(b)
	get_tree().create_timer(3.2).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())
