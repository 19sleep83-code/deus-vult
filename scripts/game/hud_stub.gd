class_name HudStub
extends CanvasLayer
## Simple HUD used until the medieval UI is in (and in automated tests, where `auto` skips waiting):
## hearts, coins, hint line, region title, dialog box with portrait and typewriter text, fades and chapter cards.

static var auto := false        # tests: dialogs continue by themselves

var _hearts: Control
var _coins: Label
var _hint: Label
var _hint_t := 0.0
var _region: Label
var _toast: Label
var _dlg: PanelContainer
var _dlg_name: Label
var _dlg_text: RichTextLabel
var _dlg_portrait: TextureRect
var _dlg_more: Label
var _fade: ColorRect
var _flash: ColorRect
var _card: Label
var _hp := 12
var _max := 12

const GOLD := Color("e3c27a")


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_hearts = Control.new()
	_hearts.position = Vector2(36, 30)
	_hearts.size = Vector2(600, 60)
	_hearts.draw.connect(_draw_hearts)
	root.add_child(_hearts)
	_coins = _label(root, 30, GOLD)
	_coins.position = Vector2(40, 92)
	_hint = _label(root, 30, Color.WHITE)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(-800, -120); _hint.size = Vector2(1600, 60)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 10)
	_region = _label(root, 72, GOLD)
	_region.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_region.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region.position = Vector2(-800, 140); _region.size = Vector2(1600, 100)
	_region.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_region.add_theme_constant_override("outline_size", 14)
	_region.modulate.a = 0.0
	_toast = _label(root, 30, Color.WHITE)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.position = Vector2(-600, 40); _toast.size = Vector2(1200, 50)
	_toast.modulate.a = 0.0
	# dialog
	_dlg = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.06, 0.92)
	sb.border_color = GOLD.darkened(0.25)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	_dlg.add_theme_stylebox_override("panel", sb)
	_dlg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dlg.position = Vector2(-820, -330); _dlg.size = Vector2(1640, 290)
	_dlg.visible = false
	root.add_child(_dlg)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 26)
	_dlg.add_child(hb)
	_dlg_portrait = TextureRect.new()
	_dlg_portrait.custom_minimum_size = Vector2(240, 240)
	_dlg_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dlg_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(_dlg_portrait)
	var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	_dlg_name = _label(vb, 34, GOLD)
	_dlg_text = RichTextLabel.new()
	_dlg_text.bbcode_enabled = false
	_dlg_text.fit_content = true
	_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_text.add_theme_font_size_override("normal_font_size", 32)
	_dlg_text.add_theme_color_override("default_color", Color("f2eadb"))
	vb.add_child(_dlg_text)
	_dlg_more = _label(vb, 24, GOLD.darkened(0.1))
	_dlg_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_flash = ColorRect.new(); _flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE; _flash.color = Color(1, 1, 1, 0)
	root.add_child(_flash)
	_fade = ColorRect.new(); _fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _fade.color = Color(0, 0, 0, 0)
	root.add_child(_fade)
	_card = _label(root, 40, Color("efe6d2"))
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.visible = false


