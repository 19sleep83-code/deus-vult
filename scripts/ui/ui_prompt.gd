class_name UiPrompt
extends Control
## Button prompt icon, drawn procedurally: keyboard key caps, mouse buttons and Xbox-layout pad buttons.
## Shows the binding of `action` from the InputMap and switches with Controls.using_pad automatically.
## Composite actions: "move", "aim", "switch" (item_prev + item_next), "confirm", "delete".

@export var action := "use":
	set(v):
		action = v
		_refresh()
@export var icon_height := 40.0:
	set(v):
		icon_height = v
		_refresh()
## -1 follows the active device, 0 = keyboard / mouse, 1 = controller.
@export_range(-1, 1) var device := -1:
	set(v):
		device = v
		_refresh()

var _pad := false
var _glyphs: Array = []

const GAP := 0.12

# Xbox colours, slightly muted to sit with the parchment palette
const PAD_COLORS := {"A": Color("6dbb4a"), "B": Color("dd4a36"), "X": Color("3f86da"), "Y": Color("eebf35")}
const CAP := Color("eee2c6")
const CAP_EDGE := Color("8f7656")
const CAP_TEXT := Color("2b1b10")
const PAD_BODY := Color("221b17")
const PAD_RIM := Color("6b5e52")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_refresh()


func _process(_dt: float) -> void:
	if device == -1 and Controls.using_pad != _pad:
		_refresh()


func _refresh() -> void:
	_pad = Controls.using_pad if device == -1 else device == 1
	_glyphs = glyphs_for(action, _pad)
	var w := 0.0
	for g in _glyphs:
		w += _glyph_width(g)
	w += maxf(0, _glyphs.size() - 1) * icon_height * GAP
	custom_minimum_size = Vector2(maxf(w, 1.0), icon_height)
	update_minimum_size()
	queue_redraw()


# --- binding lookup ----------------------------------------------------------------------------

static func glyphs_for(act: String, pad: bool) -> Array:
	Controls.ensure_actions()
	match act:
		"move":
			if pad:
				return [{"k": "stick", "t": "L", "arrows": true}]
			var s := ""
			for a in ["move_up", "move_left", "move_down", "move_right"]:
				var g := _first(a, false)
				if g.get("k") == "key" and String(g.get("t", "")).length() == 1:
					s += g["t"]
			if s.length() == 4:
				return [{"k": "key", "t": s}]
			return [{"k": "key", "t": "↑"}, {"k": "key", "t": "↓"}]
		"aim":
			return [{"k": "stick", "t": "R", "arrows": true}] if pad else [{"k": "mouse", "b": "move"}]
		"switch":
			return [_first("item_prev", pad), _first("item_next", pad)]
		"confirm":
			return [{"k": "face", "t": "A"}] if pad else [{"k": "key", "t": "Enter"}]
		"delete":
			return [{"k": "face", "t": "Y"}] if pad else [{"k": "key", "t": tr_key(KEY_DELETE)}]
		"dpad":
			return [{"k": "dpad"}] if pad else [{"k": "key", "t": "↑"}, {"k": "key", "t": "↓"}]
	if not InputMap.has_action(act):
		return [{"k": "key", "t": act}]
	return [_first(act, pad)]


static func _first(act: String, pad: bool) -> Dictionary:
	if not InputMap.has_action(act):
		return {"k": "key", "t": "?"}
	for e in InputMap.action_get_events(act):
		if pad:
			if e is InputEventJoypadButton:
				return _pad_button((e as InputEventJoypadButton).button_index)
			if e is InputEventJoypadMotion:
				var m := e as InputEventJoypadMotion
				match m.axis:
					JOY_AXIS_TRIGGER_LEFT: return {"k": "trigger", "t": "LT"}
					JOY_AXIS_TRIGGER_RIGHT: return {"k": "trigger", "t": "RT"}
					JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y: return {"k": "stick", "t": "L", "arrows": true}
					_: return {"k": "stick", "t": "R", "arrows": true}
		else:
			if e is InputEventKey:
				var k := e as InputEventKey
				var code := k.keycode
				if k.physical_keycode != KEY_NONE:
					code = k.physical_keycode
					if DisplayServer.get_name() != "headless":
						code = DisplayServer.keyboard_get_keycode_from_physical(k.physical_keycode)
				return {"k": "key", "t": tr_key(code)}
			if e is InputEventMouseButton:
				match (e as InputEventMouseButton).button_index:
					MOUSE_BUTTON_LEFT: return {"k": "mouse", "b": "left"}
					MOUSE_BUTTON_RIGHT: return {"k": "mouse", "b": "right"}
					MOUSE_BUTTON_MIDDLE: return {"k": "mouse", "b": "middle"}
					_: return {"k": "mouse", "b": "middle"}
	return {"k": "key", "t": "–"}


