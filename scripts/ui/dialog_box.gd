class_name DialogBox
extends Control
## Conversation box: framed parchment at the bottom, gilded portrait frame (for a rendered character bust),
## crimson name ribbon, typewriter text, blinking continue prompt and optional choices.
##   await dialog.say(portrait, "Ser Halvard", "DLG_KEY_OR_TEXT")
##   var i := await dialog.choose(portrait, "Bruder Anselm", "Was tun wir?", ["Kämpfen", "Fliehen"])
## While `active`, the game should ignore its own use/attack input.

signal blip          ## one per revealed character (hook text sounds here)
signal started       ## a conversation opened
signal finished      ## the box closed again

const PANEL_W := 1500.0
const PANEL_H := 270.0
const PORTRAIT := Vector2(280, 330)

var active := false
## Vertical offset of the box (used for the open / close slide).
var slide := 0.0:
	set(v):
		slide = v
		if _root:
			_root.offset_top = -PANEL_H - 36 + v
			_root.offset_bottom = -36 + v

var _panel: PanelContainer
var _portrait_box: Control
var _portrait: TextureRect
var _name_plate: NinePatchRect
var _name: Label
var _text: RichTextLabel
var _cont: UiPrompt
var _choices_panel: PanelContainer
var _choices: VBoxContainer
var _root: Control

var _typing := false
var _waiting := false
var _shown := 0.0
var _total := 0
var _delay := 0.0
var _parsed := ""
var _blip_t := 0.0
var _seq := 0
var _anim: Tween
var _choice_mode := false

signal _advance
signal _typed
signal _picked(index: int)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.anchor_left = 0.5; _root.anchor_right = 0.5; _root.anchor_top = 1.0; _root.anchor_bottom = 1.0
	_root.offset_left = -PANEL_W * 0.5; _root.offset_right = PANEL_W * 0.5
	_root.offset_top = -PANEL_H - 36; _root.offset_bottom = -36
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.theme_type_variation = "WoodPanel"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_theme_stylebox_override("panel", UiTheme.panel_wood([350, 58, 70, 52]))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_panel_input)
	_root.add_child(_panel)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.fit_content = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text.add_theme_font_size_override("normal_font_size", 31)
	_text.add_theme_font_size_override("bold_font_size", 31)
	_text.add_theme_font_size_override("italics_font_size", 31)
	_panel.add_child(_text)

	# portrait in a gilded frame, standing up out of the panel
	_portrait_box = Control.new()
	_portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_box.position = Vector2(36, PANEL_H - 28 - PORTRAIT.y)
	_portrait_box.size = PORTRAIT
	_root.add_child(_portrait_box)
	var shadow := UiTheme.tex_rect("smudge", PORTRAIT + Vector2(120, 80), TextureRect.STRETCH_SCALE)
	shadow.position = Vector2(-60, -10)
	shadow.modulate.a = 0.8
	_portrait_box.add_child(shadow)
	var back := TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.38)
	g.fill_to = Vector2(1.05, 1.0)
	var gr := Gradient.new()
	gr.set_color(0, Color("6a4a2c"))
	gr.set_color(1, Color("120b07"))
	g.gradient = gr
	back.texture = g
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.position = Vector2(24, 24)
	back.size = PORTRAIT - Vector2(48, 48)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_box.add_child(back)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.position = back.position
	_portrait.size = back.size
	_portrait.clip_contents = true
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_box.add_child(_portrait)
	var frame := UiTheme.nine("portrait_frame", [48, 48, 48, 48], PORTRAIT)
	frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	_portrait_box.add_child(frame)

	# crimson name ribbon over the top edge
	_name_plate = UiTheme.nine("ribbon", [72, 22, 72, 22])
	_name_plate.position = Vector2(330, -44)
	_name_plate.size = Vector2(380, 92)
	_root.add_child(_name_plate)
	_name = UiTheme.label("", "Counter", HORIZONTAL_ALIGNMENT_CENTER)
	_name.add_theme_font_override("font", UiTheme.font_spaced("head", 2))
	_name.add_theme_font_size_override("font_size", 30)
	_name.add_theme_color_override("font_color", UiTheme.GOLD_HI)
	_name.add_theme_color_override("font_outline_color", Color("3a0806"))
	_name.add_theme_constant_override("outline_size", 6)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name.offset_bottom = -6
	_name_plate.add_child(_name)

	# continue prompt
	_cont = UiPrompt.new()
	_cont.action = "use"
	_cont.icon_height = 36
	_cont.position = Vector2(PANEL_W - 92, PANEL_H - 74)
	_root.add_child(_cont)

	# choices: a parchment sheet to the right, above the box
	_choices_panel = PanelContainer.new()
	_choices_panel.theme_type_variation = "ParchPanel"
	_choices_panel.add_theme_stylebox_override("panel", UiTheme.panel_parch([34, 30, 40, 30]))
	_choices_panel.visible = false
	_root.add_child(_choices_panel)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 2)
	_choices_panel.add_child(_choices)


# --- public API ------------------------------------------------------------------------------------

## Shows one line of dialog and returns once the player confirmed it.
func say(portrait: Texture2D, speaker: String, text: String) -> void:
	var my := _begin(portrait, speaker, text)
	await _advance
	_end(my)


## Shows a question with 2-4 answers; returns the index of the chosen answer.
func choose(portrait: Texture2D, speaker: String, text: String, options: PackedStringArray) -> int:
	var my := _begin(portrait, speaker, text)
	if _typing:
		await _typed
	_show_choices(options)
	var i: int = await _picked
	_choices_panel.visible = false
	_choice_mode = false
	_end(my)
	return i


