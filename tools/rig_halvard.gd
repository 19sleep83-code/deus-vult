extends SceneTree
## Rigs the uploaded Halvard model and bakes the skinned mesh + skin.
func _init() -> void:
	var t := Time.get_ticks_msec()
	var data := TripoKnight.rig_mesh()
	ResourceSaver.save(data[0], TripoKnight.BAKED_MESH)
	ResourceSaver.save(data[1], TripoKnight.BAKED_SKIN)
	print("rigged in ", Time.get_ticks_msec() - t, " ms, verts ", (data[0] as ArrayMesh).surface_get_array_len(0))
	quit()