static func _pad_button(b: int) -> Dictionary:
	match b:
		JOY_BUTTON_A: return {"k": "face", "t": "A"}
		JOY_BUTTON_B: return {"k": "face", "t": "B"}
		JOY_BUTTON_X: return {"k": "face", "t": "X"}
		JOY_BUTTON_Y: return {"k": "face", "t": "Y"}
		JOY_BUTTON_LEFT_SHOULDER: return {"k": "bumper", "t": "LB"}
		JOY_BUTTON_RIGHT_SHOULDER: return {"k": "bumper", "t": "RB"}
		JOY_BUTTON_BACK: return {"k": "view"}
		JOY_BUTTON_START: return {"k": "menu"}
		JOY_BUTTON_LEFT_STICK: return {"k": "stick", "t": "L", "arrows": false}
		JOY_BUTTON_RIGHT_STICK: return {"k": "stick", "t": "R", "arrows": false}
		JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			return {"k": "dpad", "dir": b}
	return {"k": "face", "t": "?"}


## Short, German-friendly key names.
static func tr_key(code: int) -> String:
	match code:
		KEY_SPACE: return TranslationServer.translate("KEY_SPACE")
		KEY_ESCAPE: return "Esc"
		KEY_TAB: return "Tab"
		KEY_ENTER, KEY_KP_ENTER: return "Enter"
		KEY_SHIFT: return TranslationServer.translate("KEY_SHIFT")
		KEY_CTRL: return TranslationServer.translate("KEY_CTRL")
		KEY_ALT: return "Alt"
		KEY_DELETE: return TranslationServer.translate("KEY_DELETE")
		KEY_BACKSPACE: return TranslationServer.translate("KEY_BACKSPACE")
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_NONE: return "?"
	return OS.get_keycode_string(code)


# --- drawing ----------------------------------------------------------------------------------

func _glyph_width(g: Dictionary) -> float:
	var H := icon_height
	match g.get("k"):
		"key":
			var t: String = g.get("t", "")
			if t.length() <= 1 or t in ["↑", "↓", "←", "→"]:
				return H
			var f := UiTheme.font("body_bold")
			return maxf(H, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(_key_font(t))).x + H * 0.62)
		"mouse":
			return H * (1.25 if g.get("b") == "move" else 0.78)
		"bumper":
			return H * 1.45
		"trigger":
			return H * 1.0
	return H


func _key_font(t: String) -> float:
	return icon_height * (0.52 if t.length() <= 2 else 0.48)


func _draw() -> void:
	var x := 0.0
	for g in _glyphs:
		var w := _glyph_width(g)
		_draw_glyph(g, Rect2(x, 0, w, icon_height))
		x += w + icon_height * GAP


func _draw_glyph(g: Dictionary, r: Rect2) -> void:
	match g.get("k"):
		"key": _draw_key(String(g.get("t", "")), r)
		"mouse": _draw_mouse(String(g.get("b", "left")), r)
		"face": _draw_face(String(g.get("t", "A")), r)
		"bumper": _draw_bumper(String(g.get("t", "LB")), r)
		"trigger": _draw_trigger(String(g.get("t", "LT")), r)
		"stick": _draw_stick(String(g.get("t", "L")), bool(g.get("arrows", false)), r)
		"view": _draw_round_icon(r, "view")
		"menu": _draw_round_icon(r, "menu")
		"dpad": _draw_dpad(r, int(g.get("dir", -1)))


func _box(r: Rect2, bg: Color, radius: float, border := Color(0, 0, 0, 0), bw := 0, bottom := 0, edge := Color(0, 0, 0, 0)) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(int(radius))
	s.anti_aliasing = true
	if bw > 0:
		s.set_border_width_all(bw)
		s.border_color = border
	if bottom > 0:
		s.border_width_bottom = bottom
		s.border_color = edge
	draw_style_box(s, r)


func _text(t: String, r: Rect2, size: float, col: Color, font_kind := "body_bold", dy := 0.0) -> void:
	var f := UiTheme.font(font_kind)
	var fs := int(size)
	var asc := f.get_ascent(fs); var desc := f.get_descent(fs)
	var y := r.position.y + (r.size.y - (asc + desc)) * 0.5 + asc + dy + fs * 0.07
	draw_string(f, Vector2(r.position.x, y), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, col)


func _tri(c: Vector2, dir: Vector2, s: float, col: Color) -> void:
	var n := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([c + dir * s, c - dir * s * 0.6 + n * s * 0.75, c - dir * s * 0.6 - n * s * 0.75])
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.0, true)