## Closes the box immediately (cutscene skip etc.).
func close_now() -> void:
	_seq += 1
	_typing = false
	_waiting = false
	if active:
		active = false
		finished.emit()
	visible = false


# --- internals -----------------------------------------------------------------------------------

func _begin(portrait: Texture2D, speaker: String, text: String) -> int:
	_seq += 1
	var was_active := active and visible
	active = true
	visible = true
	_choices_panel.visible = false
	_choice_mode = false
	_portrait.texture = portrait
	_portrait_box.visible = portrait != null
	var left := 350 if portrait else 70
	_panel.add_theme_stylebox_override("panel", UiTheme.panel_wood([left, 58, 70, 52]))
	_name_plate.visible = speaker != ""
	_name.text = speaker
	var f := UiTheme.font_spaced("head", 2)
	var w := f.get_string_size(tr(speaker), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_name_plate.size = Vector2(maxf(300.0, w + 170.0), 92)
	_name_plate.position.x = (left - 20) if portrait else 60
	_text.text = tr(text)
	_parsed = _text.get_parsed_text()
	_total = _text.get_total_character_count()
	_shown = 0.0
	_delay = 0.0
	_text.visible_characters = 0
	_typing = true
	_waiting = false
	_cont.visible = false
	if Settings.text_cps() > 5000.0:
		_finish_typing()
	if not was_active:
		started.emit()
		if _anim:
			_anim.kill()
		_root.modulate.a = 0.0
		slide = 30.0
		_anim = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_anim.tween_property(_root, "modulate:a", 1.0, 0.22)
		_anim.tween_property(self, "slide", 0.0, 0.28)
	return _seq


func _end(my: int) -> void:
	_waiting = false
	_cont.visible = false
	# close unless another line follows right away
	await get_tree().process_frame
	await get_tree().process_frame
	if my != _seq or not active:
		return
	active = false
	finished.emit()
	if _anim:
		_anim.kill()
	_anim = create_tween().set_parallel()
	_anim.tween_property(_root, "modulate:a", 0.0, 0.18)
	_anim.tween_property(self, "slide", 24.0, 0.18)
	_anim.chain().tween_callback(func() -> void:
		if not active:
			visible = false)


func _process(dt: float) -> void:
	if not visible:
		return
	if _typing:
		if _delay > 0.0:
			_delay -= dt
		else:
			var before := int(_shown)
			_shown += dt * Settings.text_cps()
			var now := mini(int(_shown), _total)
			for i in range(before, now):
				var ch := _parsed[i] if i < _parsed.length() else ""
				if ch.strip_edges() != "":
					blip.emit()
					if _blip_t >= 1.0:
						_blip_t = 0.0
						UiBridge.sfx("text_blip")
				if ch in [".", "!", "?", "…"]:
					_delay = 0.28; _shown = i + 1; now = i + 1
					break
				if ch in [",", ";", ":", "–"]:
					_delay = 0.12; _shown = i + 1; now = i + 1
					break
			_text.visible_characters = now
			if now >= _total:
				_finish_typing()
		_blip_t = minf(_blip_t + dt * 20.0, 1.0)
	if _cont.visible:
		_cont.modulate.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.006)
		_cont.position = Vector2(PANEL_W - 70 - _cont.size.x, PANEL_H - 76 + sin(Time.get_ticks_msec() * 0.006) * 2.0)


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	_waiting = true
	_cont.visible = not _choice_mode
	_typed.emit()


func _show_choices(options: PackedStringArray) -> void:
	_choice_mode = true
	_cont.visible = false
	for c in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
	var first: Button = null
	for i in options.size():
		var b := Button.new()
		b.theme_type_variation = "ChoiceButton"
		b.text = options[i]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(520, 54)
		b.icon = UiTheme.tex("cross")
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0))
		b.add_theme_color_override("icon_focus_color", Color(1, 1, 1, 1))
		b.add_theme_color_override("icon_hover_color", Color(1, 1, 1, 1))
		b.add_theme_color_override("icon_pressed_color", Color(1, 1, 1, 1))
		b.add_theme_stylebox_override("normal", UiTheme.empty([20, 8, 24, 10]))
		for st in ["hover", "focus", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, UiTheme.sb("plaque_ink", [120, 10, 120, 10], [20, 8, 24, 10]))
		b.pressed.connect(_pick.bind(i))
		_choices.add_child(b)
		if first == null:
			first = b
	UiTheme.hover_focus(_choices)
	_choices_panel.visible = true
	_choices_panel.reset_size()
	await get_tree().process_frame
	_choices_panel.reset_size()
	_choices_panel.position = Vector2(PANEL_W - _choices_panel.size.x - 40, -_choices_panel.size.y + 16)
	_choices_panel.modulate.a = 0.0
	create_tween().tween_property(_choices_panel, "modulate:a", 1.0, 0.15)
	if first:
		first.grab_focus()


func _pick(i: int) -> void:
	if _choice_mode:
		_picked.emit(i)


func _confirm() -> void:
	if _typing:
		_finish_typing()
	elif _waiting and not _choice_mode:
		_waiting = false
		_advance.emit()


func _panel_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_confirm()
		accept_event()


func _unhandled_input(e: InputEvent) -> void:
	if not active or not visible or PauseMenu.is_open:
		return
	if e.is_action_pressed("use") or e.is_action_pressed("ui_accept") \
			or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		if _choice_mode and not _typing:
			return
		get_viewport().set_input_as_handled()
		_confirm()
