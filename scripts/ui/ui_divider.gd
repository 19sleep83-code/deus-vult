class_name UiDivider
extends Control
## Gilded divider: tapered gold rules with an ornament (lozenge with a cross pattée) in the middle.

@export var ornament := true
@export var tint := Color.WHITE


func _init(width := 480.0, with_ornament := true) -> void:
	ornament = with_ornament
	custom_minimum_size = Vector2(width, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var line := UiTheme.tex("divider_line")
	var center := UiTheme.tex("divider_center")
	var h := size.y
	var cy := h * 0.5
	var cw := 0.0
	if ornament:
		var sc := minf(1.0, h / 40.0)
		cw = center.get_width() * sc
		var ch := center.get_height() * sc
		draw_texture_rect(center, Rect2((size.x - cw) * 0.5, cy - ch * 0.5, cw, ch), false, tint)
	var lw := (size.x - cw) * 0.5 + 2.0
	var lh := float(line.get_height())
	draw_texture_rect(line, Rect2(0, cy - lh * 0.5 + 0.5, lw, lh), false, tint)
	draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	draw_texture_rect(line, Rect2(0, cy - lh * 0.5 + 0.5, lw, lh), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
