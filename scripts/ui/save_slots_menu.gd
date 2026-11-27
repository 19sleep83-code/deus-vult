class_name SaveSlotsMenu
extends UiPage
## Three save slots as sealed parchment cards. Data from SaveSystem.summary(slot) via UiBridge
## (falls back to SaveSystemStub). New game asks before overwriting; Entf / Y deletes after a confirmation.

signal slot_chosen(slot: int, is_new: bool)

var new_game := true
var _title: Label
var _sub: Label
var _cards: HBoxContainer
var _confirm: UiConfirm


func _init() -> void:
	super()
	add_backdrop(0.45)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var hd := heading("", false, 620)
	_title = hd.get_node("Title")
	_title.add_theme_font_size_override("font_size", 56)
	v.add_child(hd)
	_sub = UiTheme.label("UI_SLOTS_SUB", "Small", HORIZONTAL_ALIGNMENT_CENTER)
	_sub.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	v.add_child(_sub)
	var sp := Control.new(); sp.custom_minimum_size.y = 40
	v.add_child(sp)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 56)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_cards)
	var sp2 := Control.new(); sp2.custom_minimum_size.y = 60
	v.add_child(sp2)
	add_legend("UI_LEGEND_SLOTS")
	_confirm = UiConfirm.new()
	add_child(_confirm)


## Opens the page for a new game (true) or to continue (false).
func open_for(is_new: bool) -> void:
	new_game = is_new
	open()


func _on_open() -> void:
	_title.text = "UI_NEW_GAME" if new_game else "UI_CONTINUE"
	_sub.text = "UI_SLOTS_SUB_NEW" if new_game else "UI_SLOTS_SUB_CONTINUE"
	_rebuild()


func _rebuild(focus_slot := -1) -> void:
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	var first: Control = null
	for i in range(UiBridge.FIRST_SLOT, UiBridge.FIRST_SLOT + UiBridge.SLOT_COUNT):
		var d := UiBridge.save_summary(i)
		var card := _card(i, d)
		_cards.add_child(card)
		if not card.disabled and (focus_slot == i or first == null):
			first = card
	default_focus = first
	UiTheme.hover_focus(_cards)
	if is_open and first:
		first.grab_focus.call_deferred()


