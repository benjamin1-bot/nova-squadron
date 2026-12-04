extends Node
## PlayStation-/Gamepad-Steuerung (DualShock 4 / DualSense, auch Xbox):
## Linker Stick / Steuerkreuz = fliegen, Rechter Stick = zielen,
## Kreuz = Raketen, Kreis = Rolle, Quadrat = Overdrive, Dreieck = Nova-Bombe,
## L1/R1 = Rolle, Options = Pause. In Menüs: Steuerkreuz/Stick wählt, Kreuz bestätigt.

var M
var _aim_on := false

func setup(main) -> void:
	M = main
	process_mode = Node.PROCESS_MODE_ALWAYS

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var g0 = M.game
		var pl: bool = g0 != null and str(g0.state) == "play" and not get_tree().paused
		if pl:
			match ev.keycode:
				KEY_SPACE: g0.fire_missiles()
				KEY_SHIFT: g0.do_roll()
				KEY_E: if g0.has_method("try_overdrive"): g0.try_overdrive()
				KEY_Q: g0.fire_nuke()
				KEY_ESCAPE, KEY_P: g0.pause_game()
		return
	if not (ev is InputEventJoypadButton) or not ev.pressed:
		return
	var g = M.game
	var playing: bool = g != null and str(g.state) == "play" and not get_tree().paused
	match ev.button_index:
		JOY_BUTTON_START:
			if playing:
				g.pause_game()
				get_viewport().set_input_as_handled()
		JOY_BUTTON_A:
			if playing:
				g.fire_missiles()
				get_viewport().set_input_as_handled()
		JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if playing:
				g.do_roll()
				get_viewport().set_input_as_handled()
		JOY_BUTTON_X:
			if playing and g.has_method("try_overdrive"):
				g.try_overdrive()
				get_viewport().set_input_as_handled()
		JOY_BUTTON_Y:
			if playing:
				g.fire_nuke()
				get_viewport().set_input_as_handled()

func _process(_dt: float) -> void:
	if Input.get_connected_joypads().is_empty():
		return
	# rechter Stick: Zielen (wie der Ziel-Stick auf dem Handy)
	var ax := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ay := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	var a := Vector2(ax, -ay)
	if a.length() > 0.2:
		M.aim = a.limit_length(1.0)
		_aim_on = true
	elif _aim_on:
		M.aim = Vector2.ZERO
		_aim_on = false
	# Menüs: immer einen Knopf fokussieren, damit Steuerkreuz + Kreuz funktionieren
	var vp := get_viewport()
	var fo := vp.gui_get_focus_owner()
	if fo == null or not fo.is_visible_in_tree():
		var b := _first_button(M.menu) if M.menu != null else null
		if b != null:
			b.grab_focus()

func _first_button(n: Node) -> Button:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return null
	if n is Button and not (n as Button).disabled and (n as Button).focus_mode != Control.FOCUS_NONE:
		return n
	for c in n.get_children():
		var r := _first_button(c)
		if r != null:
			return r
	return null
