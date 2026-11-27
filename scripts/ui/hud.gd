class_name Hud
extends CanvasLayer
## In-game overlay: hearts (quarters), coins, keys, item slot, minimap, region title, hint line with button
## prompts, toasts, screen flash, fades, chapter cards and the dialog box.
## All texts go through tr(): pass translation keys or plain strings.

signal card_closed

const HEART_SIZE := Vector2(54, 51)
const HEARTS_PER_ROW := 10

## The conversation box (also reachable through say() / choose()).
var dialog: DialogBox

var _root: Control
var _game: Control          # everything hidden by show_gameplay(false)
var _hearts: GridContainer
var _hp := -1
var _max_hp := 0
var _low := false
var _coins_label: Label
var _coins_shown := 0.0
var _coins := 0
var _keys_box: HBoxContainer
var _keys_label: Label
var _slot: Control
var _item_icon: TextureRect
var _item_label: Label
var _item_prompts: HBoxContainer
var _map_rect: TextureRect
var _map_placeholder: Control
var _map_zoom := 1.0
var _marker: _Marker
var _region: Control
var _region_title: Label
var _region_sub: Label
var _region_div: UiDivider
var _region_tw: Tween
var _toasts: VBoxContainer
var _hint: PanelContainer
var _hint_line: UiPromptLine
var _hint_seq := 0
var _hint_tw: Tween
var _flash: ColorRect
var _flash_tw: Tween
var _fade: ColorRect
var _vignette: TextureRect
var _card: Control
var _card_page: PanelContainer
var _card_prompt: UiPromptLine
var _card_waiting := false
var _card_tw: Tween
var _t := 0.0

signal _card_confirm


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.ensure_loaded()
	UiTheme.ensure_translations()
	_build()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.theme()
	add_child(_root)

	_vignette = TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 1.12)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gr.colors = PackedColorArray([Color(0.5, 0, 0, 0), Color(0.45, 0.0, 0.0, 0.0), Color(0.6, 0.02, 0.0, 0.9)])
	g.gradient = gr
	_vignette.texture = g
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_root.add_child(_vignette)

	_game = Control.new()
	_game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_game)
	_build_status()
	_build_minimap()
	_build_region()
	_build_hint()

	_toasts = VBoxContainer.new()
	_toasts.anchor_left = 1.0; _toasts.anchor_right = 1.0
	_toasts.offset_left = -760; _toasts.offset_right = -34; _toasts.offset_top = 300
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.add_theme_constant_override("separation", 10)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toasts)

	dialog = DialogBox.new()
	_root.add_child(dialog)
	dialog.started.connect(func() -> void: _hint.visible = false)
	dialog.finished.connect(func() -> void: _hint.visible = true)

	_build_card()

	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	_root.add_child(_flash)

	_fade = ColorRect.new()
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0, 0, 0, 0)
	_root.add_child(_fade)


# --- status cluster (top left) ---------------------------------------------------------------------

