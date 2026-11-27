extends SceneTree
## Renders the dialogue portraits to res://assets/portraits/<kind>.png (needs a display / rendering device:
## run through tools/godot.sh without --headless). Optional args: kinds to bake.
##   tools/godot.sh -s tools/bake_portraits.gd [-- knight orc ...]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var kinds: Array = Array(OS.get_cmdline_user_args())
	if kinds.is_empty():
		kinds = Chars.KINDS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Portraits.DIR))
	for k in kinds:
		var img: Image = await Portraits.render(k)
		if img == null:
			push_error("portrait %s: no image (no rendering device?)" % k)
			continue
		var p := ProjectSettings.globalize_path(Portraits.DIR + k + ".png")
		img.save_png(p)
		print("baked portrait ", p)
	Chars.clear_cache()
	await process_frame
	await process_frame
	quit()
