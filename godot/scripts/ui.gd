extends CanvasLayer
## Everything you see on top of the city: the loading card, the opening, the title screen, settings, the pause card and the HUD.
## Look: the open-world loading screen. Inked comic panels of the game's own art in a grid with black gutters,
## a tall condensed wordmark (Anton, OFL, assets/Anton-OFL.txt), a red TIP tag with a Vancouver joke, a spinner
## and a progress bar. The title keeps the live city in one panel of the grid. Futura for everything you read.

const NIGHT := Color("#0c0d10")
const ASPHALT := Color("#15171c")
const CURB := Color("#25272d")
const FOG := Color("#a3a6ad")
const PAPER := Color("#f3f1ec")
const INK := Color("#ffffff")
const RED := Color("#e0362c")
const PINK := Color("#f2b8c6")

## Panels: the key art's five illustrations (cropped out of key-art.png) and the menu paintings, all inked by COMIC.
const KEY := "res://assets/art/key-art.png"
const ART := [
	{"name": "Joshua, Coal Harbour", "tex": KEY, "region": Rect2(32, 32, 2000, 1120), "ink": 0.5},
	{"name": "Dad, Kitsilano", "tex": "res://assets/art/dad.jpg", "ink": 0.35},
	{"name": "Downtown", "tex": "res://assets/art/panel0.jpg", "ink": 0.9},
	{"name": "The tail", "tex": KEY, "region": Rect2(2064, 32, 1104, 544), "ink": 0.5},
	{"name": "Kits Beach", "tex": KEY, "region": Rect2(2064, 608, 1104, 544), "ink": 0.5},
	{"name": "Gastown", "tex": KEY, "region": Rect2(32, 1184, 976, 584), "ink": 0.5},
	{"name": "Expo Line", "tex": KEY, "region": Rect2(1040, 1184, 992, 584), "ink": 0.5},
	{"name": "English Bay", "tex": "res://assets/art/panel1.jpg", "ink": 0.9},
	{"name": "Robson Street", "tex": "res://assets/art/panel2.jpg", "ink": 0.9},
	{"name": "Canada Place", "tex": "res://assets/art/panel3.jpg", "ink": 0.9},
	{"name": "The heist", "tex": "res://assets/art/heist.jpg", "ink": 1.0},
	{"name": "Burrard Bridge", "tex": "res://assets/art/getaway.jpg", "ink": 1.0},
]

## Loading tips. The joke is on the rain, the rent, the traffic and the seagulls, never on people having a hard time.
const TIPS := [
	"If it isn't raining, wait five minutes. If it is raining, wait until April.",
	"A one-bedroom in Yaletown costs more than your getaway car. The car has better parking.",
	"Seagulls at Kits Beach outrank the police. Guard your fries.",
	"The crows remember your face. Never steal from the crows.",
	"The Lions Gate Bridge has three lanes and strong opinions about which way the middle one goes.",
	"The Gastown Steam Clock runs on steam. Your getaway car does not.",
	"Saying sorry to an officer won't lower your wanted level. It is still expected.",
	"Yoga pants count as formal wear from Kitsilano to Whistler.",
	"The North Shore mountains are always watching. Mostly from behind a cloud.",
	"Parking downtown takes cash, cards and a small piece of your soul.",
	"The SkyTrain has no driver. The chase cars have three each.",
	"Every new tower downtown is glass. Check your reflection before the heist.",
	"A hockey playoff run doubles the chaos in the city. Plan accordingly.",
	"Raccoons in Stanley Park have seen more crime than you ever will.",
	"Your landlord just raised the rent while you read this tip.",
	"Tab switches between Joshua and Dad. Dad still has the garage door opener.",
	"Shift to run. Locals only run for the SeaBus.",
	"Esc pauses and saves. The rain keeps going without you.",
]

const COMIC := """
shader_type canvas_item;
// Inks a picture like a comic panel: outlines from the edges, flat colour bands, halftone dots in the shadows.
uniform float ink : hint_range(0.0, 1.0) = 0.8;
uniform float levels = 12.0;
uniform float dots = 0.12;
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 o = TEXTURE_PIXEL_SIZE * 1.3;
	float a = lum(texture(TEXTURE, UV + vec2(-o.x, -o.y)).rgb), b = lum(texture(TEXTURE, UV + vec2(0.0, -o.y)).rgb), c = lum(texture(TEXTURE, UV + vec2(o.x, -o.y)).rgb);
	float d = lum(texture(TEXTURE, UV + vec2(-o.x, 0.0)).rgb), f = lum(texture(TEXTURE, UV + vec2(o.x, 0.0)).rgb);
	float g = lum(texture(TEXTURE, UV + vec2(-o.x, o.y)).rgb), h = lum(texture(TEXTURE, UV + vec2(0.0, o.y)).rgb), i = lum(texture(TEXTURE, UV + vec2(o.x, o.y)).rgb);
	float e = length(vec2(c + 2.0 * f + i - a - 2.0 * d - g, g + 2.0 * h + i - a - 2.0 * b - c));
	float l = lum(t.rgb);
	vec3 s = clamp(mix(vec3(l), t.rgb, 0.92) * 1.12 + 0.03, 0.0, 1.0);  // gentle: no oversaturation, lifted shadows
	s = floor(s * levels + 0.5) / levels;
	vec2 p = FRAGCOORD.xy / 5.0; p = vec2(p.x - p.y, p.x + p.y) * 0.7071;
	float dot_r = (1.0 - l) * 0.62;
	s *= 1.0 - dots * 0.45 * (1.0 - smoothstep(dot_r - 0.06, dot_r, length(fract(p) - 0.5)));
	s = mix(s, vec3(0.06, 0.06, 0.08), smoothstep(0.3, 0.6, e) * ink * 0.55);
	COLOR = vec4(s, COLOR.a);
}
"""

var main: Node
var display: Font
var body: SystemFont
var hud: Label
var cross: Label
var money: Label
var ammo: Label  # gun and rounds, small, under the money
var hp_bg: ColorRect
var ar: ColorRect  # body armour, a thin blue bar over health
var hp: ColorRect
var st_bg: ColorRect
var st: ColorRect  # stamina, under health
var toast: Label
var stars: Label
var goal: Label
var big: Label
var keys: Label
var mode := ""
var screen: Control
var _intro: Tween
var _comic: Shader
var _tex := {}
var _tip := 0
var _title_text := ""
var _built := 0

