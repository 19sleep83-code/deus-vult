class_name UiSelector
extends Control
## "◄ value ►" option picker for keyboard, mouse and pad (left/right or click on the arrows; accept = next).

signal value_changed(index: int)

var items: PackedStringArray = []
var disabled_items: Array[int] = []
var index := 0:
	set(v):
		index = v
		queue_redraw()
var on_parchment := true
var _hover_side := 0


func _init(options: PackedStringArray = [], start := 0) -> void:
	items = options
	index = start
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(380, 52)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_exited.connect(func() -> void: _hover_side = 0; queue_redraw())


func step(dir: int) -> void:
	if items.is_empty():
		return
	var i := index
	for _n in items.size():
		i = posmod(i + dir, items.size())
		if not i in disabled_items:
			break
	if i != index:
		index = i
		value_changed.emit(index)


func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left", true):
		step(-1); accept_event()
	elif e.is_action_pressed("ui_right", true):
		step(1); accept_event()
	elif e.is_action_pressed("ui_accept"):
		step(1); accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		step(-1 if e.position.x < size.x * 0.5 else 1)
		accept_event()
	elif e is InputEventMouseMotion:
		var hs := -1 if e.position.x < size.x * 0.3 else (1 if e.position.x > size.x * 0.7 else 0)
		if hs != _hover_side:
			_hover_side = hs
			queue_redraw()


func _draw() -> void:
	var f := UiTheme.font_spaced("head", 1)
	var fs := 26
	var focused := has_focus()
	var col := UiTheme.INK if on_parchment else UiTheme.TEXT
	if focused:
		col = UiTheme.CRIMSON if on_parchment else UiTheme.GOLD_HI
	var t := tr(items[index]) if index < items.size() else ""
	var cy := size.y * 0.5
	var asc := f.get_ascent(fs); var desc := f.get_descent(fs)
	draw_string(f, Vector2(0, cy - (asc + desc) * 0.5 + asc), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
	var arrow_col := UiTheme.GOLD_DK if not focused else UiTheme.CRIMSON
	if not on_parchment:
		arrow_col = UiTheme.GOLD if focused else UiTheme.GOLD_DK
	for side in [-1, 1]:
		var x := 18.0 if side == -1 else size.x - 18.0
		var s := 11.0 if (_hover_side == side or focused) else 9.0
		var pts := PackedVector2Array([Vector2(x + side * s, cy), Vector2(x - side * s * 0.7, cy - s), Vector2(x - side * s * 0.7, cy + s)])
		draw_colored_polygon(pts, arrow_col)
		pts.append(pts[0])
		draw_polyline(pts, arrow_col, 1.2, true)
	# small dots showing the position in the list
	var n := items.size()
	if n > 1 and n <= 6:
		var w := (n - 1) * 14.0
		for i in n:
			var p := Vector2(size.x * 0.5 - w * 0.5 + i * 14.0, size.y - 5.0)
			var dc := arrow_col if i == index else Color(arrow_col, 0.3)
			if i in disabled_items:
				dc = Color(UiTheme.DISABLED, 0.25)
			draw_circle(p, 2.6 if i == index else 2.0, dc, true, -1.0, true)