func _card(i: int, d: Dictionary) -> Button:
	var b := Button.new()
	b.theme_type_variation = "SlotCard"
	b.custom_minimum_size = Vector2(450, 600)
	b.set_meta("slot", i)
	b.set_meta("empty", d.is_empty())
	b.pivot_offset = Vector2(225, 300)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 44; v.offset_right = -44; v.offset_top = 40; v.offset_bottom = -34
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var cap := UiTheme.label(tr("UI_SLOT_N").format({"n": UiTheme.roman(i)}), "InkCaption", HORIZONTAL_ALIGNMENT_CENTER)
	cap.add_theme_font_size_override("font_size", 24)
	v.add_child(cap)
	var div := UiDivider.new(300)
	div.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(div)
	if d.is_empty():
		v.add_child(_grow())
		var e := UiTheme.label("UI_SLOT_EMPTY", "InkHeading", HORIZONTAL_ALIGNMENT_CENTER)
		e.add_theme_font_size_override("font_size", 32)
		e.add_theme_color_override("font_color", UiTheme.INK_SOFT)
		v.add_child(e)
		var hint := UiTheme.label("UI_SLOT_EMPTY_HINT" if new_game else "UI_SLOT_EMPTY_NONE", "InkSoft", HORIZONTAL_ALIGNMENT_CENTER)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(hint)
		v.add_child(_grow())
		var seal := UiTheme.tex_rect("seal", Vector2(128, 128))
		seal.modulate = Color(0.62, 0.45, 0.32, 0.2)
		seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(seal)
		if not new_game:
			b.disabled = true
			b.focus_mode = Control.FOCUS_NONE
			b.modulate = Color(1, 1, 1, 0.55)
	else:
		v.add_child(_gap(14))
		var place := UiTheme.label(String(d.get("place", "")), "InkHeading", HORIZONTAL_ALIGNMENT_CENTER)
		place.add_theme_font_size_override("font_size", 44)
		place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(place)
		var ch := UiTheme.label(tr("UI_CHAPTER").format({"n": UiTheme.roman(maxi(1, int(d.get("chapter", 1))))}), "InkSoft", HORIZONTAL_ALIGNMENT_CENTER)
		ch.add_theme_font_size_override("font_size", 27)
		v.add_child(ch)
		v.add_child(_gap(16))
		var hearts := GridContainer.new()
		hearts.columns = 10
		hearts.add_theme_constant_override("h_separation", 1)
		hearts.add_theme_constant_override("v_separation", 0)
		hearts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hp := int(d.get("hp", 12)); var mx := maxi(4, int(d.get("max_hp", 12)))
		for k in ceili(mx / 4.0):
			hearts.add_child(UiTheme.tex_rect("heart_%d" % clampi(hp - k * 4, 0, 4), Vector2(34, 32), TextureRect.STRETCH_SCALE))
		v.add_child(hearts)
		v.add_child(_gap(18))
		v.add_child(_info("UI_SLOT_PLAYTIME", _playtime(float(d.get("playtime", 0.0)))))
		v.add_child(_info("UI_SLOT_SAVED", _date(int(d.get("saved_at", 0)))))
		v.add_child(_grow())
		var seal := UiTheme.tex_rect("seal", Vector2(132, 132))
		seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		seal.rotation = -0.22 + 0.1 * i
		seal.pivot_offset = Vector2(66, 66)
		v.add_child(seal)
	b.pressed.connect(_on_card.bind(b))
	b.focus_entered.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.03, 1.03), 0.15).set_trans(Tween.TRANS_SINE))
	b.focus_exited.connect(func() -> void:
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_SINE))
	return b


func _gap(h: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size.y = h
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _grow() -> Control:
	var s := _gap(0)
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s


func _info(key: String, value: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := UiTheme.label(key, "InkSoft")
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(k)
	var val := UiTheme.label(value, "InkLabel", HORIZONTAL_ALIGNMENT_RIGHT)
	val.add_theme_font_size_override("font_size", 26)
	h.add_child(val)
	return h


static func _playtime(s: float) -> String:
	var m := int(s / 60.0)
	var h := m / 60
	m = m % 60
	if h > 0:
		return TranslationServer.translate("UI_PLAYTIME_HM").format({"h": h, "m": "%02d" % m})
	return TranslationServer.translate("UI_PLAYTIME_M").format({"m": m})


static func _date(unix: int) -> String:
	if unix <= 0:
		return "–"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%02d.%02d.%04d  %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]


func _on_card(b: Button) -> void:
	var i: int = b.get_meta("slot")
	var empty: bool = b.get_meta("empty")
	if new_game:
		if not empty:
			var ok := await _confirm.ask(tr("UI_OVERWRITE_Q").format({"n": UiTheme.roman(i)}), "UI_OVERWRITE_TITLE", "UI_OVERWRITE", "UI_CANCEL")
			if not ok:
				return
		slot_chosen.emit(i, true)
	elif not empty:
		slot_chosen.emit(i, false)


func _unhandled_input(e: InputEvent) -> void:
	if is_top():
		var del: bool = (e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_DELETE) \
				or (e is InputEventJoypadButton and e.pressed and (e as InputEventJoypadButton).button_index == JOY_BUTTON_Y)
		if del:
			get_viewport().set_input_as_handled()
			_delete_focused()
			return
	super(e)


func _delete_focused() -> void:
	var fo := get_viewport().gui_get_focus_owner()
	if fo == null or not fo.has_meta("slot") or fo.get_meta("empty"):
		return
	var i: int = fo.get_meta("slot")
	var ok := await _confirm.ask(tr("UI_DELETE_Q").format({"n": UiTheme.roman(i)}), "UI_DELETE_TITLE", "UI_DELETE", "UI_CANCEL")
	if ok:
		UiBridge.save_delete(i)
		_rebuild(i)