func _draw_key(t: String, r: Rect2) -> void:
	var H := icon_height
	var rr := r.grow(-H * 0.04)
	_box(Rect2(rr.position + Vector2(0, H * 0.06), rr.size), Color(0, 0, 0, 0.45), H * 0.2)
	_box(rr, CAP, H * 0.18, Color(0, 0, 0, 0), 0, int(maxf(2.0, H * 0.09)), CAP_EDGE)
	# outline
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_border_width_all(int(maxf(1.0, H * 0.035)))
	s.border_color = Color("3a2618")
	s.set_corner_radius_all(int(H * 0.18))
	s.anti_aliasing = true
	draw_style_box(s, rr)
	var face := Rect2(rr.position, Vector2(rr.size.x, rr.size.y - maxf(2.0, H * 0.09)))
	if t in ["↑", "↓", "←", "→"]:
		var d := {"↑": Vector2.UP, "↓": Vector2.DOWN, "←": Vector2.LEFT, "→": Vector2.RIGHT}[t] as Vector2
		_tri(face.get_center(), d, H * 0.2, CAP_TEXT)
	else:
		_text(t, face, _key_font(t), CAP_TEXT)


func _draw_mouse(b: String, r: Rect2) -> void:
	var H := icon_height
	var mw := H * 0.66
	var body := Rect2(r.position.x + (r.size.x - mw) * 0.5, r.position.y + H * 0.02, mw, H * 0.94)
	_box(Rect2(body.position + Vector2(0, H * 0.05), body.size), Color(0, 0, 0, 0.45), mw * 0.5)
	_box(body, CAP, mw * 0.5, Color("3a2618"), int(maxf(1.0, H * 0.035)))
	var split_y := body.position.y + body.size.y * 0.44
	var cx := body.get_center().x
	var hl := UiTheme.CRIMSON_HI
	if b == "left" or b == "right":
		var pts := PackedVector2Array()
		var steps := 10
		var rad := mw * 0.5 - H * 0.05
		var cc := Vector2(cx, body.position.y + mw * 0.5)
		var sgn := -1.0 if b == "left" else 1.0
		pts.append(Vector2(cx + sgn * H * 0.025, split_y - H * 0.02))
		pts.append(Vector2(cx + sgn * H * 0.025, body.position.y + H * 0.06))
		for i in steps + 1:
			var a := -PI * 0.5 + sgn * (PI * 0.5) * i / steps
			pts.append(cc + Vector2(cos(a), sin(a)) * rad)
		pts.append(Vector2(cx + sgn * rad, split_y - H * 0.02))
		draw_colored_polygon(pts, hl)
	draw_line(Vector2(body.position.x + H * 0.03, split_y), Vector2(body.end.x - H * 0.03, split_y), Color("3a2618"), maxf(1.0, H * 0.03), true)
	draw_line(Vector2(cx, body.position.y + H * 0.03), Vector2(cx, split_y), Color("3a2618"), maxf(1.0, H * 0.03), true)
	if b == "middle":
		_box(Rect2(cx - H * 0.06, body.position.y + H * 0.12, H * 0.12, H * 0.22), hl, H * 0.06)
	if b == "move":
		_tri(Vector2(r.position.x + H * 0.11, r.get_center().y + H * 0.1), Vector2.LEFT, H * 0.11, UiTheme.GOLD)
		_tri(Vector2(r.end.x - H * 0.11, r.get_center().y + H * 0.1), Vector2.RIGHT, H * 0.11, UiTheme.GOLD)


