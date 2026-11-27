extends SceneTree
## Screenshots through the real main scene: title screen, first dialog, first fight.
func _init() -> void:
	for s in SaveSystem.SLOTS:
		SaveSystem.delete(s + 1)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 50: await process_frame
	_shot("g_title")
	main.start_new(1)
	var w: World = null
	while w == null:
		await process_frame
		w = main.get("world")
	# wait for the first dialog line of Aldric
	var t := 0
	while not w.dialog_open and t < 400:
		await process_frame; t += 1
	for k in 3:   # advance to Aldric's first line
		for i in 40: await process_frame
		if k < 2:
			Input.action_press("use"); await process_frame; await process_frame; Input.action_release("use")
	_shot("g_dialog")
	quit()

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://screenshots/%s.png" % n))
	print("SHOT ", n)
