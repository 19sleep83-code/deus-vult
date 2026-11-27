extends SceneTree
## Regenerates the procedural UI textures into res://assets/ui (then run --import once).
## godot --headless --path . -s tools/ui_bake.gd [-- name ...]
## Also writes screenshots/ui_textures.png, a contact sheet of all textures.

func _init() -> void:
	var only := OS.get_cmdline_user_args()
	if only.is_empty():
		UiTex.bake_all()
	else:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UiTex.DIR))
		for n in only:
			UiTex.gen(n).save_png(ProjectSettings.globalize_path(UiTex.DIR + n + ".png"))
			print("baked ", n)
	_sheet()
	quit()


func _sheet() -> void:
	var sheet := Image.create(1600, 1500, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("6d6a66"))
	# checker left half dark / right half parchment-ish for contrast
	sheet.fill_rect(Rect2i(800, 0, 800, 1500), Color("d9c49a"))
	var x := 8; var y := 8; var row_h := 0
	for n in UiTex.NAMES:
		var img := Image.load_from_file(ProjectSettings.globalize_path(UiTex.DIR + n + ".png"))
		if img == null:
			continue
		img.convert(Image.FORMAT_RGBA8)
		if x + img.get_width() > 1592:
			x = 8; y += row_h + 8; row_h = 0
		if y + img.get_height() > 1500:
			break
		sheet.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(x, y))
		x += img.get_width() + 8
		row_h = maxi(row_h, img.get_height())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	sheet.save_png(ProjectSettings.globalize_path("res://screenshots/ui_textures.png"))
