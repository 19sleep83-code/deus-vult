extends SceneTree
## Smoke test of the player controller: walk right, swing, block.
func _init() -> void:
	var inst: Node = load("res://scenes/look_test.tscn").instantiate()
	root.add_child(inst)
	for i in 5: await physics_frame
	var p: Player = inst.player
	var x0 := p.global_position.x
	Input.action_press("move_right")
	for i in 40: await physics_frame
	Input.action_release("move_right")
	print("moved_x ", snappedf(p.global_position.x - x0, 0.01), " anim ", p.anim)
	Input.action_press("attack"); await physics_frame; await physics_frame
	print("after attack: ", p.state, " combo ", p.combo)
	Input.action_release("attack")
	for i in 30: await physics_frame
	Input.action_press("block"); for i in 5: await physics_frame
	print("block: ", p.state, " anim ", p.anim)
	Input.action_release("block"); for i in 3: await physics_frame
	print("released: ", p.state)
	quit()
