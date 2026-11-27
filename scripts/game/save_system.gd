class_name SaveSystem
extends RefCounted
## Three save slots (user://save_1.json … save_3.json) plus a last-used slot in user://meta.cfg.

const SLOTS := 3


static func _path(slot: int) -> String:
	return "user://save_%d.json" % slot


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(_path(slot))


static func save(slot := -1) -> bool:
	if slot < 0:
		slot = GameState.slot
	var data := GameState.s.duplicate(true)
	data["saved_at"] = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(_path(slot), FileAccess.WRITE)
	if f == null:
		push_warning("cannot save slot %d" % slot)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "last_slot", slot)
	cfg.save("user://meta.cfg")
	return true


static func load_slot(slot: int) -> bool:
	if not exists(slot):
		return false
	var f := FileAccess.open(_path(slot), FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	GameState.new_game()
	for k in data:
		GameState.s[k] = data[k]
	GameState.slot = slot
	return true


## For the slot menu: {} when empty, else place/chapter/hp/max_hp/playtime/saved_at.
static func summary(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var f := FileAccess.open(_path(slot), FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return {"place": data.get("place", "?"), "chapter": int(data.get("chapter", 0)), "hp": int(data.get("hp", 12)),
		"max_hp": int(data.get("max_hp", 12)), "playtime": float(data.get("playtime", 0.0)), "saved_at": int(data.get("saved_at", 0))}


static func delete(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(slot)))


static func last_slot() -> int:
	var cfg := ConfigFile.new()
	if cfg.load("user://meta.cfg") == OK:
		return int(cfg.get_value("meta", "last_slot", 1))
	return 1