func _ready() -> void:
	layer = 10
	display = load("res://assets/Anton.woff2")
	body = SystemFont.new(); body.font_names = PackedStringArray(["Futura", "Helvetica Neue"])
	_comic = Shader.new(); _comic.code = COMIC
	_tip = randi() % TIPS.size()
	hud = _label("", 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT); hud.position = Vector2(24, 18)
	hud.add_theme_constant_override("outline_size", 6); hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8)); hud.visible = false; add_child(hud)
	hud.add_theme_font_size_override("font_size", 15); hud.modulate.a = 0.9
	stars = _label("", 26, Color("#ffd23f"), HORIZONTAL_ALIGNMENT_RIGHT, display); stars.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); stars.offset_left = -420; stars.offset_right = -24; stars.offset_top = 12
	money = _label("", 22, Color("#8fe38a"), HORIZONTAL_ALIGNMENT_RIGHT, display); money.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); money.offset_left = -420; money.offset_right = -24; money.offset_top = 46
	ammo = _label("", 14, PAPER, HORIZONTAL_ALIGNMENT_RIGHT); ammo.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); ammo.offset_left = -420; ammo.offset_right = -24; ammo.offset_top = 76
	fps = _label("", 16, PAPER, HORIZONTAL_ALIGNMENT_LEFT); fps.position = Vector2(12, 8); fps.visible = false; add_child(fps)
	hp_bg = ColorRect.new(); hp_bg.color = Color(0, 0, 0, 0.6); hp_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hp_bg.offset_left = 22; hp_bg.offset_right = 242; hp_bg.offset_top = -27; hp_bg.offset_bottom = -19; hp_bg.visible = false; add_child(hp_bg)
	hp = ColorRect.new(); hp.color = Color("#5fd35a"); hp.position = Vector2(1, 1); hp.size = Vector2(218, 6); hp_bg.add_child(hp)
	ar = ColorRect.new(); ar.color = Color("#5ab4ff"); ar.position = Vector2(0, -6); ar.size = Vector2(0, 4); hp_bg.add_child(ar)
	st_bg = ColorRect.new(); st_bg.color = Color(0, 0, 0, 0.6); st_bg.position = Vector2(0, 10); st_bg.size = Vector2(220, 5); hp_bg.add_child(st_bg)
	st = ColorRect.new(); st.color = Color("#f2c94c"); st.position = Vector2(1, 1); st.size = Vector2(218, 3); st_bg.add_child(st)
	goal = _label("", 21, PAPER); goal.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); goal.offset_top = -118; goal.offset_bottom = -78; _goal_place.call_deferred(); get_viewport().size_changed.connect(_goal_place)
	goal.grow_vertical = Control.GROW_DIRECTION_BEGIN  # a second line (the results on a pass) grows the label up, not off the bottom; one line stays put
	big = _label("", 58, Color("#ffd23f"), HORIZONTAL_ALIGNMENT_CENTER, display); big.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); big.offset_top = 150
	keys = _label("", 13, Color(1, 1, 1, .6)); keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); keys.offset_top = -40; keys.offset_bottom = -14
	for l in [stars, goal, big, keys, money, ammo]:
		l.add_theme_constant_override("outline_size", 6); l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .85)); l.visible = false; add_child(l)
	cross = _label("+", 24, Color(1, 1, 1, 0.9)); cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER); cross.add_theme_constant_override("outline_size", 6)
	cross.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8)); cross.visible = false; add_child(cross)
	toast = _label("", 16, PAPER); toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); toast.position.y -= 90; toast.modulate.a = 0; add_child(toast)
	get_viewport().size_changed.connect(func(): if mode == "title": title(_title_text))

## In-game HUD: wanted stars top right, the objective along the bottom, mission banners across the middle.
var fps: Label      # Settings > Graphics > Show FPS
var hud_on := true  # Settings > Game > HUD
func street_hud(wanted: int, objective: String, banner: String, hint: String) -> void:
	var on := hud.visible and hud_on
	hud.modulate.a = 0.0  # the hero and street name are for the map only (main.open_map shows them)
	for l in [stars, goal, big, keys, ammo, hp_bg]: l.visible = on
	money.visible = false
	stars.text = "★".repeat(wanted) if wanted > 0 else ""
	if main.touch != null and not (main.pad and main.pad.on): objective = objective.replace("(E)", "(tap CAR)"); hint = ""  # no keys on a phone
	if main.pad: objective = main.pad.prompt(objective)
	if main.touch != null and mode in ["pause", "settings_pause"]: objective = ""  # the menu is on top of it
	goal.text = objective; keys.text = hint
	var parts := banner.split("\n")
	big.text = parts[0] if banner != "" else ""
	if parts.size() > 1 and banner != "": goal.text = "\n".join(parts.slice(1))  # every line under the title (a pass has the results line too)

## Stamina bar on foot: yellow, orange when winded.
func set_stamina(f: float, winded: bool) -> void:
	st.size.x = 218.0 * clampf(f, 0.0, 1.0); st.color = Color("#ff8a3b") if winded else Color("#f2c94c")

## In a car the second bar is the car: its length is the engine, its colour the body (blue fine, orange beat up, red about to go).
func set_car(body: float, eng: float) -> void:
	st.size.x = 218.0 * clampf(eng, 0.0, 1.0); st.color = Color("#5ab4ff") if body > 0.55 else (Color("#ff8a3b") if body > 0.25 else Color("#ff3b30"))

## Health bar under the radar: green, red when low.
func set_health(f: float) -> void:
	hp.size.x = 218.0 * clampf(f, 0.0, 1.0); hp.color = Color("#5fd35a") if f > 0.3 else Color("#ff3b30")

func set_armour(f: float) -> void:
	ar.size.x = 220.0 * clampf(f, 0.0, 1.0); ar.visible = f > 0.0

## Money the way the HUD shows it: $1,234.
func dollars(n: int) -> String:
	var s := str(absi(n)); var out := ""
	while s.length() > 3: out = "," + s.right(3) + out; s = s.left(s.length() - 3)
	return ("-$" if n < 0 else "$") + s + out

# --- pieces ---------------------------------------------------------------

func _spaced(f: Font, px: int) -> FontVariation:
	var v := FontVariation.new(); v.base_font = f; v.spacing_glyph = px; return v

func _label(text: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, font: Font = null) -> Label:
	var l := Label.new(); l.text = text; l.horizontal_alignment = align
	l.add_theme_font_override("font", font if font else body); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	return l

func _caps(text: String, size: int, col: Color) -> Label:
	return _label(text, size, col, HORIZONTAL_ALIGNMENT_CENTER, _spaced(body, 6))

