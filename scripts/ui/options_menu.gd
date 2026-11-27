class_name OptionsMenu
extends UiPage
## Options page (graphics, sound, game). Every change is applied and saved at once through Settings.

var _rows: Array = []
var _sliders := {}
var _selectors := {}


func _init() -> void:
	super()
	add_backdrop(0.5)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "WoodPanel"
	panel.custom_minimum_size = Vector2(1480, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(heading("UI_OPTIONS", true, 560))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 64)
	v.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for c in [left, right]:
		c.add_theme_constant_override("separation", 4)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(c)

	_section(left, "UI_SEC_GRAPHICS")
	_selector_row(left, "UI_OPT_QUALITY", "quality", PackedStringArray(Settings.QUALITY_KEYS))
	_selector_row(left, "UI_OPT_FULLSCREEN", "fullscreen", PackedStringArray(["UI_OFF", "UI_ON"]))
	_selector_row(left, "UI_OPT_VSYNC", "vsync", PackedStringArray(["UI_OFF", "UI_ON"]))
	_section(left, "UI_SEC_GAME")
	_selector_row(left, "UI_OPT_VIBRATION", "vibration", PackedStringArray(["UI_OFF", "UI_ON"]))
	_selector_row(left, "UI_OPT_TEXT_SPEED", "text_speed", PackedStringArray(Settings.TEXT_SPEED_KEYS))
	_selector_row(left, "UI_OPT_LANGUAGE", "language", PackedStringArray(Settings.LANGUAGE_KEYS), "UI_OPT_LANGUAGE_NOTE")

	_section(right, "UI_SEC_AUDIO")
	_slider_row(right, "UI_OPT_VOL_MASTER", "vol_master")
	_slider_row(right, "UI_OPT_VOL_MUSIC", "vol_music")
	_slider_row(right, "UI_OPT_VOL_SFX", "vol_sfx")
	_slider_row(right, "UI_OPT_VOL_AMBIENT", "vol_ambient")
	var note := UiTheme.label("UI_OPT_AUDIO_NOTE", "InkSoft")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(560, 0)
	right.add_child(_spacer(18))
	right.add_child(note)
	var seal := UiTheme.tex_rect("seal", Vector2(150, 150))
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seal.modulate = Color(1, 1, 1, 0.92)
	right.add_child(_spacer(10))
	right.add_child(seal)

	v.add_child(_spacer(6))
	var back := Button.new()
	back.text = "UI_BACK"
	back.custom_minimum_size = Vector2(300, 66)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	v.add_child(back)
	add_legend("UI_LEGEND_OPTIONS")
	default_focus = _rows[0]["control"]


func _spacer(h: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size.y = h
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _section(parent: Control, key: String) -> void:
	if parent.get_child_count() > 0:
		parent.add_child(_spacer(14))
	var l := UiTheme.label(key, "InkCaption")
	l.add_theme_font_size_override("font_size", 24)
	parent.add_child(l)
	var line := ColorRect.new()
	line.color = Color(UiTheme.GOLD_DK, 0.55)
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	parent.add_child(_spacer(4))


func _row(parent: Control, key: String, note := "") -> Array:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiTheme.empty([14, 2, 10, 2]))
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(row)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	row.add_child(h)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", -6)
	h.add_child(lv)
	var l := UiTheme.label(key, "InkLabel")
	lv.add_child(l)
	if note != "":
		var n := UiTheme.label(note, "InkSoft")
		n.add_theme_font_size_override("font_size", 20)
		lv.add_child(n)
	return [row, h, l]


func _hook_row(row: PanelContainer, ctl: Control, label: Label) -> void:
	var hl := UiTheme.sb("plaque_ink", [120, 10, 120, 10], [14, 2, 10, 2])
	ctl.focus_entered.connect(func() -> void:
		row.add_theme_stylebox_override("panel", hl)
		label.add_theme_color_override("font_color", UiTheme.CRIMSON))
	ctl.focus_exited.connect(func() -> void:
		row.add_theme_stylebox_override("panel", UiTheme.empty([14, 2, 10, 2]))
		label.remove_theme_color_override("font_color"))
	row.mouse_entered.connect(func() -> void:
		if ctl.is_visible_in_tree():
			ctl.grab_focus())
	_rows.append({"row": row, "control": ctl})


func _selector_row(parent: Control, key: String, setting: String, items: PackedStringArray, note := "") -> void:
	var r := _row(parent, key, note)
	var sel := UiSelector.new(items, 0)
	sel.custom_minimum_size = Vector2(340, 56)
	r[1].add_child(sel)
	sel.value_changed.connect(func(i: int) -> void: _apply(setting, i))
	_selectors[setting] = sel
	_hook_row(r[0], sel, r[2])


func _slider_row(parent: Control, key: String, setting: String) -> void:
	var r := _row(parent, key)
	var s := HSlider.new()
	s.min_value = 0; s.max_value = 100; s.step = 5
	s.custom_minimum_size = Vector2(270, 56)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r[1].add_child(s)
	var pct := UiTheme.label("100 %", "InkLabel", HORIZONTAL_ALIGNMENT_RIGHT)
	pct.custom_minimum_size = Vector2(76, 0)
	pct.add_theme_font_override("font", UiTheme.font_spaced("head", 1))
	pct.add_theme_font_size_override("font_size", 24)
	r[1].add_child(pct)
	s.value_changed.connect(func(val: float) -> void:
		pct.text = "%d %%" % int(val)
		_apply(setting, val / 100.0))
	_sliders[setting] = [s, pct]
	_hook_row(r[0], s, r[2])


func _apply(setting: String, v: Variant) -> void:
	if _syncing:
		return
	match setting:
		"fullscreen", "vsync", "vibration":
			Settings.set_value(setting, int(v) == 1)
		"language":
			Settings.set_value(setting, Settings.LANGUAGES[int(v)])
		_:
			Settings.set_value(setting, v)


var _syncing := false


func _on_open() -> void:
	Settings.ensure_loaded()
	_syncing = true
	(_selectors["quality"] as UiSelector).index = Settings.quality
	(_selectors["fullscreen"] as UiSelector).index = 1 if Settings.fullscreen else 0
	(_selectors["vsync"] as UiSelector).index = 1 if Settings.vsync else 0
	(_selectors["vibration"] as UiSelector).index = 1 if Settings.vibration else 0
	(_selectors["text_speed"] as UiSelector).index = Settings.text_speed
	var lang := _selectors["language"] as UiSelector
	lang.index = maxi(0, Settings.LANGUAGES.find(Settings.language))
	var dis: Array[int] = []
	if not Settings.english_available():
		dis.append(1)
	lang.disabled_items = dis
	for k in _sliders:
		var s: HSlider = _sliders[k][0]
		s.value = float(Settings.get_value(k)) * 100.0
		(_sliders[k][1] as Label).text = "%d %%" % int(s.value)
	_syncing = false
