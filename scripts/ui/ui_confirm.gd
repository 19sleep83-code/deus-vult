class_name UiConfirm
extends UiPage
## Modal yes/no question on a framed parchment with a wax seal. `var ok := await confirm.ask("UI_...")`.

signal answered(yes: bool)

var _title: Label
var _body: Label
var _yes: Button
var _no: Button


func _init() -> void:
	super()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "WoodPanel"
	panel.custom_minimum_size = Vector2(820, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	var hd := heading("", true, 440)
	_title = hd.get_node("Title")
	v.add_child(hd)
	_body = UiTheme.label("", "InkLabel", HORIZONTAL_ALIGNMENT_CENTER)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(640, 0)
	v.add_child(_body)
	var sp := Control.new()
	sp.custom_minimum_size.y = 6
	v.add_child(sp)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 40)
	v.add_child(hb)
	_yes = Button.new()
	_no = Button.new()
	for b in [_yes, _no]:
		b.custom_minimum_size = Vector2(240, 68)
		hb.add_child(b)
	_yes.pressed.connect(_answer.bind(true))
	_no.pressed.connect(_answer.bind(false))
	# keep the focus inside the dialog
	_yes.focus_neighbor_right = _yes.get_path_to(_no); _yes.focus_neighbor_left = _yes.get_path_to(_no)
	_no.focus_neighbor_left = _no.get_path_to(_yes); _no.focus_neighbor_right = _no.get_path_to(_yes)
	for b in [_yes, _no]:
		b.focus_neighbor_top = b.get_path_to(b); b.focus_neighbor_bottom = b.get_path_to(b)
		b.focus_next = b.get_path_to(_no if b == _yes else _yes)
		b.focus_previous = b.focus_next
	# a wax seal pressed onto the lower right corner of the sheet
	UiTheme.seal_on(panel, 118, Vector2(1, 1), Vector2(26, 30), 0.18)


## Shows the question and returns true for "yes". Keys are translated.
func ask(text: String, title := "UI_CONFIRM_TITLE", yes := "UI_YES", no := "UI_NO", default_no := true) -> bool:
	_title.text = title
	_body.text = text
	_yes.text = yes
	_no.text = no
	default_focus = _no if default_no else _yes
	open()
	var r: bool = await answered
	return r


func _answer(v: bool) -> void:
	if not is_open:
		return
	close()
	answered.emit(v)


func _on_back() -> void:
	_answer(false)
