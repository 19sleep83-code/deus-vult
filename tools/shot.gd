extends SceneTree
## Headless screenshot runner (used for automated look checks).
## godot --path . -s tools/shot.gd -- <scene.tscn> <out_prefix> [frames=30] [shots=1] [interval=10]
## If the scene's root has `func shot_setup(i: int)`, it is called before shot i.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var scene_path := a[0] if a.size() > 0 else "res://scenes/look_test.tscn"
	var out := a[1] if a.size() > 1 else "res://screenshots/shot"
	var frames := int(a[2]) if a.size() > 2 else 30
	var shots := int(a[3]) if a.size() > 3 else 1
	var interval := int(a[4]) if a.size() > 4 else 10
	var packed: PackedScene = load(scene_path)
	var inst := packed.instantiate()
	root.add_child(inst)
	await process_frame
	await process_frame
	for i in shots:
		if inst.has_method("shot_setup"):
			inst.shot_setup(i)
		for f in (frames if i == 0 else interval):
			await process_frame
		var img := root.get_texture().get_image()
		var p := ProjectSettings.globalize_path(out) + ("_%d.png" % i if shots > 1 else ".png")
		DirAccess.make_dir_recursive_absolute(p.get_base_dir())
		img.save_png(p)
		print("SHOT ", p)
	quit()
