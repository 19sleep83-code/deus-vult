class_name UiPage
extends Control
## Base of full-screen menu pages: open/close with a short fade, a stack so only the top page reacts to
## `back` (Esc / B), focus restore for keyboard and pad, and mouse hover that moves the focus.

signal closed

static var _stack: Array[UiPage] = []

var default_focus: Control
var is_open := false
var _tween: Tween


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = UiTheme.theme()


func _exit_tree() -> void:
	_stack.erase(self)


func open() -> void:
	if is_open:
		return
	is_open = true
	_stack.erase(self)
	_stack.append(self)
	_on_open()
	UiTheme.hover_focus(self)
	show()
	modulate.a = 0.0
	_fade(1.0, 0.18)
	_focus_default.call_deferred()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_stack.erase(self)
	_fade(0.0, 0.14, true)
	_on_close()
	closed.emit()
	# hand the focus back to the page below
	if not _stack.is_empty():
		_stack.back()._focus_default.call_deferred(true)


## Closes immediately (no fade, no signal) - e.g. when the whole menu is torn down.
func dismiss() -> void:
	is_open = false
	_stack.erase(self)
	if _tween:
		_tween.kill()
	hide()


func is_top() -> bool:
	return is_open and not _stack.is_empty() and _stack.back() == self


func _fade(to: float, t: float, hide_after := false) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, t)
	if hide_after:
		_tween.tween_callback(hide)


var _remembered: Control


func _focus_default(restore := false) -> void:
	if not is_open:
		return
	var f: Control = _remembered if (restore and is_instance_valid(_remembered) and _remembered.is_visible_in_tree()) else default_focus
	if f and f.is_visible_in_tree():
		f.grab_focus()


func _unhandled_input(e: InputEvent) -> void:
	if not is_top():
		return
	if e.is_action_pressed("back") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()
		return
	# nothing focused (e.g. after a click into empty space): a direction key brings the focus back
	var fo := get_viewport().gui_get_focus_owner()
	if (fo == null or not is_ancestor_of(fo)) and (e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down")
			or e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right")):
		get_viewport().set_input_as_handled()
		_focus_default()


## Remember the focused control before opening a sub page so it is restored afterwards.
func remember_focus() -> void:
	var fo := get_viewport().gui_get_focus_owner()
	if fo and is_ancestor_of(fo):
		_remembered = fo


# --- overridables ---
func _on_open() -> void:
	pass


func _on_close() -> void:
	pass


func _on_back() -> void:
	close()


# --- shared building blocks ----------------------------------------------------------------------

## Blurred, darkened copy of the screen as the page background.
func add_backdrop(dim := 0.55, blur := 2.5) -> ColorRect:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.material = UiTheme.material("blur").duplicate()
	bg.material.set_shader_parameter("dim", dim)
	bg.material.set_shader_parameter("blur", blur)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	return bg


## Heading block: title in Cinzel with a gilded divider below.
static func heading(text: String, on_parchment := true, width := 520.0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UiTheme.label(text, "InkHeading" if on_parchment else "Heading", HORIZONTAL_ALIGNMENT_CENTER)
	l.name = "Title"
	v.add_child(l)
	var d := UiDivider.new(width)
	d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(d)
	return v


## Bottom legend with button prompts, e.g. "{CONFIRM} Auswählen   {BACK} Zurück".
func add_legend(text: String) -> UiPromptLine:
	var pl := UiPromptLine.new("Small", 36)
	pl.text = text
	pl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pl.anchor_left = 0.0; pl.anchor_right = 1.0
	pl.offset_left = 0; pl.offset_right = 0
	pl.offset_top = -78; pl.offset_bottom = -30
	add_child(pl)
	return pl