## Tall condensed display type with a hard black outline, like a printed logo.
func _big(text: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := _label(text, size, col, align, _spaced(display, maxi(1, size / 40)))
	l.add_theme_constant_override("outline_size", maxi(4, size / 9)); l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l

func _wordmark(size: int, align := HORIZONTAL_ALIGNMENT_CENTER) -> VBoxContainer:
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -int(size * 0.36))
	v.add_child(_big("CRIME", int(size * 1.25), RED, align))
	v.add_child(_big("COUVER", size, INK, align))
	return v

func _rule(w := 260) -> Control:
	var c := CenterContainer.new(); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 3)
	for i in 2:
		var r := ColorRect.new(); r.color = PINK; r.custom_minimum_size = Vector2(w, 1); v.add_child(r)
	c.add_child(v); return c

func _box(bg: Color, border: Color, pad := 24) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border; s.set_border_width_all(2 if border.a > 0 else 0)
	s.set_content_margin_all(pad); return s

func _card() -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", _box(Color(ASPHALT, .94), CURB, 26))
	p.custom_minimum_size = Vector2(380, 0); return p

func _button(text: String, cb: Callable, align := HORIZONTAL_ALIGNMENT_CENTER) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(320, 50); b.focus_mode = Control.FOCUS_ALL; b.alignment = align
	b.add_theme_font_override("font", body); b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", PAPER); b.add_theme_color_override("font_hover_color", INK); b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 14))
	b.add_theme_stylebox_override("hover", _box(RED, Color(0, 0, 0, 0), 14))
	b.add_theme_stylebox_override("focus", _box(Color(RED, .85), Color(0, 0, 0, 0), 14))
	b.add_theme_stylebox_override("pressed", _box(RED.darkened(.2), Color(0, 0, 0, 0), 14))
	b.mouse_entered.connect(b.grab_focus); b.pressed.connect(cb)
	b.focus_entered.connect(func(): if Time.get_ticks_msec() - _built > 200: _sfx("hover"))
	b.pressed.connect(_sfx.bind("click"), CONNECT_DEFERRED); return b

func _sfx(what: String) -> void:
	if main and main.get("audio"): main.audio.ui(what)

func _screen(shade: float) -> VBoxContainer:
	if _intro and _intro.is_valid(): _intro.kill()
	if screen: screen.queue_free()
	screen = Control.new(); screen.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(screen); move_child(screen, 0); _built = Time.get_ticks_msec()
	var bg := ColorRect.new(); bg.color = Color(NIGHT, shade); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; screen.add_child(bg)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); screen.add_child(cc)
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 14); cc.add_child(v)
	v.minimum_size_changed.connect(_fit.bind(cc, v)); _fit.call_deferred(cc, v)
	return v

## A menu bigger than the screen (settings on a phone) shrinks to fit it.
func _fit(cc: Control, v: Control) -> void:
	if not is_instance_valid(cc) or not is_instance_valid(v): return
	var s := _size(); var m := v.get_combined_minimum_size(); cc.pivot_offset = s / 2.0
	cc.scale = Vector2.ONE * minf(1.0, minf((s.x - 16.0) / maxf(m.x, 1.0), (s.y - 16.0) / maxf(m.y, 1.0)))

## On a phone the objective keeps clear of the thumbs: between the radar and the buttons, or above them held upright.
func _goal_place() -> void:
	if main.touch == null: return
	var s := _size(); var tall := s.y > s.x; goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; goal.add_theme_font_size_override("font_size", 17)
	goal.offset_left = 16.0 if tall else 160.0; goal.offset_right = -16.0 if tall else -300.0
	goal.offset_top = -350.0 if tall else -90.0; goal.offset_bottom = -300.0 if tall else -30.0
	big.offset_top = 250.0 if tall else 130.0; big.add_theme_font_size_override("font_size", 46)

func _focus_first(c: Node) -> void:
	for b in c.find_children("*", "Button", true, false): (b as Button).grab_focus.call_deferred(); return

func _size() -> Vector2:
	return get_viewport().get_visible_rect().size

func _art(i: int) -> Texture2D:
	var a: Dictionary = ART[posmod(i, ART.size())]
	var key := "%s%s" % [a.tex, a.get("region", "")]
	if not _tex.has(key):
		var t: Texture2D = load(a.tex)
		if a.has("region"):
			var k := t.get_width() / 3200.0  # the browser build ships this sheet smaller than its 3200 px original
			var reg: Rect2 = a.region
			var at := AtlasTexture.new(); at.atlas = t; at.region = Rect2(reg.position * k, reg.size * k); t = at
		_tex[key] = t
	return _tex[key]

## One comic panel: inked art that drifts slowly inside a white keyline, clipped to its cell.
func _panel(r: Rect2, i: int, drift := true) -> Control:
	var cell := Control.new(); cell.position = r.position; cell.size = r.size; cell.clip_contents = true; cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new(); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink(tr, i); var pad := r.size * 0.08; tr.size = r.size + pad; tr.position = -pad * (0.0 if i % 2 else 1.0); cell.add_child(tr)
	cell.set_meta("art", tr); cell.set_meta("i", i)
	var edge := Panel.new(); edge.set_anchors_preset(Control.PRESET_FULL_RECT); edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new(); sb.draw_center = false; sb.border_color = INK; sb.set_border_width_all(3); edge.add_theme_stylebox_override("panel", sb); cell.add_child(edge)
	if drift:
		var tw := cell.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		tw.tween_property(tr, "position", -pad * (1.0 if i % 2 else 0.0), 14.0)
		tw.tween_property(tr, "position", -pad * (0.0 if i % 2 else 1.0), 14.0)
	return cell

func _ink(tr: TextureRect, i: int) -> void:
	tr.texture = _art(i)
	var m := ShaderMaterial.new(); m.shader = _comic; m.set_shader_parameter("ink", ART[posmod(i, ART.size())].ink); tr.material = m

## A caption tag in the corner of a panel: red block, condensed white type.
func _tag(text: String, size := 22) -> PanelContainer:
	var p := PanelContainer.new(); var sb := _box(RED, Color(0, 0, 0, 0), 0); sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 2; sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_label(text, size, INK, HORIZONTAL_ALIGNMENT_LEFT, _spaced(display, 2))); return p

