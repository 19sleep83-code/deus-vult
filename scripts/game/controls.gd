class_name Controls
extends Node
## Input actions (keyboard + mouse and Xbox-style controller) and the device the player is using right now.
## Runs as the autoload "InputHub" (device detection); the static helpers work everywhere.

static var using_pad := false
static var vibration := true

const DEADZONE := 0.22


func _enter_tree() -> void:
	ensure_actions()


static func ensure_actions() -> void:
	if InputMap.has_action("move_left"):
		return
	_add("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add("aim_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_add("aim_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_add("aim_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_add("aim_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_add("attack", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], [MOUSE_BUTTON_LEFT])
	_add("block", [], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]], [MOUSE_BUTTON_RIGHT])
	_add("use", [KEY_SPACE], [JOY_BUTTON_A])
	_add("back", [KEY_ESCAPE], [JOY_BUTTON_B])
	_add("item_prev", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER])
	_add("item_next", [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER])
	_add("inventory", [KEY_TAB], [JOY_BUTTON_BACK])
	_add("pause", [KEY_ESCAPE], [JOY_BUTTON_START])


static func _add(action: String, keys: Array, buttons := [], axes := [], mouse := []) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.35 if action.begins_with("attack") or action.begins_with("block") else DEADZONE)
	for k in keys:
		var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new(); e.button_index = b; InputMap.action_add_event(action, e)
	for a in axes:
		var e := InputEventJoypadMotion.new(); e.axis = a[0]; e.axis_value = a[1]; InputMap.action_add_event(action, e)
	for m in mouse:
		var e := InputEventMouseButton.new(); e.button_index = m; InputMap.action_add_event(action, e)


func _input(e: InputEvent) -> void:
	var pad := using_pad
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.4):
		pad = true
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 2.0):
		pad = false
	if pad != using_pad:
		using_pad = pad
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if pad else Input.MOUSE_MODE_VISIBLE


## Movement on the ground plane (x = right, y = towards the camera), analog when using a stick.
static func move_vector() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


## Right-stick aim direction, or Vector2.ZERO when the stick rests.
static func pad_aim() -> Vector2:
	var v := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.38)
	return v


static func rumble(strong: float, weak: float, seconds: float) -> void:
	if vibration and using_pad:
		Input.start_joy_vibration(0, weak, strong, seconds)
