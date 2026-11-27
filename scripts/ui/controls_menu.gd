class_name ControlsMenu
extends UiPage
## Controls overview: keyboard / mouse and controller side by side, drawn with the procedural prompt icons.

const ROWS := [
	["UI_CTL_MOVE", "", "move"],
	["UI_CTL_AIM", "UI_CTL_AIM_NOTE", "aim"],
	["UI_CTL_ATTACK", "UI_CTL_ATTACK_NOTE", "attack"],
	["UI_CTL_SHIELD", "UI_CTL_SHIELD_NOTE", "block"],
	["UI_CTL_USE", "", "use"],
	["UI_CTL_SWITCH", "", "switch"],
	["UI_CTL_INVENTORY", "", "inventory"],
	["UI_CTL_PAUSE", "", "pause"],
	["UI_CTL_BACK", "", "back"],
]

var _back: Button


func _init() -> void:
	super()
	add_backdrop(0.5)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "WoodPanel"
	panel.add_theme_stylebox_override("panel", UiTheme.panel_wood([72, 50, 72, 48]))
	panel.custom_minimum_size = Vector2(1500, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	panel.add_child(v)
	v.add_child(heading("UI_CONTROLS", true, 560))
	var sp := Control.new(); sp.custom_minimum_size.y = 10
	v.add_child(sp)

	var head := _make_row()
	v.add_child(head[0])
	head[1].add_child(_cap("UI_CTL_ACTION", HORIZONTAL_ALIGNMENT_LEFT))
	head[2].add_child(_cap("UI_CTL_KEYBOARD", HORIZONTAL_ALIGNMENT_CENTER))
	head[3].add_child(_cap("UI_CTL_PAD", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_rule(0.55))

	for i in ROWS.size():
		var r: Array = ROWS[i]
		var row := _make_row(i % 2 == 0)
		v.add_child(row[0])
		var lv := VBoxContainer.new()
		lv.add_theme_constant_override("separation", -4)
		lv.alignment = BoxContainer.ALIGNMENT_CENTER
		row[1].add_child(lv)
		var name_l := UiTheme.label(r[0], "InkLabel")
		name_l.add_theme_font_override("font", UiTheme.font_spaced("head", 1))
		name_l.add_theme_font_size_override("font_size", 26)
		lv.add_child(name_l)
		if r[1] != "":
			var n := UiTheme.label(r[1], "InkSoft")
			n.add_theme_font_size_override("font_size", 22)
			lv.add_child(n)
		for dev in [0, 1]:
			var p := UiPrompt.new()
			p.device = dev
			p.icon_height = 46
			p.action = r[2]
			p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row[2 + dev].add_child(p)

	v.add_child(_rule(0.55))
	var sp2 := Control.new(); sp2.custom_minimum_size.y = 18
	v.add_child(sp2)
	_back = Button.new()
	_back.text = "UI_BACK"
	_back.custom_minimum_size = Vector2(300, 66)
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back.pressed.connect(close)
	v.add_child(_back)
	add_legend("UI_LEGEND_BACK")
	default_focus = _back


func _cap(key: String, align: HorizontalAlignment) -> Label:
	var l := UiTheme.label(key, "InkCaption", align)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 22)
	return l


func _rule(a: float) -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(UiTheme.GOLD_DK, a)
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## [panel, action cell, keyboard cell, pad cell]
func _make_row(shaded := false) -> Array:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.45, 0.28, 0.1, 0.09 if shaded else 0.0)
	st.content_margin_left = 18; st.content_margin_right = 18
	st.content_margin_top = 7; st.content_margin_bottom = 7
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var cells: Array = [p]
	for w in [640, 380, 380]:
		var c := HBoxContainer.new()
		c.custom_minimum_size = Vector2(w, 54)
		c.alignment = BoxContainer.ALIGNMENT_BEGIN if w == 640 else BoxContainer.ALIGNMENT_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(c)
		cells.append(c)
	return cells