func _build_status() -> void:
	var smudge := UiTheme.tex_rect("smudge", Vector2(1000, 380), TextureRect.STRETCH_SCALE)
	smudge.position = Vector2(-260, -150)
	smudge.modulate.a = 0.55
	_game.add_child(smudge)

	_slot = Control.new()
	_slot.position = Vector2(34, 28)
	_slot.size = Vector2(128, 128)
	_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_slot)
	var ring := UiTheme.tex_rect("slot", Vector2(128, 128), TextureRect.STRETCH_SCALE)
	_slot.add_child(ring)
	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.position = Vector2(26, 26)
	_item_icon.size = Vector2(76, 76)
	_item_icon.pivot_offset = Vector2(38, 38)
	_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.add_child(_item_icon)
	_item_prompts = HBoxContainer.new()
	_item_prompts.position = Vector2(-10, 100)
	_item_prompts.size = Vector2(148, 30)
	_item_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot.add_child(_item_prompts)
	var pp := UiPrompt.new(); pp.action = "item_prev"; pp.icon_height = 30
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pn := UiPrompt.new(); pn.action = "item_next"; pn.icon_height = 30
	_item_prompts.add_child(pp); _item_prompts.add_child(sp); _item_prompts.add_child(pn)
	_item_label = UiTheme.label("", "Small", HORIZONTAL_ALIGNMENT_CENTER)
	_item_label.position = Vector2(-36, 136)
	_item_label.size = Vector2(200, 30)
	_item_label.add_theme_font_size_override("font_size", 21)
	_item_label.add_theme_color_override("font_color", UiTheme.GOLD_HI)
	_slot.add_child(_item_label)
	set_item(null, "")

	_hearts = GridContainer.new()
	_hearts.columns = HEARTS_PER_ROW
	_hearts.position = Vector2(180, 36)
	_hearts.add_theme_constant_override("h_separation", 2)
	_hearts.add_theme_constant_override("v_separation", 0)
	_hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(_hearts)

	var row := HBoxContainer.new()
	row.position = Vector2(184, 100)
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.name = "Counters"
	_game.add_child(row)
	row.add_child(UiTheme.tex_rect("coin", Vector2(42, 42)))
	_coins_label = UiTheme.label("0", "Counter")
	row.add_child(_coins_label)
	_keys_box = HBoxContainer.new()
	_keys_box.add_theme_constant_override("separation", 4)
	_keys_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new(); gap.custom_minimum_size.x = 22
	_keys_box.add_child(gap)
	_keys_box.add_child(UiTheme.tex_rect("key", Vector2(44, 44)))
	_keys_label = UiTheme.label("0", "Counter")
	_keys_box.add_child(_keys_label)
	_keys_box.visible = false
	row.add_child(_keys_box)
	set_hearts(12, 12)


# --- minimap (top right) ----------------------------------------------------------------------------

func _build_minimap() -> void:
	var S := 256.0
	var mm := Control.new()
	mm.anchor_left = 1.0; mm.anchor_right = 1.0
	mm.offset_left = -S - 30; mm.offset_right = -30; mm.offset_top = 24; mm.offset_bottom = 24 + S
	mm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game.add_child(mm)
	var inner := S * 150.0 / 352.0
	var r := Rect2(Vector2(S * 0.5 - inner, S * 0.5 - inner), Vector2(inner * 2.0, inner * 2.0))
	_map_placeholder = _MapPlaceholder.new()
	_map_placeholder.position = r.position
	_map_placeholder.size = r.size
	mm.add_child(_map_placeholder)
	_map_rect = TextureRect.new()
	_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_map_rect.position = r.position
	_map_rect.size = r.size
	_map_rect.material = UiTheme.material("disc").duplicate()
	_map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.visible = false
	mm.add_child(_map_rect)
	_marker = _Marker.new()
	_marker.position = r.position
	_marker.size = r.size
	mm.add_child(_marker)
	mm.add_child(UiTheme.tex_rect("minimap_frame", Vector2(S, S), TextureRect.STRETCH_SCALE))
	var n := UiTheme.label("N", "Counter", HORIZONTAL_ALIGNMENT_CENTER)
	n.add_theme_font_size_override("font_size", 20)
	n.add_theme_color_override("font_color", UiTheme.GOLD_HI)
	n.position = Vector2(S * 0.5 - 20, 21)
	n.size = Vector2(40, 24)
	mm.add_child(n)


class _MapPlaceholder:
	extends Control
	## Unexplored map: an inked parchment disc with a compass rose.
	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		draw_circle(c, r, Color("cdb385"), true, -1.0, true)
		draw_circle(c, r * 0.98, Color("dcc597"), true, -1.0, true)
		var ink := Color(0.25, 0.15, 0.08, 0.35)
		for k in 3:
			draw_arc(c, r * (0.3 + k * 0.25), 0, TAU, 48, ink, 1.0, true)
		for i in 8:
			var a := i * PI / 4.0
			var l := r * (0.92 if i % 2 == 0 else 0.6)
			draw_line(c, c + Vector2.from_angle(a) * l, ink, 1.0, true)
		var star := PackedVector2Array()
		for i in 8:
			var a := i * PI / 4.0 - PI * 0.5
			star.append(c + Vector2.from_angle(a) * (r * 0.28 if i % 2 == 0 else r * 0.08))
		draw_colored_polygon(star, Color(0.45, 0.1, 0.06, 0.55))
		# burned rim
		for k in 10:
			draw_arc(c, r - k, 0, TAU, 64, Color(0.35, 0.2, 0.08, 0.10), 1.2, true)


