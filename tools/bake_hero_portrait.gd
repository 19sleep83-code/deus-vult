extends SceneTree
## Renders a dialog portrait of the uploaded Halvard model → assets/portraits/halvard.png (needs a display).
func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var f := TripoKnight.build()
	vp.add_child(f)
	f.set_facing(PI / 2 + 0.35)
	f.set_pose({"t": 0.0, "anim": "idle"})
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("8a92b0"); e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e; vp.add_child(env)
	var key := DirectionalLight3D.new(); key.light_color = Color("ffd9a8"); key.light_energy = 2.2; key.rotation_degrees = Vector3(-25, 40, 0); vp.add_child(key)
	var rim := DirectionalLight3D.new(); rim.light_color = Color("8fb0ff"); rim.light_energy = 2.5; rim.rotation_degrees = Vector3(-10, 200, 0); vp.add_child(rim)
	var cam := Camera3D.new(); cam.fov = 22; vp.add_child(cam)
	cam.look_at_from_position(Vector3(0.3, 1.72, 2.3), Vector3(0.03, 1.56, 0))
	for i in 12:
		await process_frame
	var img := vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/portraits"))
	img.save_png(ProjectSettings.globalize_path("res://assets/portraits/halvard.png"))
	print("saved halvard portrait")
	quit()
