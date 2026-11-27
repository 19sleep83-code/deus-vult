extends Node
## Main scene: title screen → game (World) → back to the title. Owns the pause menu and the graphics settings.

const TITLE_SCENE := "res://scenes/ui/title.tscn"
const PAUSE_SCENE := "res://scenes/ui/pause_menu.tscn"

var world: World
var title: Node
var backdrop: Node3D
var pause_menu: Node


func _ready() -> void:
	add_to_group("main")
	Controls.ensure_actions()
	TranslationServer.set_locale("de")
	if "--newgame" in OS.get_cmdline_user_args():
		start_new(1)
	elif not ResourceLoader.exists(TITLE_SCENE):
		# no title screen yet: continue the running save, otherwise start a new game
		if SaveSystem.load_slot(1) and not GameState.flag("prologue_done"):
			_start_world()
		else:
			start_new(1)
	else:
		show_title()


func show_title() -> void:
	_clear()
	# 3D backdrop behind the title: the burning courtyard, slowly drifting camera
	backdrop = Node3D.new()
	backdrop.set_script(load("res://scripts/game/title_backdrop.gd"))
	add_child(backdrop)
	title = load(TITLE_SCENE).instantiate()
	add_child(title)
	if title.has_signal("new_game"):
		title.new_game.connect(start_new)
	if title.has_signal("continue_game"):
		title.continue_game.connect(continue_game)
	if title.has_signal("quit_requested"):
		title.quit_requested.connect(func(): get_tree().quit())
	Cast.music("title")
	Cast.ambient("wind_night")


func _clear() -> void:
	for n in [world, title, backdrop, pause_menu]:
		if is_instance_valid(n):
			n.queue_free()
	world = null; title = null; backdrop = null; pause_menu = null
	get_tree().paused = false


func start_new(slot: int) -> void:
	GameState.new_game()
	GameState.slot = slot
	_start_world()


func continue_game(slot: int) -> void:
	if not SaveSystem.load_slot(slot):
		start_new(slot)
		return
	_start_world()


func _start_world() -> void:
	_clear()
	world = World.new()
	world.name = "World"
	add_child(world)
	_apply_settings()
	world.load_level(String(GameState.s.get("map", "prologue")), String(GameState.s.get("spawn", "start")))


func back_to_title() -> void:
	if ResourceLoader.exists(TITLE_SCENE):
		call_deferred("show_title")
	else:
		call_deferred("start_new", GameState.slot)


func _unhandled_input(e: InputEvent) -> void:
	if world == null or not e.is_action_pressed("pause"):
		return
	if world.cutscene or world.dialog_open:
		return
	if pause_menu == null and ResourceLoader.exists(PAUSE_SCENE):
		pause_menu = load(PAUSE_SCENE).instantiate()
		pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(pause_menu)
		world.menu_open = true
		if pause_menu.has_signal("closed"):
			pause_menu.closed.connect(func():
				if is_instance_valid(world):
					world.menu_open = false
				pause_menu = null)
		if pause_menu.has_signal("to_title"):
			pause_menu.to_title.connect(func():
				SaveSystem.save()
				back_to_title())
		get_viewport().set_input_as_handled()


func _apply_settings() -> void:
	var q := "high"
	if ResourceLoader.exists("res://scripts/ui/settings.gd"):
		var S: Script = load("res://scripts/ui/settings.gd")
		if "quality" in S:
			q = String(S.quality)
		if S.has_signal("changed") or S.has_method("connect_changed"):
			pass
	if world:
		world.apply_quality(q.to_lower())