class _Marker:
	extends Control
	## Player marker: a small gold arrowhead (uv position on the map, heading in radians, 0 = up).
	var uv := Vector2(0.5, 0.5)
	var heading := 0.0
	var follow := false
	func _draw() -> void:
		var p := (Vector2(0.5, 0.5) if follow else uv) * size
		var d := Vector2.UP.rotated(heading)
		var n := Vector2(-d.y, d.x)
		var pts := PackedVector2Array([p + d * 11.0, p - d * 7.0 + n * 8.0, p - d * 3.0, p - d * 7.0 - n * 8.0])
		var sh := PackedVector2Array()
		for q in pts:
			sh.append(q + Vector2(1.5, 2.0))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.6))
		draw_colored_polygon(pts, UiTheme.GOLD_HI)
		pts.append(pts[0])
		draw_polyline(pts, Color("5a2c0a"), 1.5, true)


# --- region title ------------------------------------------------------------------------------------

func _build_region() -> void:
	_region = Control.new()
	_region.anchor_left = 0.0; _region.anchor_right = 1.0
	_region.offset_top = 170; _region.offset_bottom = 420
	_region.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region.modulate.a = 0.0
	_root.add_child(_region)
	var sm := UiTheme.tex_rect("smudge", Vector2(1400, 360), TextureRect.STRETCH_SCALE)
	sm.anchor_left = 0.5; sm.anchor_right = 0.5
	sm.offset_left = -700; sm.offset_right = 700; sm.offset_top = -50; sm.offset_bottom = 310
	sm.modulate.a = 0.85
	_region.add_child(sm)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region.add_child(v)
	_region_sub = UiTheme.label("", "Caption", HORIZONTAL_ALIGNMENT_CENTER)
	_region_sub.add_theme_font_size_override("font_size", 26)
	v.add_child(_region_sub)
	_region_title = UiTheme.label("", "", HORIZONTAL_ALIGNMENT_CENTER)
	_region_title.add_theme_font_override("font", UiTheme.font_spaced("head_black", 10))
	_region_title.add_theme_font_size_override("font_size", 96)
	_region_title.add_theme_color_override("font_color", Color.WHITE)
	_region_title.add_theme_color_override("font_outline_color", Color(0.09, 0.05, 0.02, 1))
	_region_title.add_theme_constant_override("outline_size", 10)
	_region_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_region_title.add_theme_constant_override("shadow_offset_y", 6)
	_region_title.add_theme_constant_override("shadow_outline_size", 18)
	_region_title.material = UiTheme.gold_material(28, 90)
	v.add_child(_region_title)
	_region_div = UiDivider.new(720)
	_region_div.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_region_div.custom_minimum_size.y = 40
	v.add_child(_region_div)


# --- hint line (bottom) -----------------------------------------------------------------------------

func _build_hint() -> void:
	_hint = PanelContainer.new()
	_hint.add_theme_stylebox_override("panel", UiTheme.sb("plaque", [200, 14, 200, 14], [150, 14, 150, 16]))
	_hint.anchor_left = 0.5; _hint.anchor_right = 0.5; _hint.anchor_top = 1.0; _hint.anchor_bottom = 1.0
	_hint.offset_top = -124; _hint.offset_bottom = -44
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.modulate.a = 0.0
	_root.add_child(_hint)
	_hint_line = UiPromptLine.new("Small", 40)
	_hint_line.add_theme_constant_override("separation", 10)
	_hint.add_child(_hint_line)


# --- chapter card ------------------------------------------------------------------------------------

func _build_card() -> void:
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.visible = false
	_root.add_child(_card)
	var black := ColorRect.new()
	black.color = Color(0.012, 0.008, 0.006)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.add_child(black)
	var glow := TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.32, 0.16, 0.06, 0.5)); gr.set_color(1, Color(0, 0, 0, 0))
	g.gradient = gr
	glow.texture = g
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.add_child(glow)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(cc)
	_card_page = PanelContainer.new()
	_card_page.add_theme_stylebox_override("panel", UiTheme.panel_parch([110, 80, 110, 70]))
	_card_page.custom_minimum_size = Vector2(1240, 0)
	_card_page.pivot_offset = Vector2(620, 300)
	cc.add_child(_card_page)
	_card_prompt = UiPromptLine.new("InkLabel", 36)
	_card_prompt.text = "UI_CONTINUE_PROMPT"


