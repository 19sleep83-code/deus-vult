class_name PauseMenu
extends CanvasLayer
## Pause menu: pauses the tree while open (this layer keeps processing). Opens itself on the `pause` action
## (Esc / Menu) when auto_toggle is on; `back` or `pause` resumes. Sub pages: inventory & quests
## (placeholder), options, controls; "back to title" asks first.

signal opened
signal resumed
signal quit_to_title
signal inventory_opened

## True while any PauseMenu is open (the dialog box ignores input meanwhile).
static var is_open := false

@export var auto_toggle := true

var main: UiPage
var inventory: UiPage
var options: OptionsMenu
var controls: ControlsMenu
var confirm: UiConfirm
var _place: Label
var _was_paused := false
var _first: Button


class _Main:
	extends UiPage
	var owner_menu: PauseMenu
	func _on_back() -> void:
		owner_menu.resume()


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.ensure_loaded()
	UiTheme.ensure_translations()
	main = _Main.new()
	(main as _Main).owner_menu = self
	add_child(main)
	_build_main()
	inventory = _build_inventory()
	add_child(inventory)
	options = OptionsMenu.new()
	add_child(options)
	controls = ControlsMenu.new()
	add_child(controls)
	confirm = UiConfirm.new()
	add_child(confirm)
	for p in [inventory, options, controls]:
		p.closed.connect(_sub_closed)


func _build_main() -> void:
	main.add_backdrop(0.55, 3.0)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.add_child(cc)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "WoodPanel"
	panel.add_theme_stylebox_override("panel", UiTheme.panel_wood([76, 56, 76, 64]))
	panel.custom_minimum_size = Vector2(640, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var hd := UiPage.heading("UI_PAUSE", true, 420)
	(hd.get_node("Title") as Label).add_theme_font_size_override("font_size", 48)
	v.add_child(hd)
	_place = UiTheme.label("", "InkSoft", HORIZONTAL_ALIGNMENT_CENTER)
	_place.add_theme_font_size_override("font_size", 25)
	_place.visible = false
	v.add_child(_place)
	var sp := Control.new(); sp.custom_minimum_size.y = 6
	v.add_child(sp)
	var entries := [
		["UI_RESUME", resume],
		["UI_INVENTORY_QUESTS", _open_sub.bind("inventory")],
		["UI_OPTIONS", _open_sub.bind("options")],
		["UI_CONTROLS", _open_sub.bind("controls")],
		["UI_TO_TITLE", _ask_title],
	]
	for e in entries:
		var b := Button.new()
		b.text = e[0]
		b.custom_minimum_size = Vector2(460, 68)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(e[1])
		v.add_child(b)
		if _first == null:
			_first = b
	var sp2 := Control.new(); sp2.custom_minimum_size.y = 12
	v.add_child(sp2)
	UiTheme.seal_on(panel, 118, Vector2(0.5, 1), Vector2(0, 44), 0.1)
	main.add_legend("UI_LEGEND_MENU")
	main.default_focus = _first


func _build_inventory() -> UiPage:
	var p := UiPage.new()
	p.add_backdrop(0.55, 3.0)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(cc)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "WoodPanel"
	panel.custom_minimum_size = Vector2(1400, 720)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UiPage.heading("UI_INVENTORY_QUESTS", true, 560))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 70)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)
	left.add_child(UiTheme.label("UI_EQUIPMENT", "InkCaption"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	left.add_child(grid)
	for i in 12:
		grid.add_child(UiTheme.tex_rect("slot", Vector2(118, 118), TextureRect.STRETCH_SCALE))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	cols.add_child(right)
	right.add_child(UiTheme.label("UI_QUESTS", "InkCaption"))
	var q := UiTheme.label("UI_QUESTS_EMPTY", "InkSoft")
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(q)
	var back := Button.new()
	back.text = "UI_BACK"
	back.custom_minimum_size = Vector2(300, 66)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(p.close)
	v.add_child(back)
	p.add_legend("UI_LEGEND_BACK")
	p.default_focus = back
	return p


## Optional caption under the heading, e.g. "Hohenwacht · Kapitel I".
func set_location(text: String) -> void:
	_place.text = text
	_place.visible = text != ""


func open() -> void:
	if is_open:
		return
	is_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	main.open()
	opened.emit()


func resume() -> void:
	if not is_open:
		return
	for p in [inventory, options, controls, confirm]:
		p.dismiss()
	main.close()
	is_open = false
	get_tree().paused = _was_paused
	resumed.emit()


func _open_sub(which: String) -> void:
	main.remember_focus()
	var tw := main.create_tween()
	tw.tween_property(main, "modulate:a", 0.0, 0.12)
	match which:
		"inventory":
			inventory.open()
			inventory_opened.emit()
		"options":
			options.open()
		"controls":
			controls.open()


func _sub_closed() -> void:
	if is_open:
		var tw := main.create_tween()
		tw.tween_property(main, "modulate:a", 1.0, 0.15)


func _ask_title() -> void:
	main.remember_focus()
	var ok := await confirm.ask("UI_TO_TITLE_Q", "UI_TO_TITLE", "UI_YES", "UI_NO")
	if ok:
		resume()
		quit_to_title.emit()


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_action_pressed("pause"):
		return
	if not is_open:
		if auto_toggle and not get_tree().paused:
			get_viewport().set_input_as_handled()
			open()
	elif main.is_top():
		get_viewport().set_input_as_handled()
		resume()


func _exit_tree() -> void:
	if is_open:
		is_open = false
		get_tree().paused = _was_paused
