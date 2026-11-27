class_name GameState
extends RefCounted
## The running game's state (one save slot). Stored as JSON in user://save_<slot>.json by SaveSystem.

static var s := {}
static var slot := 1


static func new_game() -> void:
	s = {
		"version": 1,
		"chapter": 0,
		"map": "prologue",
		"spawn": "start",
		"place": "Hohenwacht",
		"hp": 12, "max_hp": 12,
		"coins": 0, "keys": 0,
		"flags": {},
		"playtime": 0.0,
		"items": [],
		"selected": "",
	}


static func flag(f: String) -> bool:
	return bool(s.get("flags", {}).get(f, false))


static func set_flag(f: String, v := true) -> void:
	if not s.has("flags"):
		s["flags"] = {}
	if v:
		s.flags[f] = true
	else:
		s.flags.erase(f)


## Damage after armour (quarters of a heart).
static func damage_taken(base: int) -> int:
	return maxi(1, base)


static func heal(q: int) -> void:
	s.hp = mini(int(s.max_hp), int(s.hp) + q)