## The black frame of the grid, with an optional window cut out for the live city.
func _frame(hole := Rect2()) -> Control:
	var f := Control.new(); f.set_anchors_preset(Control.PRESET_FULL_RECT); f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.draw.connect(func():
		var s := f.size
		if hole.size == Vector2.ZERO: f.draw_rect(Rect2(Vector2.ZERO, s), NIGHT); return
		f.draw_rect(Rect2(0, 0, s.x, hole.position.y), NIGHT)
		f.draw_rect(Rect2(0, hole.end.y, s.x, s.y - hole.end.y), NIGHT)
		f.draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), NIGHT)
		f.draw_rect(Rect2(hole.end.x, hole.position.y, s.x - hole.end.x, hole.size.y), NIGHT))
	return f

## The bottom strip every loading screen has: TIP tag, the joke, and on the right a spinner, a word and a bar.
## UI sized in pixels reads tiny full screen on a 4K or 5K display: k scales the loading card with the screen height (1 at 720p and below).
func _k() -> float:
	return clampf(_size().y / 720.0 if main.touch == null else minf(_size().y / 720.0, _size().x / 1000.0), 1.0, 3.0)

func _tip_bar(h: float, loading: bool) -> Control:
	var s := _size(); var k := _k(); h *= k
	var bar := Control.new(); bar.position = Vector2(0, s.y - h); bar.size = Vector2(s.x, h); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new(); bg.color = Color(0, 0, 0, .82); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.add_child(bg)
	var row := HBoxContainer.new(); row.position = Vector2(28 * k, 0); row.size = Vector2(s.x - 56 * k, h); row.add_theme_constant_override("separation", int(16 * k)); row.alignment = BoxContainer.ALIGNMENT_BEGIN
	var slim := main.touch != null and s.x < 700.0; if slim: row.position.x = 12; row.size.x = s.x - 24  # a phone held upright
	var tag := _tag("TIP", 15 if slim else int(20 * k)); tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(tag)
	var tip := _label(TIPS[_tip], 13 if slim else int(17 * k), PAPER, HORIZONTAL_ALIGNMENT_LEFT); tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tip.size_flags_vertical = Control.SIZE_FILL
	row.add_child(tip); bar.set_meta("tip", tip); bar.add_child(row)
	if loading:
		var spin := Control.new(); spin.custom_minimum_size = Vector2(26, 26) * k; spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER; spin.pivot_offset = Vector2(13, 13) * k
		spin.draw.connect(func():
			spin.draw_arc(Vector2(13, 13) * k, 10 * k, 0, TAU, 32, Color(INK, .18), 3.0 * k, true)
			spin.draw_arc(Vector2(13, 13) * k, 10 * k, 0, TAU * 0.3, 16, INK, 3.0 * k, true))
		spin.create_tween().set_loops().tween_property(spin, "rotation", TAU, 0.9).from(0.0)
		row.add_child(spin); var w := _label("LOADING", int(22 * k), INK, HORIZONTAL_ALIGNMENT_LEFT, _spaced(display, 3)); w.size_flags_vertical = Control.SIZE_SHRINK_CENTER; w.visible = not slim; row.add_child(w)
		bar.set_meta("word", w)
		var track := ColorRect.new(); track.color = Color(INK, .12); track.position = Vector2(0, 0); track.size = Vector2(s.x, 4 * k); bar.add_child(track)
		var fill := ColorRect.new(); fill.color = RED; fill.size = Vector2(s.x * 0.34, 4 * k); bar.add_child(fill); bar.set_meta("fill", fill)
	return bar

func _next_tip(bar: Control) -> void:
	var tip: Label = bar.get_meta("tip")
	var tw := tip.create_tween(); tw.tween_property(tip, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): _tip = (_tip + 1) % TIPS.size(); tip.text = TIPS[_tip])
	tw.tween_property(tip, "modulate:a", 1.0, 0.35)

## Letterbox bars for a mission's opening shot: in, held for `secs`, out. Behind the rest of the HUD.
var _bars: Array[ColorRect] = []
var _bars_tw: Tween
var bars_on := 0.0
func letterbox(secs: float) -> void:
	if main.touch != null: return  # the bars would cover FIRE, RUN and JUMP on a phone
	if _bars.is_empty():
		for i in 2:
			var r := ColorRect.new(); r.color = Color(0, 0, 0, 1); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(r); move_child(r, 0); _bars.append(r)
	if _bars_tw and _bars_tw.is_valid(): _bars_tw.kill()
	_bars_tw = create_tween(); _bars_tw.tween_method(_set_bars, bars_on, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC)
	_bars_tw.tween_interval(secs); _bars_tw.tween_method(_set_bars, 1.0, 0.0, 0.45).set_trans(Tween.TRANS_CUBIC)
func _set_bars(f: float) -> void:
	bars_on = f; var vs := get_viewport().get_visible_rect().size; var h := vs.y * 0.11 * f
	_bars[0].position = Vector2.ZERO; _bars[0].size = Vector2(vs.x, h)
	_bars[1].position = Vector2(0, vs.y - h); _bars[1].size = Vector2(vs.x, h)

## A phone call mid-mission (Mom, mostly): a card top left with who's calling and what they say, gone after 6 s.
var phone: PanelContainer
var _phone_tw: Tween
var calls: Array = []  # calls waiting: one ringing while another is up waits its turn
func hang_up() -> void:
	calls.clear()
	if phone: phone.visible = false
	if _phone_tw and _phone_tw.is_valid(): _phone_tw.kill()
func call_card(who: String, line: String) -> void:
	if "--nohud" in OS.get_cmdline_user_args(): return
	if phone != null and phone.visible and phone.modulate.a > 0.99: calls.append([who, line]); return
	if phone == null:
		phone = PanelContainer.new(); phone.position = Vector2(24, 24); phone.custom_minimum_size = Vector2(360, 0)
		if main.touch != null: phone.position = Vector2(16, 112 if _size().x < 700.0 else 16); phone.custom_minimum_size.x = minf(360.0, _size().x - 32.0)
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.04, 0.045, 0.06, 0.88); sb.border_color = Color("#5fd35a"); sb.border_width_left = 4
		sb.content_margin_left = 18; sb.content_margin_right = 16; sb.content_margin_top = 10; sb.content_margin_bottom = 12; phone.add_theme_stylebox_override("panel", sb)
		var box := VBoxContainer.new(); box.name = "Box"; phone.add_child(box)
		var top := _label("", 15, Color("#5fd35a"), HORIZONTAL_ALIGNMENT_LEFT); top.name = "Who"; box.add_child(top)
		var body_l := _label("", 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT); body_l.name = "Line"; body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; body_l.custom_minimum_size = Vector2(320, 0); box.add_child(body_l)
		add_child(phone)
	(phone.get_node("Box/Who") as Label).text = "PHONE   " + who
	(phone.get_node("Box/Line") as Label).text = line
	phone.visible = true; phone.modulate.a = 1.0
	if _phone_tw and _phone_tw.is_valid(): _phone_tw.kill()
	_phone_tw = create_tween(); _phone_tw.tween_property(phone, "modulate:a", 0.0, 0.5).set_delay(6.0)
	_phone_tw.tween_callback(func():
		phone.visible = false
		if not calls.is_empty(): var c: Array = calls.pop_front(); call_card(c[0], c[1]))

