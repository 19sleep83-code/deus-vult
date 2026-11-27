extends SceneTree
## Bakes only the character textures (optionally a subset): godot -s tools/bake_char_tex.gd -- [name ...]
func _init() -> void:
	var t := Time.get_ticks_msec()
	CharTex.bake_all(Array(OS.get_cmdline_user_args()))
	print("done in ", Time.get_ticks_msec() - t, " ms")
	quit()
