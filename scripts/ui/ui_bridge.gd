class_name UiBridge
extends RefCounted
## Late-bound access to systems other parts of the game provide (so the UI never fails to compile or
## crashes when they are missing): the SaveSystem class (falls back to SaveSystemStub) and the Sound class
## or autoload (optional).

const SLOT_COUNT := 3
const FIRST_SLOT := 1  # slots are numbered 1..3 like SaveSystem (user://save_1.json ...)

static var _save_backend: Object = null
static var _sound: Object = null
static var _sound_checked := false


static func _global_class(cname: String) -> Script:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == cname:
			return load(c["path"]) as Script
	return null


static func _has(o: Object, method: String) -> bool:
	if o is Script:
		for m in (o as Script).get_script_method_list():
			if m["name"] == method:
				return true
		return false
	return o != null and o.has_method(method)


static func saves() -> Object:
	if _save_backend == null:
		_save_backend = _global_class("SaveSystem")
		if _save_backend == null:
			_save_backend = SaveSystemStub
	return _save_backend


## Slot summary (slot 1..3) or {} when empty.
static func save_summary(slot: int) -> Dictionary:
	var b := saves()
	if _has(b, "summary"):
		var d = b.call("summary", slot)
		if d is Dictionary:
			return d
	return {}


static func save_delete(slot: int) -> void:
	var b := saves()
	if _has(b, "delete"):
		b.call("delete", slot)


static func any_save() -> bool:
	for i in range(FIRST_SLOT, FIRST_SLOT + SLOT_COUNT):
		if not save_summary(i).is_empty():
			return true
	return false


## Plays a sound effect through the game's Sound class / autoload if there is one.
static func sfx(name: String) -> void:
	if not _sound_checked:
		_sound_checked = true
		_sound = _global_class("Sound")
		if _sound == null or not _has(_sound, "sfx"):
			_sound = null
			var ml := Engine.get_main_loop()
			if ml is SceneTree:
				var n := (ml as SceneTree).root.get_node_or_null("Sound")
				if n and n.has_method("sfx"):
					_sound = n
	if _sound and is_instance_valid(_sound):
		_sound.call("sfx", name)
