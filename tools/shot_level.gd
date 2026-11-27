extends SceneTree
## Screenshot of a level with the hero at a tile position: -- <map> <tile_x> <tile_y> <out>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	GameState.new_game()
	GameState.set_flag("intro_started"); GameState.set_flag("killedtag:w1")
	var w := World.new()
	root.add_child(w)
	await process_frame
	w.load_level(a[0] if a.size() > 0 else "prologue", "start")
	if a.size() > 2:
		w.player.global_position = Vector3(float(a[1]) + 0.5, 0.05, float(a[2]) + 0.5)
		w.rig.focus = w.player.global_position
	w.player.set_meta("demo", true)
	for i in 40:
		await process_frame
	print("cam current: ", get_root().get_viewport().get_camera_3d(), " at ", w.rig.cam.global_position)
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(a[3] if a.size() > 3 else "res://screenshots/level.png"))
	quit()
