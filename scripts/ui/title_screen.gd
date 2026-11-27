class_name TitleScreen
extends CanvasLayer
## Title screen overlay: gilded "DEUS VULT", drifting embers and ash, main menu, save slots, options and
## controls. Transparent - put any 3D scene behind it.
## Slots are numbered 1..3 (as SaveSystem). If nothing is connected to quit_requested, "Beenden" quits the game itself.

signal new_game(slot: int)
signal continue_game(slot: int)
signal quit_requested

var main: UiPage
var slots: SaveSlotsMenu
var options: OptionsMenu
var controls: ControlsMenu
var _root: Control
var _title: Label
var _title_block: Control
var _menu: VBoxContainer
var _buttons := {}
var _marks: Array[TextureRect] = []
var _mark_tw: Tween


class _Main:
	extends UiPage
	func _on_back() -> void:
		pass  # nothing below the title menu


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.ensure_loaded()
	UiTheme.ensure_translations()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.theme()
	add_child(_root)
	_build_atmosphere()
	main = _Main.new()
	main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(main)
	_build_title()
	_build_menu()
	slots = SaveSlotsMenu.new()
	_root.add_child(slots)
	slots.slot_chosen.connect(_on_slot)
	options = OptionsMenu.new()
	_root.add_child(options)
	controls = ControlsMenu.new()
	_root.add_child(controls)
	for p in [slots, options, controls]:
		p.closed.connect(_sub_closed)


func _ready() -> void:
	open()


## Shows the title menu (again), with the intro animation.
func open() -> void:
	visible = true
	(_buttons["continue"] as Button).disabled = not UiBridge.any_save()
	main.default_focus = _buttons["continue"] if UiBridge.any_save() else _buttons["new"]
	main.open()
	main.modulate.a = 1.0
	_title_block.modulate.a = 0.0
	_title.scale = Vector2(1.04, 1.04)
	_menu.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_title_block, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_title, "scale", Vector2.ONE, 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_menu, "modulate:a", 1.0, 0.8).set_delay(0.9)


## Hides everything (e.g. when the game starts).
func close() -> void:
	for p in [slots, options, controls]:
		p.dismiss()
	main.dismiss()
	visible = false


# --- building -------------------------------------------------------------------------------------

func _build_atmosphere() -> void:
	# darken the edges and the lower half so the menu reads over any scene
	var vg := TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.42)
	g.fill_to = Vector2(1.15, 1.1)
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gr.colors = PackedColorArray([Color(0, 0, 0, 0.15), Color(0.02, 0.01, 0.0, 0.45), Color(0.01, 0.0, 0.0, 0.92)])
	g.gradient = gr
	vg.texture = g
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vg.stretch_mode = TextureRect.STRETCH_SCALE
	vg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(vg)
	var glow := TextureRect.new()
	var g2 := GradientTexture2D.new()
	g2.fill_from = Vector2(0.5, 1.0)
	g2.fill_to = Vector2(0.5, 0.45)
	var gr2 := Gradient.new()
	gr2.set_color(0, Color(0.85, 0.3, 0.05, 0.22))
	gr2.set_color(1, Color(0.5, 0.15, 0.0, 0.0))
	g2.gradient = gr2
	glow.texture = g2
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	_root.add_child(glow)
	_root.add_child(_embers())
	_root.add_child(_ash())


func _embers() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = UiTheme.tex("ember")
	p.amount = 110
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.position = Vector2(960, 1110)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1200, 30)
	p.direction = Vector2(0.15, -1)
	p.spread = 22.0
	p.gravity = Vector2(0, -10)
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 150.0
	p.tangential_accel_min = -18.0
	p.tangential_accel_max = 18.0
	p.damping_min = 2.0
	p.damping_max = 6.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.42
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6)); sc.add_point(Vector2(0.2, 1.0)); sc.add_point(Vector2(1, 0.3))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.85, 0.45, 0), Color(1, 0.72, 0.3, 1), Color(1, 0.38, 0.08, 0.8), Color(0.6, 0.1, 0.02, 0)])
	p.color_ramp = ramp
	p.hue_variation_min = -0.03
	p.hue_variation_max = 0.03
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	return p


func _ash() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = UiTheme.tex("ember")
	p.amount = 46
	p.lifetime = 14.0
	p.preprocess = 14.0
	p.position = Vector2(960, 300)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1200, 700)
	p.direction = Vector2(1, 0.35)
	p.spread = 40.0
	p.gravity = Vector2(0, 6)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 30.0
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	p.scale_amount_min = 0.1
	p.scale_amount_max = 0.28
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(0.7, 0.66, 0.6, 0), Color(0.7, 0.66, 0.6, 0.35), Color(0.55, 0.5, 0.46, 0.3), Color(0.5, 0.45, 0.4, 0)])
	p.color_ramp = ramp
	return p


