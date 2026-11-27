extends SceneTree
## Regenerates the procedural textures into res://assets/textures.
func _init() -> void:
	CharTex.bake_all()
	WorldTex.bake_all()
	quit()