func say(text: String) -> void:
	if "--nohud" in OS.get_cmdline_user_args(): return  # trailer footage: no radio or pickup toasts
	toast.text = text; toast.modulate.a = 1
	create_tween().tween_property(toast, "modulate:a", 0.0, 0.6).set_delay(1.4)

func clear() -> void:
	if _intro and _intro.is_valid(): _intro.kill()
	if screen: screen.queue_free(); screen = null
	mode = ""

func _blank() -> Control:
	if _intro and _intro.is_valid(): _intro.kill()
	if screen: screen.queue_free()
	screen = Control.new(); screen.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(screen); move_child(screen, 0); _built = Time.get_ticks_msec()
	return screen

## The loading card: one big inked panel, the wordmark in the corner, the tip strip with spinner and bar.
## The city builds on this thread, so this is the frame you see until it is done; the intro picks it up from here.
func _loading_card() -> Control:
	var s := _size(); var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_frame())
	var k := _k(); var h := 64.0; root.add_child(_panel(Rect2(10, 10, s.x - 20, s.y - h * k - 20), 0))
	var mark := _wordmark(int(64 * k), HORIZONTAL_ALIGNMENT_RIGHT); mark.position = Vector2(s.x - 360 * k, s.y - h * k - 196 * k); mark.size = Vector2(320, 170) * k; root.add_child(mark)
	var bar := _tip_bar(h, true); root.add_child(bar); root.set_meta("bar", bar)
	return root

# --- screens ---------------------------------------------------------------

func loading() -> void:
	mode = "loading"; _blank().add_child(_loading_card())

