extends SceneTree
## Automated run through the prologue (story flow, triggers, waves, escape).
## godot --headless -s tools/test_prologue.gd   (add a display + no --headless to also save screenshots)

var main: Node
var shots := false


func _init() -> void:
	shots = DisplayServer.get_name() != "headless"
	TranslationServer.set_locale("de")
	HudStub.auto = true
	World.force_stub_hud = true
	for s in SaveSystem.SLOTS:
		SaveSystem.delete(s + 1)
	main = load("res://scenes/main.tscn").instantiate()
	main.set("name", "Main")
	root.add_child(main)
	await process_frame
	main.start_new(1)
	var w: World = await _wait_world()
	print("level loaded: ", w.level.map_name, " enemies ", w.enemies.size())
	await _frames(20)
	await _shot("p_intro")
	# intro dialog runs until the first wave appears
	await _until(func(): return w.enemies.size() == 2 and not w.cutscene, 30.0)
	print("wave 1: ", w.enemies.map(func(e): return e.kind), " hp ", GameState.s.hp)
	await _frames(30)
	await _shot("p_wave1")
	await _kill_all(w)
	await _until(func(): return GameState.flag("killedtag:w1"), 5.0)
	await _seconds(2.0)
	print("w1 cleared, gate fire gone: ", not w._blockers.has("gate_fire"))
	# walk into the bailey trigger
	_teleport(w, Vector3(20, 0, 12.6))
	await _until(func(): return w.enemies.size() == 3, 5.0)
	await _seconds(0.5)
	print("wave 2: ", w.enemies.map(func(e): return e.kind))
	_teleport(w, Vector3(20, 0, 16))
	await _seconds(2.5)
	await _shot("p_bailey")
	var arrows := 0
	for n in w.get_children():
		if n is Props.Arrow:
			arrows += 1
	print("arrows flying: ", arrows, " hp ", GameState.s.hp)
	await _kill_all(w)
	await _until(func(): return GameState.flag("killedtag:w2"), 5.0)
	# Karrok
	_teleport(w, Vector3(20, 0, 19.5))
	await _until(func(): return w.npc("karrok") != null, 5.0)
	print("karrok appeared")
	await _seconds(2.5)
	await _shot("p_karrok")
	await _until(func(): return w.enemies.size() == 3 and not w.cutscene, 30.0)
	print("wave 3: ", w.enemies.size())
	await _kill_all(w)
	await _until(func(): return GameState.flag("pro_escape") and not w.cutscene, 30.0)
	print("escape open")
	await _shot("p_escape")
	_teleport(w, Vector3(2.0, 0, 23))
	await _until(func(): return GameState.flag("prologue_done"), 30.0)
	print("prologue done, saved: ", SaveSystem.summary(1))
	await _seconds(0.5)
	quit()


func _wait_world() -> World:
	while main.get("world") == null:
		await process_frame
	return main.get("world")


func _teleport(w: World, p: Vector3) -> void:
	w.player.global_position = p + Vector3(0, 0.05, 0)


func _kill_all(w: World) -> void:
	for e in w.enemies.duplicate():
		if is_instance_valid(e):
			e.hurt(99.0, w.player.global_position, 1.0)
	await _seconds(0.6)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _seconds(s: float) -> void:
	await create_timer(s).timeout


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await process_frame
		t += 1.0 / 60.0 if DisplayServer.get_name() == "headless" else 0.05
	if not cond.call():
		push_error("timeout waiting for condition")


func _shot(name: String) -> void:
	if not shots:
		return
	await _frames(3)
	var img := root.get_texture().get_image()
	var p := ProjectSettings.globalize_path("res://screenshots/%s.png" % name)
	img.save_png(p)
	print("SHOT ", p)