func _fill_card(lines: PackedStringArray) -> void:
	for c in _card_page.get_children():
		_card_page.remove_child(c)
		if c != _card_prompt:
			c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_page.add_child(v)
	var caption := ""
	var title := ""
	var body: PackedStringArray = []
	if lines.size() == 1:
		title = lines[0]
	elif lines.size() >= 2:
		caption = lines[0]
		title = lines[1]
		body = lines.slice(2)
	if caption != "":
		var c := UiTheme.label(caption, "InkCaption", HORIZONTAL_ALIGNMENT_CENTER)
		c.add_theme_font_size_override("font_size", 28)
		v.add_child(c)
	var t := UiTheme.label(title, "InkHeading", HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_font_override("font", UiTheme.font_spaced("head_black", 4))
	t.add_theme_font_size_override("font_size", 58)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var d := UiDivider.new(620)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	d.custom_minimum_size.y = 44
	v.add_child(d)
	if not body.is_empty():
		var sp := Control.new(); sp.custom_minimum_size.y = 8
		v.add_child(sp)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 26)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(h)
		var text := tr(body[0])
		for i in range(1, body.size()):
			text += "\n" + tr(body[i])
		var first := text.substr(0, 1)
		var box := UiTheme.tex_rect("initial", Vector2(132, 132), TextureRect.STRETCH_SCALE)
		box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(box)
		var letter := UiTheme.label(first, "", HORIZONTAL_ALIGNMENT_CENTER)
		letter.add_theme_font_override("font", UiTheme.font("head_black"))
		letter.add_theme_font_size_override("font_size", 96)
		letter.add_theme_color_override("font_color", Color.WHITE)
		letter.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
		letter.add_theme_constant_override("outline_size", 6)
		letter.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		letter.offset_top = -4
		letter.material = UiTheme.gold_material(10, 110, 0.0)
		box.add_child(letter)
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.add_theme_font_size_override("normal_font_size", 32)
		rt.add_theme_font_size_override("italics_font_size", 32)
		rt.add_theme_constant_override("line_separation", 8)
		rt.text = "[i]" + text.substr(1) + "[/i]"
		rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(rt)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot)
	if _card_prompt.get_parent():
		_card_prompt.get_parent().remove_child(_card_prompt)
	foot.add_child(_card_prompt)
	_card_prompt.modulate.a = 0.0


# --- public API ---------------------------------------------------------------------------------------

## Hit points in quarter hearts; max_hp / 4 heart containers are shown.
func set_hearts(hp: int, max_hp: int) -> void:
	max_hp = maxi(max_hp, 4)
	hp = clampi(hp, 0, max_hp)
	var n := ceili(max_hp / 4.0)
	while _hearts.get_child_count() < n:
		var h := UiTheme.tex_rect("heart_4", HEART_SIZE, TextureRect.STRETCH_SCALE)
		h.pivot_offset = HEART_SIZE * 0.5
		_hearts.add_child(h)
		if _max_hp > 0:
			_pop(h, Color(1.6, 1.4, 0.8))
	while _hearts.get_child_count() > n:
		var c := _hearts.get_child(_hearts.get_child_count() - 1)
		_hearts.remove_child(c)
		c.queue_free()
	for i in n:
		var q := clampi(hp - i * 4, 0, 4)
		var h := _hearts.get_child(i) as TextureRect
		var old := clampi(_hp - i * 4, 0, 4) if _hp >= 0 else q
		h.texture = UiTheme.tex("heart_%d" % q)
		if _hp >= 0 and q != old:
			_pop(h, Color(2.0, 2.0, 2.0) if q < old else Color(1.5, 1.3, 0.7))
	_hp = hp
	_max_hp = max_hp
	_low = hp <= 4 or hp * 4 <= max_hp
	if hp <= 0:
		_low = false


func _pop(c: Control, flash_col: Color) -> void:
	var tw := c.create_tween().set_parallel()
	c.scale = Vector2(1.3, 1.3)
	c.modulate = flash_col
	tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate", Color.WHITE, 0.4)


