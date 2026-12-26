extends Node
## Controllers: Xbox, PlayStation, Switch Pro and the Steam Deck's own buttons. main.gd owns one of these.
## On foot: left stick walks, right stick looks, LT aims, RT shoots, A runs, X jumps, B reloads, Y gets in, LB and RB change guns.
## In a car: RT gas, LT brake, left stick steers, A goes faster, LB shoots, left and right on the D-pad change the station.
## Anywhere: D-pad up switches hero, right stick click looks back, View opens the map, Menu pauses.
## `on` says the controller was the last thing touched: prompts name its buttons then, and keys again after a key press.
const DEAD := 0.18
const BUTTONS := [["run", JOY_BUTTON_A], ["jump", JOY_BUTTON_X], ["reload", JOY_BUTTON_B], ["use", JOY_BUTTON_Y], ["look_back", JOY_BUTTON_RIGHT_STICK], ["map", JOY_BUTTON_BACK], ["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]
const SONY := {"A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2", "View": "Create", "Menu": "Options"}
var main: Node
var on := false
var device := 0
var row := 0  # the shop row picked with the D-pad
var _held := {}
var _rows := 0

func _ready() -> void:
	for b in BUTTONS:
		if not InputMap.has_action(b[0]): continue
		var ev := InputEventJoypadButton.new(); ev.button_index = b[1]; ev.device = -1
		if not InputMap.action_has_event(b[0], ev): InputMap.action_add_event(b[0], ev)  # (a scene reload keeps the map)
	on = Engine.get_meta("pad", false)  # a drive into the next town reloads the scene: the controller is still in his hands

func _exit_tree() -> void: _let_go()

## What a button is called on the controller in his hands.
func glyph(b: String) -> String:
	var n := Input.get_joy_name(device).to_lower()
	return SONY.get(b, b) if "dualsense" in n or "dualshock" in n or "ps4" in n or "ps5" in n or "sony" in n or "playstation" in n else b

## "Hold {LT}" with the real names filled in.
func names(t: String) -> String:
	for b in SONY: t = t.replace("{%s}" % b, glyph(b))
	return t

## A prompt for whoever is playing: "(E)" is a key, so it names the button instead.
func prompt(t: String) -> String: return t.replace("(E)", "(%s)" % glyph("Y")) if on else t

func _switch(to: bool, dev := 0) -> void:
	if to: device = dev
	if to == on: return
	on = to; Engine.set_meta("pad", on)
	if not on: _let_go()
	main.pad_changed()

func _stick(x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(device, x), Input.get_joy_axis(device, y)); var l := v.length()
	return Vector2.ZERO if l < DEAD else v / l * minf(1.0, (l - DEAD) / (0.95 - DEAD))

func _press(a: String, f: float) -> void:
	if f > 0.02: Input.action_press(a, minf(f, 1.0)); _held[a] = true
	elif _held.has(a): Input.action_release(a); _held.erase(a)

func _let_go() -> void:
	for a in _held.keys(): Input.action_release(a)
	_held.clear()
	if main and is_instance_valid(main.get("player")): main.player.pad_aim = false

func _process(dt: float) -> void:
	if on: tick(dt, _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y), _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y), Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT), Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER))

## One frame of sticks and triggers. QA calls it with made-up ones.
func tick(dt: float, left: Vector2, right: Vector2, lt: float, rt: float, lb: bool) -> void:
	if main.state == "map":
		_let_go(); var m: Control = main.map
		m.pan += left * m.zoom * 0.9 * dt
		if lt > 0.1 or rt > 0.1: m.zoom_by(pow(3.0, (lt - rt) * dt))
		return
	if main.ui.mode == "credits" and main.ui.credit_roll: main.ui.credit_roll.scroll_vertical += int(signf(left.y + right.y) * ceilf(absf(left.y + right.y) * 900.0 * dt))
	if main.state != "play" or main.player == null or main.action == null: _let_go(); return
	var n: int = main.shops.pad_rows().size() if main.shops else 0
	if n != _rows: _rows = n; row = 0; main.shops.pad_mark(0)  # a counter opened, or a different one
	var driving: bool = main.action.car != null; var p: Node = main.player
	_press("left", -left.x); _press("right", left.x)
	_press("forward", rt if driving else -left.y); _press("back", lt if driving else left.y)
	p.pad_aim = not driving and lt > 0.35
	_press("shoot", 1.0 if (lb if driving else rt > 0.35) else 0.0)
	if right != Vector2.ZERO:  # gentle near the middle for aiming, quick at the edge for turning round
		var v := right * right.length() * (0.5 if p.aiming else 1.0)
		p.yaw -= v.x * 3.2 * p.sens * dt; p.pitch = clampf(p.pitch - v.y * 2.0 * p.sens * dt * (-1.0 if p.inv else 1.0), -1.1, 0.35); p.look_t = 0.0

func _input(e: InputEvent) -> void:
	if (e is InputEventJoypadButton and e.pressed) or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5): _switch(true, e.device)
	elif (e is InputEventKey or e is InputEventMouseButton) and e.pressed or (e is InputEventMouseMotion and e.screen_relative.length() > 6.0): _switch(false)
	if not (e is InputEventJoypadButton and e.pressed): return
	if button(e.button_index): get_viewport().set_input_as_handled()

## The buttons that mean different things in different places. True when this one was used here.
func button(b: JoyButton) -> bool:
	var ui: Node = main.ui
	if main.state == "map":
		match b:
			JOY_BUTTON_A: main.map.drop_pin()
			JOY_BUTTON_Y: main.next_town()
			JOY_BUTTON_START: main.close_map()
			_: return false
		return true
	if b == JOY_BUTTON_START:
		if main.state == "play": main.pause_game()
		elif main.state == "pause" and ui.mode == "pause": main.resume()
		else: return false
		return true
	if String(ui.mode).begins_with("settings_") and b in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		ui.next_tab(-1 if b == JOY_BUTTON_LEFT_SHOULDER else 1); return true
	if main.state != "play" or main.action == null: return false
	var rows: Array = main.shops.pad_rows() if main.shops else []
	if not rows.is_empty():
		match b:
			JOY_BUTTON_DPAD_UP: row = posmod(row - 1, rows.size()); main.shops.pad_mark(row); return true
			JOY_BUTTON_DPAD_DOWN: row = posmod(row + 1, rows.size()); main.shops.pad_mark(row); return true
			JOY_BUTTON_A: (rows[mini(row, rows.size() - 1)] as Button).pressed.emit(); main.shops.pad_mark(row); return true
	var driving: bool = main.action.car != null
	match b:
		JOY_BUTTON_DPAD_UP: main.switch_to(main.next_hero())
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if not driving: return false
			main.audio.next_station(1 if b == JOY_BUTTON_DPAD_RIGHT else -1)
		JOY_BUTTON_RIGHT_SHOULDER: main.action.next_weapon(1)
		JOY_BUTTON_LEFT_SHOULDER:
			if driving: return false  # held down, it shoots
			main.action.next_weapon(-1)
		_: return false
	return true

## A kick in the hands: a shot, a hit, a crash. Only while the controller is what he's playing with.
func buzz(weak: float, strong: float, secs: float) -> void:
	if on and main.settings.get("rumble", true) and main.qa == "": Input.start_joy_vibration(device, weak, strong, secs)