func _draw_face(t: String, r: Rect2) -> void:
	var H := icon_height
	var c := r.get_center()
	var rad := H * 0.46
	draw_circle(c + Vector2(0, H * 0.05), rad, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(c, rad, PAD_RIM, true, -1.0, true)
	draw_circle(c, rad - maxf(1.5, H * 0.05), PAD_BODY, true, -1.0, true)
	var col: Color = PAD_COLORS.get(t, CAP)
	draw_arc(c, rad - H * 0.1, PI * 1.1, PI * 1.6, 12, Color(1, 1, 1, 0.12), maxf(1.0, H * 0.05), true)
	_text(t, r, H * 0.56, col, "body_bold", H * 0.01)


func _draw_bumper(t: String, r: Rect2) -> void:
	var H := icon_height
	var b := Rect2(r.position.x, r.position.y + H * 0.17, r.size.x, H * 0.66)
	_box(Rect2(b.position + Vector2(0, H * 0.05), b.size), Color(0, 0, 0, 0.45), H * 0.22)
	var s := StyleBoxFlat.new()
	s.bg_color = PAD_BODY
	s.border_color = PAD_RIM
	s.set_border_width_all(int(maxf(1.0, H * 0.05)))
	s.corner_radius_top_left = int(H * 0.3); s.corner_radius_top_right = int(H * 0.3)
	s.corner_radius_bottom_left = int(H * 0.12); s.corner_radius_bottom_right = int(H * 0.12)
	s.anti_aliasing = true
	draw_style_box(s, b)
	_text(t, b, H * 0.4, CAP)


func _draw_trigger(t: String, r: Rect2) -> void:
	var H := icon_height
	var b := Rect2(r.position.x + H * 0.08, r.position.y + H * 0.02, r.size.x - H * 0.16, H * 0.94)
	_box(Rect2(b.position + Vector2(0, H * 0.05), b.size), Color(0, 0, 0, 0.45), H * 0.2)
	var s := StyleBoxFlat.new()
	s.bg_color = PAD_BODY
	s.border_color = PAD_RIM
	s.set_border_width_all(int(maxf(1.0, H * 0.05)))
	s.corner_radius_top_left = int(H * 0.38); s.corner_radius_top_right = int(H * 0.38)
	s.corner_radius_bottom_left = int(H * 0.1); s.corner_radius_bottom_right = int(H * 0.1)
	s.anti_aliasing = true
	draw_style_box(s, b)
	_text(t, Rect2(b.position + Vector2(0, H * 0.06), b.size), H * 0.38, CAP)


func _draw_stick(t: String, arrows: bool, r: Rect2) -> void:
	var H := icon_height
	var c := r.get_center()
	var rad := H * 0.47
	draw_circle(c + Vector2(0, H * 0.05), rad, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(c, rad, PAD_RIM, true, -1.0, true)
	draw_circle(c, rad - maxf(1.5, H * 0.05), PAD_BODY, true, -1.0, true)
	draw_circle(c, rad * 0.56, Color("3b322c"), true, -1.0, true)
	draw_arc(c, rad * 0.56, 0, TAU, 24, Color(PAD_RIM, 0.9), maxf(1.0, H * 0.03), true)
	if arrows:
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_tri(c + d * rad * 0.78, d, H * 0.07, UiTheme.GOLD)
	_text(t, r, H * 0.36, CAP)


func _draw_round_icon(r: Rect2, kind: String) -> void:
	var H := icon_height
	var c := r.get_center()
	var rad := H * 0.46
	draw_circle(c + Vector2(0, H * 0.05), rad, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(c, rad, PAD_RIM, true, -1.0, true)
	draw_circle(c, rad - maxf(1.5, H * 0.05), PAD_BODY, true, -1.0, true)
	var lw := maxf(1.2, H * 0.05)
	if kind == "menu":
		for i in 3:
			var y := c.y + (i - 1) * H * 0.13
			draw_line(Vector2(c.x - H * 0.17, y), Vector2(c.x + H * 0.17, y), CAP, lw, true)
	else:
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.border_color = CAP
		s.set_border_width_all(int(lw))
		s.set_corner_radius_all(int(H * 0.03))
		s.anti_aliasing = true
		draw_style_box(s, Rect2(c + Vector2(-H * 0.18, -H * 0.13), Vector2(H * 0.24, H * 0.18)))
		var s2 := s.duplicate() as StyleBoxFlat
		s2.draw_center = true
		s2.bg_color = PAD_BODY
		draw_style_box(s2, Rect2(c + Vector2(-H * 0.06, -H * 0.04), Vector2(H * 0.24, H * 0.18)))


func _draw_dpad(r: Rect2, dir: int) -> void:
	var H := icon_height
	var c := r.get_center()
	var a := H * 0.15; var l := H * 0.44
	for rect in [Rect2(c.x - a, c.y - l, a * 2, l * 2), Rect2(c.x - l, c.y - a, l * 2, a * 2)]:
		_box(Rect2(rect.position + Vector2(0, H * 0.05), rect.size), Color(0, 0, 0, 0.45), H * 0.06)
	for rect in [Rect2(c.x - a, c.y - l, a * 2, l * 2), Rect2(c.x - l, c.y - a, l * 2, a * 2)]:
		_box(rect, PAD_BODY, H * 0.06, PAD_RIM, int(maxf(1.0, H * 0.04)))
	var dirs := {JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT}
	for k in dirs:
		var d: Vector2 = dirs[k]
		_tri(c + d * l * 0.62, d, H * 0.08, UiTheme.GOLD if (dir == -1 or dir == k) else Color(CAP, 0.35))