func set_coins(n: int) -> void:
	_coins = n
	if is_inside_tree():
		create_tween().tween_property(self, "_coins_shown", float(n), clampf(absf(n - _coins_shown) * 0.02, 0.15, 0.8))
		_pop(_coins_label.get_parent().get_child(0), Color(1.5, 1.4, 1.0))
	else:
		_coins_shown = n
	_coins_label.text = str(int(_coins_shown))


func set_keys(n: int) -> void:
	_keys_box.visible = n > 0
	_keys_label.text = str(n)


## Selected item: icon (null = empty slot) and its name (translated).
func set_item(icon: Texture2D, label: String) -> void:
	_item_icon.texture = icon
	_item_label.text = label
	_item_prompts.visible = icon != null
	_slot.modulate.a = 1.0 if icon != null else 0.75
	if icon != null and is_inside_tree():
		_pop(_item_icon, Color(1.4, 1.3, 1.0))


## Minimap image (null = placeholder). zoom > 1 shows a part of the map that follows the marker.
func set_minimap(tex: Texture2D, zoom := 1.0) -> void:
	_map_rect.texture = tex
	_map_rect.visible = tex != null
	_map_placeholder.visible = tex == null
	_map_zoom = maxf(zoom, 1.0)
	_map_rect.material.set_shader_parameter("zoom", _map_zoom)
	_update_map_view()


## Player marker position in map texture uv (0..1) and heading in radians (0 = up / north).
func set_marker(uv: Vector2, heading := 0.0) -> void:
	_marker.uv = uv
	_marker.heading = heading
	_update_map_view()


func _update_map_view() -> void:
	var follow := _map_zoom > 1.0 and _map_rect.texture != null
	_marker.follow = follow
	_map_rect.material.set_shader_parameter("center", _marker.uv if follow else Vector2(0.5, 0.5))
	_marker.queue_redraw()