func _build_title() -> void:
	_title_block = VBoxContainer.new()
	var tb := _title_block as VBoxContainer
	tb.anchor_left = 0.0; tb.anchor_right = 1.0
	tb.offset_top = 120; tb.offset_bottom = 420
	tb.alignment = BoxContainer.ALIGNMENT_CENTER
	tb.add_theme_constant_override("separation", 0)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(tb)
	var halo := UiTheme.tex_rect("smudge", Vector2(1500, 460), TextureRect.STRETCH_SCALE)
	halo.anchor_left = 0.5; halo.anchor_right = 0.5
	halo.offset_left = -750; halo.offset_right = 750; halo.offset_top = 40; halo.offset_bottom = 500
	halo.modulate.a = 0.75
	main.add_child(halo)
	main.move_child(halo, 0)
	_title = UiTheme.label("UI_GAME_TITLE", "", HORIZONTAL_ALIGNMENT_CENTER)
	_title.add_theme_font_override("font", UiTheme.font_spaced("head_black", 22))
	_title.add_theme_font_size_override("font_size", 164)
	_title.add_theme_color_override("font_color", Color.WHITE)
	_title.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.015))
	_title.add_theme_constant_override("outline_size", 14)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	_title.add_theme_constant_override("shadow_offset_y", 10)
	_title.add_theme_constant_override("shadow_outline_size", 30)
	_title.material = UiTheme.gold_material(40, 150)
	_title.resized.connect(func() -> void: _title.pivot_offset = _title.size * 0.5)
	tb.add_child(_title)
	var div := UiDivider.new(860)
	div.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	div.custom_minimum_size.y = 46
	tb.add_child(div)
	var sub := UiTheme.label("UI_GAME_SUBTITLE", "", HORIZONTAL_ALIGNMENT_CENTER)
	sub.add_theme_font_override("font", UiTheme.font_spaced("head_reg", 8))
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", UiTheme.TEXT)
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	sub.add_theme_constant_override("shadow_outline_size", 8)
	tb.add_child(sub)


func _build_menu() -> void:
	_menu = VBoxContainer.new()
	_menu.anchor_left = 0.5; _menu.anchor_right = 0.5
	_menu.offset_left = -330; _menu.offset_right = 330
	_menu.offset_top = 520; _menu.offset_bottom = 940
	_menu.add_theme_constant_override("separation", 2)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(_menu)
	var entries := [
		["new", "UI_NEW_GAME", _open_sub.bind("new")],
		["continue", "UI_CONTINUE", _open_sub.bind("continue")],
		["options", "UI_OPTIONS", _open_sub.bind("options")],
		["controls", "UI_CONTROLS", _open_sub.bind("controls")],
		["quit", "UI_QUIT", _quit],
	]
	for e in entries:
		var b := Button.new()
		b.theme_type_variation = "TitleButton"
		b.text = e[1]
		b.custom_minimum_size = Vector2(660, 76)
		b.pressed.connect(e[2])
		b.focus_entered.connect(_move_marks.bind(b))
		_menu.add_child(b)
		_buttons[e[0]] = b
	for i in 2:
		var m := UiTheme.tex_rect("cross", Vector2(34, 34))
		m.modulate.a = 0.0
		main.add_child(m)
		_marks.append(m)
	main.add_legend("UI_LEGEND_SELECT")


func _move_marks(b: Button) -> void:
	var f := b.get_theme_font("font")
	var w := f.get_string_size(tr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var c := b.global_position + b.size * 0.5 - main.global_position
	var y := c.y - 17
	if _mark_tw:
		_mark_tw.kill()
	_mark_tw = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var xs := [c.x - w * 0.5 - 62, c.x + w * 0.5 + 28]
	for i in 2:
		var m := _marks[i]
		if m.modulate.a < 0.05:
			m.position = Vector2(xs[i], y)
		_mark_tw.tween_property(m, "position", Vector2(xs[i], y), 0.18)
		_mark_tw.tween_property(m, "modulate:a", 1.0, 0.2)


func _open_sub(which: String) -> void:
	main.remember_focus()
	var tw := create_tween()
	tw.tween_property(main, "modulate:a", 0.0, 0.15)
	match which:
		"new": slots.open_for(true)
		"continue": slots.open_for(false)
		"options": options.open()
		"controls": controls.open()


func _sub_closed() -> void:
	if main.is_open:
		var tw := create_tween()
		tw.tween_property(main, "modulate:a", 1.0, 0.2)
		(_buttons["continue"] as Button).disabled = not UiBridge.any_save()


func _on_slot(slot: int, is_new: bool) -> void:
	if is_new:
		new_game.emit(slot)
	else:
		continue_game.emit(slot)


func _quit() -> void:
	if quit_requested.get_connections().is_empty():
		get_tree().quit()
	else:
		quit_requested.emit()