## About nine seconds, any key skips. The loading card finishes, inked panels slam into a grid one by one,
## the grid falls away to the city from the air with a place card, then the wordmark lands.
func intro() -> void:
	mode = "intro"; var root := _blank(); var s := _size()
	var grid := Control.new(); grid.set_anchors_preset(Control.PRESET_FULL_RECT); grid.mouse_filter = Control.MOUSE_FILTER_IGNORE; grid.modulate.a = 0; root.add_child(grid); grid.pivot_offset = s / 2
	grid.add_child(_frame())
	var k := Vector2(s.x / 1600.0, s.y / 900.0)
	var cells := [Rect2(16, 16, 1000, 560), Rect2(1032, 16, 552, 272), Rect2(1032, 304, 552, 272), Rect2(16, 592, 488, 292), Rect2(520, 592, 496, 292)]
	var pick := [9, 10, 3, 4, 5]
	var panels := []
	for n in cells.size():
		var r: Rect2 = cells[n]; var p := _panel(Rect2(r.position * k, r.size * k), pick[n])
		p.pivot_offset = p.size / 2; p.modulate.a = 0; grid.add_child(p); panels.append(p)
	var red := Control.new(); red.position = Vector2(1032, 592) * k; red.size = Vector2(552, 292) * k; red.modulate.a = 0; red.pivot_offset = red.size / 2
	var rb := ColorRect.new(); rb.color = RED; rb.set_anchors_preset(Control.PRESET_FULL_RECT); red.add_child(rb)
	var pres := _big("SCOLD\nPRESENTS", int(64 * k.y), INK); pres.set_anchors_preset(Control.PRESET_FULL_RECT); pres.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pres.add_theme_constant_override("line_spacing", -int(18 * k.y)); red.add_child(pres); grid.add_child(red); panels.append(red)
	var place := _tag("VANCOUVER, BRITISH COLUMBIA", 30); place.position = Vector2(48, s.y - 110); place.modulate.a = 0; root.add_child(place)
	var scrim := ColorRect.new(); scrim.color = Color(0, 0, 0, .48); scrim.set_anchors_preset(Control.PRESET_FULL_RECT); scrim.modulate.a = 0; root.add_child(scrim)
	var mark := _wordmark(150); var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); cc.add_child(mark); cc.modulate.a = 0
	cc.pivot_offset = s / 2; root.add_child(cc)
	var card := _loading_card(); root.add_child(card)
	var bar: Control = card.get_meta("bar"); var fill: ColorRect = bar.get_meta("fill")
	var skip := _label("Tap to skip" if main.touch != null or DisplayServer.is_touchscreen_available() else "Press any key to skip", 13, FOG, HORIZONTAL_ALIGNMENT_RIGHT); skip.position = Vector2(s.x - 240, 14); skip.size.x = 220; root.add_child(skip)
	_intro = create_tween()
	_intro.tween_property(fill, "size:x", s.x, 0.8).set_trans(Tween.TRANS_CUBIC)
	_intro.tween_callback(func(): (bar.get_meta("word") as Label).text = "READY")
	_intro.tween_interval(0.2)
	_intro.tween_property(card, "modulate:a", 0.0, 0.3)
	_intro.tween_callback(func(): grid.modulate.a = 1)
	for p in panels:
		_intro.tween_callback(func(): p.scale = Vector2(1.12, 1.12))
		_intro.tween_property(p, "modulate:a", 1.0, 0.08)
		_intro.parallel().tween_property(p, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_intro.tween_interval(0.22)
	_intro.tween_interval(0.9)
	_intro.tween_property(grid, "modulate:a", 0.0, 0.7)
	_intro.parallel().tween_property(grid, "scale", Vector2(1.06, 1.06), 0.7)
	_intro.tween_property(place, "modulate:a", 1.0, 0.25)
	_intro.tween_interval(1.0)
	_intro.tween_property(place, "modulate:a", 0.0, 0.3)
	_intro.tween_callback(func(): cc.scale = Vector2(1.25, 1.25))
	_intro.tween_property(cc, "modulate:a", 1.0, 0.12)
	_intro.parallel().tween_property(scrim, "modulate:a", 1.0, 0.4)
	_intro.parallel().tween_property(cc, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro.tween_interval(2.0)
	_intro.tween_callback(main.show_title)

## Title: a comic grid. Left, the wordmark and the menu on asphalt. Top right, a window onto the live city.
## Bottom right, three panels that swap art every few seconds. Along the bottom, the tip strip.
func title(continue_text: String) -> void:
	mode = "title"; _title_text = continue_text; var root := _blank(); var s := _size()
	var g := 10.0; var tip_h := 52.0 * _k(); var left := clampf(s.x * 0.34, 400.0, 560.0)
	var bottom := s.y - tip_h - g; var split := g + (bottom - g) * 0.6
	var live := Rect2(left + g, g, s.x - left - 2 * g, split - g); var top := g; var tall: bool = main.touch != null and s.y > s.x; var short: bool = main.touch != null and s.y < 600.0
	if tall: left = s.x - g; top = bottom * 0.30 + g; live = Rect2(g, g, s.x - 2 * g, top - 2 * g)  # held upright: the city above, the menu below
	root.add_child(_frame(live))
	var keyline := Panel.new(); keyline.position = live.position; keyline.size = live.size; keyline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new(); sb.draw_center = false; sb.border_color = INK; sb.set_border_width_all(3); keyline.add_theme_stylebox_override("panel", sb); root.add_child(keyline)
	var where := _tag("DOWNTOWN, LIVE", 18); where.position = live.position + Vector2(16, live.size.y - 46); root.add_child(where)
	var w := (s.x - left - 4 * g) / 3.0; var start := randi() % ART.size()
	var cells := []
	for n in (0 if tall else 3):
		var p := _panel(Rect2(left + g + n * (w + g), split + g, w, bottom - split - g), start + n * 3); root.add_child(p); cells.append(p)
	var tw: Tween = null if tall else root.create_tween().set_loops()
	for n in cells.size():
		var p: Control = cells[n]; var tr: TextureRect = p.get_meta("art")
		tw.tween_interval(2.6)
		tw.tween_property(tr, "modulate:a", 0.0, 0.3)
		tw.tween_callback(_swap.bind(p, cells))
		tw.tween_property(tr, "modulate:a", 1.0, 0.3)
	# menu column
	var col := ColorRect.new(); col.color = ASPHALT; col.position = Vector2(g, top); col.size = Vector2(left - g, bottom - top); root.add_child(col)
	var edge := Panel.new(); edge.position = col.position; edge.size = col.size; edge.mouse_filter = Control.MOUSE_FILTER_IGNORE; edge.add_theme_stylebox_override("panel", sb); root.add_child(edge)
	var v := VBoxContainer.new(); var pad := Vector2(36, 14 if short else 30); v.position = col.position + pad; v.size = col.size - pad * 2.0; v.add_theme_constant_override("separation", 6)
	root.add_child(v)
	if not short: v.add_child(_label("A  SCOLD  GAME", 20, PINK, HORIZONTAL_ALIGNMENT_LEFT, _spaced(body, 5)))
	var size := int(minf(clampf(col.size.x * 0.21, 72.0, 120.0), minf((col.size.x - 72.0) / 4.6, s.y * 0.14))); v.add_child(_wordmark(size, HORIZONTAL_ALIGNMENT_LEFT))
	if not short and not tall:
		var line := _label("Welcome to Vancouver. Don't get caught.", 22, FOG, HORIZONTAL_ALIGNMENT_LEFT); line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(line)
	var gap := Control.new(); gap.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(gap)
	var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 2); v.add_child(b)
	var L := HORIZONTAL_ALIGNMENT_LEFT
	if continue_text != "":
		b.add_child(_button("Continue", main.continue_game, L))
		var c := _label(continue_text, 16, FOG, L); c.add_theme_constant_override("margin_left", 14); b.add_child(c)
	b.add_child(_button("New game", main.new_game, L))
	var any := false
	for i in main.SLOTS: any = any or not main.slot_info(i).is_empty()
	if any: b.add_child(_button("Load game", func(): settings(title.bind(continue_text), "SAVES"), L))
	b.add_child(_button("Settings", func(): settings(title.bind(continue_text)), L))
	if not (OS.has_feature("web") or OS.has_feature("ios")): b.add_child(_button("Quit", main.quit_game, L))  # browsers and iOS have no quit
	for x in b.get_children(): if x is Button: x.custom_minimum_size.x = 0; x.add_theme_font_size_override("font_size", 32)  # the menu list is the screen: big, like a poster
	if main.touch != null:  # five rows have to fit a phone on its side, and still be easy to hit
		for x in b.get_children():
			if not x is Button: continue
			x.add_theme_font_size_override("font_size", 22 if short else 28); x.custom_minimum_size.y = 40 if short else 54
			for st_name in ["normal", "hover", "focus", "pressed"]:
				var bx: StyleBoxFlat = x.get_theme_stylebox(st_name).duplicate(); bx.content_margin_top = 3; bx.content_margin_bottom = 3; x.add_theme_stylebox_override(st_name, bx)
	var foot := _label("Version " + str(ProjectSettings.get_setting("application/config/version", "")), 15, FOG, L); v.add_child(foot)
	var bar := _tip_bar(tip_h / _k(), false); root.add_child(bar)
	var ver := root.create_tween().set_loops(); ver.tween_interval(7.0); ver.tween_callback(_next_tip.bind(bar))
	_focus_first(b)

## Next picture for a title panel, skipping any the other panels are showing.
func _swap(p: Control, cells: Array) -> void:
	var used := []
	for c in cells: used.append(posmod(c.get_meta("i"), ART.size()))
	var i: int = p.get_meta("i") + 1
	while posmod(i, ART.size()) in used: i += 1
	p.set_meta("i", i); _ink(p.get_meta("art"), i)

func pause() -> void:
	mode = "pause"; var v := _screen(0.55)
	if main.touch != null: goal.text = ""
	v.add_child(_big("PAUSED", 72, INK))
	v.add_child(_rule(180))
	var cc := CenterContainer.new(); var card := _card(); cc.add_child(card); v.add_child(cc)
	var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 6); card.add_child(b)
	b.add_child(_button("Resume", main.resume))
	b.add_child(_button("Map", main.open_map))
	b.add_child(_button("Save game", func(): say("Saved to slot %d" % (main.slot() + 1) if main.save_game() else "Could not save")))
	b.add_child(_button("Load game", func(): settings(pause, "SAVES")))
	b.add_child(_button("Settings", func(): settings(pause)))
	b.add_child(_button("Quit to title", main.to_title))
	_focus_first(b)

