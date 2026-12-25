extends Control
## Phone and tablet controls: a floating stick on the left, drag anywhere else on the right to look, buttons on the right edge.
## Only on touch devices (iOS, Android, phone browsers) or with --touch. Buttons send the same actions the keyboard does.

var main: Node
const BTN := [  # label, action, column from the right, row from the bottom, radius scale
	["FIRE", "shoot", 0, 0, 1.35], ["JUMP", "jump", 1, 0, 1.0], ["AIM", "aim_toggle", 0, 1, 1.0], ["CAR", "use", 1, 1, 1.0],
	["RUN", "run", 2, 0, 1.0], ["SWAP", "swap", 2, 1, 0.85], ["MAP", "map", 0, 2, 0.85], ["II", "ui_cancel", 1, 2, 0.85]]
var stick_id := -1; var stick_o := Vector2.ZERO; var stick_v := Vector2.ZERO
var look_id := -1
var held := {}  # touch index -> action held by a button
var font: Font
const CLOSE := ["CLOSE", "map", 0, 0, 1.35]  # the only button over the big map: a phone has no M or Esc
var on_map := false

static func wanted() -> bool:
	return "--touch" in OS.get_cmdline_user_args() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or OS.has_feature("web") and bool(JavaScriptBridge.eval("navigator.maxTouchPoints > 1 && /Mac/.test(navigator.platform)", true))  # iPadOS Safari says Mac

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE  # anchors alone keep the size at zero, and every button lands off the screen
	resized.connect(queue_redraw)
	Engine.set_meta("touch", true)
	for ev in InputMap.action_get_events("shoot"):  # a tap anywhere would fire: on touch, only the FIRE button shoots
		if ev is InputEventMouseButton: InputMap.action_erase_event("shoot", ev)
	font = ThemeDB.fallback_font

func _r() -> float: return clampf(minf(size.x, size.y) * 0.075, 34.0, 90.0)

func _btn_pos(b: Array) -> Vector2:
	var r := _r(); var gap := r * 2.35
	return Vector2(size.x - r * 1.6 - b[2] * gap, size.y - r * 1.6 - b[3] * gap)

func _live() -> bool: return main != null and main.get("state") == "play"

func _input(e: InputEvent) -> void:
	if not _live():
		if stick_id >= 0 or not held.is_empty(): _reset()
		if main != null and main.get("state") == "map" and e is InputEventScreenTouch and e.pressed and e.position.distance_to(_btn_pos(CLOSE)) < _r() * CLOSE[4]:
			main.close_map(); get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		var sh = main.get("shops")
		if e.pressed and sh != null and sh.tap(e.position): get_viewport().set_input_as_handled(); return  # the gun counter's rows
		if e.pressed:
			for b in BTN:
				if e.position.distance_to(_btn_pos(b)) < _r() * b[4]:
					held[e.index] = b[1]; _act(b[1], true); get_viewport().set_input_as_handled(); queue_redraw(); return
			if e.position.x < size.x * 0.45 and stick_id < 0:
				stick_id = e.index; stick_o = e.position; stick_v = Vector2.ZERO
			elif look_id < 0: look_id = e.index
			get_viewport().set_input_as_handled()
		else:
			if held.has(e.index): _act(held[e.index], false); held.erase(e.index)
			if e.index == stick_id: stick_id = -1; stick_v = Vector2.ZERO; _move()
			if e.index == look_id: look_id = -1
			get_viewport().set_input_as_handled()
		queue_redraw()
	elif e is InputEventScreenDrag:
		if e.index == stick_id:
			stick_v = ((e.position - stick_o) / (_r() * 1.4)).limit_length(1.0); _move(); queue_redraw()
		elif e.index == look_id:
			var p: Node = main.get("player")
			if p:
				var s: float = p.get("sens")
				p.set("yaw", p.get("yaw") - e.relative.x * 0.007 * s)
				p.set("pitch", clampf(p.get("pitch") - e.relative.y * 0.005 * s, -1.1, 0.35)); p.set("look_t", 0.0)
		get_viewport().set_input_as_handled()

func _act(a: String, on: bool) -> void:
	var ev := InputEventAction.new(); ev.action = a; ev.pressed = on; ev.strength = 1.0 if on else 0.0
	Input.parse_input_event(ev)

func _move() -> void:
	var v := stick_v
	for pair in [["right", v.x], ["left", -v.x], ["back", v.y], ["forward", -v.y]]:
		if pair[1] > 0.12: Input.action_press(pair[0], minf(pair[1] * 1.15, 1.0))
		else: Input.action_release(pair[0])

func _reset() -> void:
	for i in held: _act(held[i], false)
	held.clear(); stick_id = -1; look_id = -1; stick_v = Vector2.ZERO; _move(); queue_redraw()

## The canvas a phone lays its menus and buttons out on: 480 units across the short side (720 on a tablet), whatever its pixels.
static func fit(w: Window) -> void:
	var short := minf(w.size.x, w.size.y) / maxf(DisplayServer.screen_get_scale(), 1.0); var n := 720 if short >= 700.0 else 480
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS; w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND; w.content_scale_size = Vector2i(n, n)

## QA: every button is whole and on the screen, and the buttons keep clear of the stick.
func qa_on_screen() -> bool:
	var all := Rect2(Vector2.ZERO, get_viewport_rect().size)
	return size.is_equal_approx(all.size) and BTN.all(func(b): return all.encloses(Rect2(_btn_pos(b) - Vector2.ONE * _r() * b[4], Vector2.ONE * 2.0 * _r() * b[4])) and _btn_pos(b).x > size.x * 0.4)

## QA hook: push the stick as if a thumb held it.
func qa_stick(v: Vector2) -> void:
	stick_v = v.limit_length(1.0); _move(); queue_redraw()

func _process(_dt: float) -> void:
	var map_up: bool = main != null and main.get("state") == "map"
	var on := _live() or map_up
	if visible != on: visible = on
	if on_map != map_up: on_map = map_up; queue_redraw()

func _draw() -> void:
	var r := _r()
	if on_map: _button(CLOSE, false); return
	var base := stick_o if stick_id >= 0 else Vector2(r * 2.2, size.y - r * 2.2 - 150.0)  # above the radar
	draw_circle(base, r * 1.4, Color(1, 1, 1, 0.10)); draw_arc(base, r * 1.4, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0, true)
	draw_circle(base + stick_v * r * 1.4, r * 0.6, Color(1, 1, 1, 0.45))
	for b in BTN: _button(b, b[1] in held.values())

func _button(b: Array, down: bool) -> void:
	var c := _btn_pos(b); var rr: float = _r() * b[4]
	var fill := Color(0.75, 0.16, 0.13, 0.75 if down else 0.55) if b[1] == "shoot" else Color(0, 0, 0, 0.55 if down else 0.35)
	draw_circle(c, rr, fill); draw_arc(c, rr, 0, TAU, 40, Color(1, 1, 1, 0.4), 2.0, true)
	var fs := int(rr * 0.42); var w := font.get_string_size(b[0], HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9))