## Big centred place name that fades in and out ("Hohenwacht"). Optional small caption above it.
func region_title(text: String, subtitle := "") -> void:
	_region_title.text = text
	_region_sub.text = subtitle
	_region_sub.visible = subtitle != ""
	if _region_tw:
		_region_tw.kill()
	_region.modulate.a = 0.0
	_region_title.pivot_offset = _region_title.size * 0.5
	_region_title.scale = Vector2(0.97, 0.97)
	_region_div.custom_minimum_size.x = 200
	_region_tw = create_tween()
	_region_tw.set_parallel()
	_region_tw.tween_property(_region, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_SINE)
	_region_tw.tween_property(_region_title, "scale", Vector2.ONE, 4.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_region_tw.tween_property(_region_div, "custom_minimum_size:x", 760.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_region_tw.chain().tween_interval(2.6)
	_region_tw.chain().tween_property(_region, "modulate:a", 0.0, 1.4).set_trans(Tween.TRANS_SINE)


## Bottom hint with inline prompts, e.g. "{ATTACK} Angreifen   {BLOCK} Blocken". seconds <= 0: stays.
func show_hint(text: String, seconds := 0.0) -> void:
	_hint_seq += 1
	var my := _hint_seq
	_hint_line.text = text
	_hint.reset_size()
	_hint.offset_left = 0; _hint.offset_right = 0
	if _hint_tw:
		_hint_tw.kill()
	_hint_tw = create_tween()
	_hint_tw.tween_property(_hint, "modulate:a", 1.0, 0.25)
	if seconds > 0.0:
		await get_tree().create_timer(seconds, true).timeout
		if my == _hint_seq:
			hide_hint()


func hide_hint() -> void:
	_hint_seq += 1
	if _hint_tw:
		_hint_tw.kill()
	_hint_tw = create_tween()
	_hint_tw.tween_property(_hint, "modulate:a", 0.0, 0.3)


## Small message on the right below the minimap ("Schlüssel erhalten").
func toast(text: String, seconds := 2.8) -> void:
	var p := PanelContainer.new()
	p.theme_type_variation = "DarkPanel"
	p.add_theme_stylebox_override("panel", UiTheme.panel_dark([22, 12, 28, 12]))
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var ic := UiTheme.tex_rect("cross", Vector2(28, 28))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := UiTheme.label(text, "Small")
	l.add_theme_font_size_override("font_size", 25)
	h.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 4:
		var o := _toasts.get_child(0)
		_toasts.remove_child(o)
		o.queue_free()
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(seconds)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


## Full-screen colour flash fading out over ms (hit, lightning, holy light).
func flash(color: Color, alpha := 0.6, ms := 250) -> void:
	if _flash_tw:
		_flash_tw.kill()
	_flash.color = Color(color, alpha)
	_flash_tw = create_tween()
	_flash_tw.tween_property(_flash, "color:a", 0.0, ms / 1000.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Fades the screen to black; await it.
func fade_out(ms := 600) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, ms / 1000.0).set_trans(Tween.TRANS_SINE)
	await tw.finished


## Fades back from black; await it.
func fade_in(ms := 600) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, ms / 1000.0).set_trans(Tween.TRANS_SINE)
	await tw.finished


## Chapter card on black: lines[0] caption ("Kapitel I"), lines[1] title, further lines = body text with an
## illuminated initial. Waits for the player to confirm. keep_black leaves the screen black afterwards.
func card(lines: PackedStringArray, keep_black := false) -> void:
	_fill_card(lines)
	_card.visible = true
	_card.modulate.a = 0.0
	_card_page.modulate.a = 0.0
	_card_page.scale = Vector2(0.97, 0.97)
	var tw := create_tween()
	_card_tw = tw
	tw.tween_property(_card, "modulate:a", 1.0, 0.6)
	tw.tween_property(_card_page, "modulate:a", 1.0, 0.7)
	tw.parallel().tween_property(_card_page, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.6)
	tw.tween_property(_card_prompt, "modulate:a", 1.0, 0.4)
	await tw.finished
	_card_waiting = true
	await _card_confirm
	_card_waiting = false
	if keep_black:
		_fade.color.a = 1.0
	var tw2 := create_tween()
	tw2.tween_property(_card_page, "modulate:a", 0.0, 0.4)
	tw2.tween_property(_card, "modulate:a", 0.0, 0.6)
	await tw2.finished
	_card.visible = false
	card_closed.emit()


## Dialog shortcuts (see DialogBox).
func say(portrait: Texture2D, speaker: String, text: String) -> void:
	await dialog.say(portrait, speaker, text)


func choose(portrait: Texture2D, speaker: String, text: String, options: PackedStringArray) -> int:
	return await dialog.choose(portrait, speaker, text, options)


## Hides / shows the gameplay widgets (hearts, counters, item, minimap) e.g. during cutscenes.
func show_gameplay(v: bool, ms := 300) -> void:
	if ms <= 0:
		_game.modulate.a = 1.0 if v else 0.0
		return
	create_tween().tween_property(_game, "modulate:a", 1.0 if v else 0.0, ms / 1000.0)


# --- per frame ---------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	_t += dt
	var shown := str(int(round(_coins_shown)))
	if _coins_label.text != shown:
		_coins_label.text = shown
	# low health: the last heart beats, the screen edge glows red
	var target := 0.0
	if _low:
		var beat := pow(maxf(sin(_t * 5.2), 0.0), 6.0)
		target = 0.18 + beat * 0.32
		var idx := clampi(ceili(_hp / 4.0) - 1, 0, _hearts.get_child_count() - 1)
		if _hearts.get_child_count() > 0:
			var h := _hearts.get_child(idx) as Control
			h.scale = Vector2.ONE * (1.0 + beat * 0.14)
	_vignette.modulate.a = lerpf(_vignette.modulate.a, target, minf(dt * 8.0, 1.0))
	if _region_title.material and _region.modulate.a > 0.0:
		_region_title.material.set_shader_parameter("top_y", _region_title.size.y * 0.5 - 48.0)
		_region_title.material.set_shader_parameter("height", 92.0)


func _unhandled_input(e: InputEvent) -> void:
	if _card.visible and not _card_waiting and _card_tw and _card_tw.is_running() \
			and (e.is_action_pressed("use") or e.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_card_tw.custom_step(10.0)  # skip the intro animation
		return
	if not _card_waiting:
		return
	if e.is_action_pressed("use") or e.is_action_pressed("ui_accept") \
			or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		_card_confirm.emit()