func settings(back: Callable, first := "GRAPHICS") -> void:
	var was := mode; mode = "settings_" + was; var v := _screen(0.6 if was == "pause" else 0.7)
	v.add_child(_big("SETTINGS", 72, INK))
	v.add_child(_rule(180))
	var cc := CenterContainer.new(); var card := _card(); cc.add_child(card); v.add_child(cc)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 18); card.add_child(box)
	var tall: bool = main.touch != null and _size().y > _size().x; var tabs: Container = HFlowContainer.new() if tall else HBoxContainer.new()
	tabs.set("alignment", 1); for sep in ["separation", "h_separation", "v_separation"]: tabs.add_theme_constant_override(sep, 10)
	if tall: tabs.custom_minimum_size.x = 480
	box.add_child(tabs)
	var g := GridContainer.new(); g.columns = 2 if tall else 4; g.add_theme_constant_override("h_separation", 24); g.add_theme_constant_override("v_separation", 14); box.add_child(g)
	settings_grid = g
	for t in SETTINGS_TABS:
		var b := _button(t, func(): settings_tab(t)); b.custom_minimum_size = Vector2(150, 40); tabs.add_child(b)
	settings_tab(first)
	var bc := CenterContainer.new(); var two := HBoxContainer.new(); two.add_theme_constant_override("separation", 12); bc.add_child(two); v.add_child(bc)
	var back_b := _button("Back", back); var cred_b := _button("Credits", func(): credits(func(): mode = was; settings(back, settings_on)))
	for x in [back_b, cred_b]: x.custom_minimum_size.x = 200; two.add_child(x)
	back_b.grab_focus.call_deferred()
	set_meta("back", back)

## Who made what, and whose data is in it. Scrolls with the wheel, a finger or a stick.
var credit_roll: ScrollContainer
func credits(back: Callable) -> void:
	mode = "credits"; var v := _screen(0.8); set_meta("back", back)
	v.add_child(_big("CREDITS", 72, INK)); v.add_child(_rule(180))
	var s := _size(); var w := minf(760.0, s.x - 60.0)
	credit_roll = ScrollContainer.new(); credit_roll.custom_minimum_size = Vector2(w, maxf(160.0, s.y - 330.0)); credit_roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; v.add_child(credit_roll)
	var list := VBoxContainer.new(); list.add_theme_constant_override("separation", 8); credit_roll.add_child(list)
	var C := preload("res://scripts/credits.gd"); var rows: Array = C.LINES + [["THE ENGINE", C.engine()]]
	for r in rows:
		list.add_child(_label(r[0], 22, Color("#ffd23f"), HORIZONTAL_ALIGNMENT_LEFT, display))
		var t := _label(r[1], 13 if r[0] == "THE ENGINE" else 17, PAPER, HORIZONTAL_ALIGNMENT_LEFT); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size.x = w - 20.0; list.add_child(t)
	var bc := CenterContainer.new(); var b := _button("Back", back); bc.add_child(b); v.add_child(bc); b.grab_focus.call_deferred()

const SETTINGS_TABS := ["GRAPHICS", "CONTROLS", "SOUND", "GAME", "SAVES"]
const KEY_ROWS := [["Move", "W A S D"], ["Sprint", "Shift"], ["Aim", "Q or right-click"], ["Shoot", "Click or F"], ["Guns", "1 to 6, X"], ["Car", "E"], ["Radio", ", and ."], ["Switch hero", "Tab"], ["Look back", "C"], ["Pause", "Esc"], ["Map", "M"], ["Map: move", "Drag or arrows"], ["Map: zoom", "Scroll, pinch, + and -"], ["Map: waypoint", "Click"]]
const TOUCH_ROWS := [["Walk", "Left stick"], ["Look", "Drag on the right"], ["Shoot", "FIRE"], ["Aim", "AIM"], ["Jump", "JUMP"], ["Sprint", "Hold RUN"], ["Car", "CAR"], ["Switch hero", "SWAP"], ["Pause", "II"], ["Map", "MAP, then CLOSE"], ["Map: move", "Drag"], ["Map: waypoint", "Tap"]]  # phones and tablets: the touch.gd buttons
## The CONTROLS page lists the bindings the player actually has: touch buttons on a touch device, keys otherwise.
func controls_rows() -> Array:
	if main.pad and main.pad.on: return PAD_ROWS.map(func(r): return [r[0], main.pad.names(r[1])])
	return TOUCH_ROWS if main.touch != null else KEY_ROWS
const PAD_ROWS := [["Move, steer", "Left stick"], ["Look", "Right stick"], ["Aim, brake", "{LT}"], ["Shoot, gas", "{RT}"], ["Shoot from a car", "{LB}"], ["Guns", "{LB} and {RB}"], ["Run, go faster", "{A}"], ["Car, doors", "{Y}"], ["Jump", "{X}"], ["Reload", "{B}"], ["Radio", "D-pad left, right"], ["Switch hero", "D-pad up"], ["Look back", "Right stick click"], ["Map", "{View}"], ["Pause", "{Menu}"]]
## The next settings page along, for a controller's shoulder buttons.
func next_tab(step: int) -> void:
	settings_tab(SETTINGS_TABS[posmod(SETTINGS_TABS.find(settings_on) + step, SETTINGS_TABS.size())])
	for c in settings_grid.get_children():
		if c is Control and c.focus_mode == Control.FOCUS_ALL: c.grab_focus.call_deferred(); return
var settings_grid: GridContainer
var tut_card: PanelContainer
func was_playing() -> bool:
	return mode == "settings_pause"

## The tutorial card, top left under the street name. Empty `step` hides it.
func tutorial(step: Array, i: int, n: int) -> void:
	if tut_card: tut_card.queue_free(); tut_card = null
	if step.is_empty(): return
	tut_card = PanelContainer.new(); tut_card.position = Vector2(22, 112 if main.touch != null and _size().x < 700.0 else 50)  # under the stars and ammo on a narrow screen
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.06, 0.08, 0.82); sb.set_corner_radius_all(8); sb.set_content_margin_all(14); sb.border_color = Color("#e8323c"); sb.border_width_left = 4
	tut_card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 4); tut_card.add_child(v)
	v.add_child(_label("%s   %d / %d" % [step[0], i + 1, n], 14, Color("#ffd23f"), HORIZONTAL_ALIGNMENT_LEFT))
	var t := _label(step[1], 16, PAPER, HORIZONTAL_ALIGNMENT_LEFT); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size = Vector2(minf(330.0, _size().x - 80.0), 0); v.add_child(t)
	add_child(tut_card); move_child(tut_card, 0)  # under any menu screen
