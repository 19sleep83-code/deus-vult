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
	# enemies_at: a few orcs around the hero for the screenshot
	if a.size() > 4 and a[4] == "orcs":
		var px := float(a[1]); var py := float(a[2])
		w.add_enemy("orc", px - 2.0, py - 1.0); w.add_enemy("orc", px + 2.2, py - 0.5); w.add_enemy("orc_archer", px + 1.0, py + 2.5)
		w.add_npc("karrok_demo", "karrok", px + 4.0, py + 1.5, PI)
	for i in 40:
		await process_frame
	print("cam current: ", get_root().get_viewport().get_camera_3d(), " at ", w.rig.cam.global_position)
	var img := root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(a[3] if a.size() > 3 else "res://screenshots/level.png"))
	quit()
