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
	_make_pause_menu()
	world.load_level(String(GameState.s.get("map", "prologue")), String(GameState.s.get("spawn", "start")))


func back_to_title() -> void:
	if ResourceLoader.exists(TITLE_SCENE):
		call_deferred("show_title")
	else:
		call_deferred("start_new", GameState.slot)


func _process(_dt: float) -> void:
	# no pause menu during cutscenes and dialogs
	if is_instance_valid(pause_menu) and is_instance_valid(world):
		pause_menu.auto_toggle = not (world.cutscene or world.dialog_open)


func _make_pause_menu() -> void:
	if not ResourceLoader.exists(PAUSE_SCENE):
		return
	pause_menu = load(PAUSE_SCENE).instantiate()
	add_child(pause_menu)
	if pause_menu.has_method("set_location"):
		pause_menu.set_location("%s · Prolog" % String(GameState.s.get("place", "")))
	pause_menu.quit_to_title.connect(func():
		SaveSystem.save()
		back_to_title())


func _apply_settings() -> void:
	if world == null:
		return
	var q := 2
	if ResourceLoader.exists("res://scripts/ui/settings.gd"):
		Settings.ensure_loaded()
		q = int(Settings.get_value("quality"))
		if not Settings.changed.is_connected(_on_setting):
			Settings.changed.connect(_on_setting)
	world.apply_quality(["low", "medium", "high", "ultra"][clampi(q, 0, 3)])


func _on_setting(key: String) -> void:
	if key == "quality":
		_apply_settings()
