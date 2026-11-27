class_name SaveSystemStub
extends RefCounted
## Stand-in for the game's SaveSystem (same static API) so the slot screen works before saving exists.
## Slots are numbered 1, 2, 3. summary() returns {} for an empty slot, otherwise
## {"place": String, "chapter": int, "hp": int (quarters), "max_hp": int (quarters), "playtime": float (s), "saved_at": int (unix)}.

static var _deleted := {}


static func summary(slot: int) -> Dictionary:
	if _deleted.has(slot):
		return {}
	match slot:
		1:
			return {"place": "Hohenwacht", "chapter": 1, "hp": 22, "max_hp": 24, "playtime": 2537.0, "saved_at": 1795784580}
		2:
			return {"place": "Aschenmoor", "chapter": 3, "hp": 29, "max_hp": 40, "playtime": 23410.0, "saved_at": 1795528800}
	return {}


static func delete(slot: int) -> void:
	_deleted[slot] = true