var settings_on := ""
## One page of settings: sliders, switches and pick-one lists, each writing straight to main.set_setting.
func settings_tab(tab: String) -> void:
	var g := settings_grid; settings_on = tab
	for c in g.get_children(): g.remove_child(c); c.queue_free()
	var S: Dictionary = main.settings
	var slider := func(label: String, key: String, lo: float, hi: float, step: float):
		g.add_child(_label(label, 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT))
		var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = S[key]; s.custom_minimum_size = Vector2(200, 28)
		s.value_changed.connect(func(x): main.set_setting(key, x)); g.add_child(s)
	var toggle := func(label: String, key: String):
		g.add_child(_label(label, 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT))
		var c := CheckButton.new(); c.button_pressed = S[key]; c.toggled.connect(func(x): main.set_setting(key, x)); g.add_child(c)
	var pick := func(label: String, key: String, items: Array, values: Array, refresh := false):
		g.add_child(_label(label, 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT))
		var o := OptionButton.new(); o.custom_minimum_size = Vector2(200, 32)
		for it in items: o.add_item(it)
		var at := -1  # settings.json brings numbers back as floats, and Array.find is type-strict
		for vi in values.size():
			if typeof(values[vi]) == typeof(S[key]) and values[vi] == S[key] or (typeof(values[vi]) in [TYPE_INT, TYPE_FLOAT] and typeof(S[key]) in [TYPE_INT, TYPE_FLOAT] and is_equal_approx(float(values[vi]), float(S[key]))): at = vi; break
		o.select(maxi(at, 0))
		o.item_selected.connect(func(i): main.set_setting(key, values[i]); if refresh: settings_tab.call_deferred(tab))
		g.add_child(o)
	match tab:
		"GRAPHICS":
			pick.call("Quality", "quality", ["Low", "Medium", "High"], [0, 1, 2], true)
			pick.call("Render scale", "scale", ["Auto", "50%", "67%", "75%", "100%"], [0.0, 0.5, 0.67, 0.75, 1.0])
			pick.call("Anti-aliasing", "aa", ["Off", "FXAA", "MSAA 2x", "MSAA 4x"], [0, 1, 2, 3])
			slider.call("View distance", "view", 600.0, 3000.0, 100.0)
			toggle.call("Shadows", "shadows")
			pick.call("Frame rate cap", "fps", ["Off", "30", "60", "120"], [0, 30, 60, 120])
			toggle.call("VSync", "vsync")
			toggle.call("Full screen", "fullscreen")
			slider.call("Field of view", "fov", 55.0, 100.0, 1.0)
			toggle.call("Show FPS", "showfps")
		"CONTROLS":
			slider.call("Mouse speed", "sens", 0.3, 3.0, 0.1)
			toggle.call("Invert look", "inv")
			slider.call("Camera distance", "cam", 2.0, 8.0, 0.1)
			toggle.call("Aim assist", "assist")
			if main.pad and main.pad.on: toggle.call("Rumble", "rumble")
			for row in controls_rows():
				g.add_child(_label(row[0], 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT)); g.add_child(_label(row[1], 18, Color("#9aa3ad"), HORIZONTAL_ALIGNMENT_LEFT))
		"SOUND":
			slider.call("Master volume", "master", 0.0, 1.0, 0.05)
			slider.call("Music", "music", 0.0, 1.0, 0.05)
			slider.call("Sound effects", "sfx", 0.0, 1.0, 0.05)
			slider.call("Engine", "engine", 0.0, 1.0, 0.05)
			toggle.call("Mute in background", "mute_bg")
			var names := ["Off"]; var ids := [-1]
			for i in main.audio.RADIO.size(): names.append(main.audio.RADIO[i][0]); ids.append(i)
			pick.call("Radio station", "radio", names, ids)
		"GAME":
			toggle.call("HUD", "hud")
			toggle.call("Minimap", "minimap")
			toggle.call("Live Vancouver weather", "live_weather")
			toggle.call("Play online (others see you)", "online")
			slider.call("Camera shake", "shake", 0.0, 1.5, 0.1)
			g.add_child(_label("Tutorial", 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT))
			var tb := _button("Show it again", func(): main.set_setting("tutorial_done", false); say("The tutorial runs on your next new game")); tb.custom_minimum_size = Vector2(200, 36); g.add_child(tb)
		"NEW GAME":
			g.add_child(_label("All three slots are used. Pick one to replace.", 18, Color("#ffd23f"), HORIZONTAL_ALIGNMENT_LEFT)); g.add_child(Control.new()); g.add_child(Control.new()); g.add_child(Control.new())
			for i in main.SLOTS:
				g.add_child(_label("Slot %d" % (i + 1), 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT))
				g.add_child(_label(main.slot_text(i), 16, Color("#9aa3ad"), HORIZONTAL_ALIGNMENT_LEFT))
				var nb := _button("Start here", func(): main.new_in(i)); nb.custom_minimum_size = Vector2(130, 36); g.add_child(nb); g.add_child(Control.new())
		"SAVES":
			var playing: bool = main.player != null and was_playing()
			var cur: int = main.slot()
			for i in main.SLOTS:
				g.add_child(_label("Slot %d%s" % [i + 1, "  ·  current" if i == cur and playing else ""], 18, PAPER, HORIZONTAL_ALIGNMENT_LEFT))
				var info: Dictionary = main.slot_info(i)
				g.add_child(_label(main.slot_text(i), 16, Color("#9aa3ad"), HORIZONTAL_ALIGNMENT_LEFT))
				var sv := _button("Save", func(): main.save_to(i); settings_tab.call_deferred("SAVES")); sv.custom_minimum_size = Vector2(110, 36); sv.disabled = not playing; g.add_child(sv)
				var ld := _button("Load", func(): main.load_from(i)); ld.custom_minimum_size = Vector2(110, 36); ld.disabled = info.is_empty(); g.add_child(ld)

func _unhandled_input(e: InputEvent) -> void:
	var key: bool = (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed) or ((e is InputEventScreenTouch or e is InputEventJoypadButton) and e.pressed)
	if mode == "intro" and key:
		if _intro: _intro.kill()
		main.show_title(); get_viewport().set_input_as_handled()
	elif (mode.begins_with("settings_") or mode == "credits") and e.is_action_pressed("ui_cancel"):
		(get_meta("back") as Callable).call(); get_viewport().set_input_as_handled()
	elif mode == "pause" and e.is_action_pressed("ui_cancel"):
		main.resume(); get_viewport().set_input_as_handled()