func _label(parent: Node, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _process(dt: float) -> void:
	if _hint_t > 0.0:
		_hint_t -= dt
		if _hint_t <= 0.0:
			create_tween().tween_property(_hint, "modulate:a", 0.0, 0.5)


# ---------------------------------------------------------------- hearts
func set_hearts(hp: int, max_hp: int) -> void:
	_hp = hp; _max = max_hp
	_hearts.queue_redraw()


func _draw_hearts() -> void:
	var n := int(ceil(_max / 4.0))
	for i in n:
		var c := Vector2(26 + i * 52, 26)
		var fill := clampi(_hp - i * 4, 0, 4) / 4.0
		_heart(c, 22, Color(0.15, 0.05, 0.06, 0.85))
		if fill > 0.0:
			_heart(c, 18 * (0.55 + 0.45 * fill), Color("d8203a") if fill >= 1.0 else Color("d8203a").lerp(Color("6a1018"), 1.0 - fill))


func _heart(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 40:
		var t := TAU * k / 40.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		pts.append(c + Vector2(x, y) * r / 17.0)
	_hearts.draw_colored_polygon(pts, col)


func set_coins(n: int) -> void: _coins.text = "Silber: %d" % n
func set_keys(_n: int) -> void: pass
func set_item(_icon: Texture2D, _label_text: String) -> void: pass


# ---------------------------------------------------------------- text
const TOKENS := {"{ATTACK}": ["Linke Maustaste", "RT"], "{BLOCK}": ["Rechte Maustaste", "LT"], "{USE}": ["Leertaste", "A"],
	"{SWITCH}": ["Q/E", "LB/RB"], "{INV}": ["Tab", "View"], "{PAUSE}": ["Esc", "Menu"], "{MOVE}": ["WASD", "Linker Stick"],
	"{AIM}": ["Maus", "Rechter Stick"]}


static func tokens(s: String) -> String:
	for k in TOKENS:
		s = s.replace(k, "[" + TOKENS[k][1 if Controls.using_pad else 0] + "]")
	return s


func show_hint(text: String, sec := 8.0) -> void:
	_hint.text = tokens(text)
	_hint.modulate.a = 1.0
	_hint_t = sec
	print("HINT ", text)


func hide_hint() -> void: _hint_t = 0.01


func region_title(text: String) -> void:
	_region.text = text
	var tw := create_tween()
	tw.tween_property(_region, "modulate:a", 1.0, 0.8)
	tw.tween_interval(2.2)
	tw.tween_property(_region, "modulate:a", 0.0, 1.0)


func toast(text: String) -> void:
	_toast.text = text
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.25); tw.tween_interval(2.0); tw.tween_property(_toast, "modulate:a", 0.0, 0.5)


func flash(c: Color, a: float, ms: float) -> void:
	_flash.color = Color(c, a)
	create_tween().tween_property(_flash, "color:a", 0.0, ms / 1000.0)


func _confirm_pressed() -> bool:
	return Input.is_action_just_pressed("use") or Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("back")


func _wait_confirm() -> void:
	while true:
		await get_tree().process_frame
		if auto or _confirm_pressed():
			return


func say(portrait: Texture2D, speaker: String, text: String) -> void:
	print("[%s] %s" % [speaker, text])
	_dlg.visible = true
	_dlg_portrait.texture = portrait
	_dlg_portrait.visible = portrait != null
	_dlg_name.text = speaker
	_dlg_text.text = tokens(text)
	_dlg_text.visible_ratio = 0.0
	_dlg_more.text = ""
	var n := _dlg_text.text.length()
	var shown := 0.0
	await get_tree().process_frame
	while shown < n:
		await get_tree().process_frame
		if auto:
			break
		if _confirm_pressed():
			break
		shown += get_process_delta_time() * 55.0
		_dlg_text.visible_characters = int(shown)
	_dlg_text.visible_ratio = 1.0
	_dlg_more.text = "▼  " + ("A" if Controls.using_pad else "Leertaste / Klick")
	await _wait_confirm()
	_dlg.visible = false


func choose(portrait: Texture2D, speaker: String, text: String, options: PackedStringArray) -> int:
	await say(portrait, speaker, text + "\n" + " / ".join(options))
	return 0


func fade_out(ms := 600.0) -> void:
	var tw := create_tween(); tw.tween_property(_fade, "color:a", 1.0, ms / 1000.0)
	await tw.finished


func fade_in(ms := 600.0) -> void:
	var tw := create_tween(); tw.tween_property(_fade, "color:a", 0.0, ms / 1000.0)
	await tw.finished


func card(lines: PackedStringArray) -> void:
	print("CARD ", lines)
	_fade.color.a = 1.0
	_card.text = "\n".join(lines)
	_card.visible = true
	_card.modulate.a = 0.0
	var tw := create_tween(); tw.tween_property(_card, "modulate:a", 1.0, 1.0)
	await tw.finished
	if not auto:
		await get_tree().create_timer(1.0).timeout
	await _wait_confirm()
	_card.visible = false
	await fade_in(600)
