class_name Cast
extends RefCounted
## Thin bridges to optional modules (characters, portraits, sound, HUD) so the game runs even while a module is
## missing. Each bridge loads the module's script dynamically.

static var _chars: Script
static var _portraits: Script
static var _sound: Script
static var _checked := false
## Which Halvard to use: "tripo" (uploaded, auto-rigged model) or "classic" (code-built toy figure, backup).
static var hero_model := "tripo"


static func hero_figure() -> Figure:
	if hero_model == "tripo" and ResourceLoader.exists(TripoKnight.BAKED_MESH):
		return TripoKnight.build()
	return KnightBuilder.build()


static func _check() -> void:
	if _checked:
		return
	_checked = true
	if ResourceLoader.exists("res://scripts/chars/chars.gd"):
		_chars = load("res://scripts/chars/chars.gd")
	if ResourceLoader.exists("res://scripts/chars/portraits.gd"):
		_portraits = load("res://scripts/chars/portraits.gd")
	if ResourceLoader.exists("res://scripts/audio/sound.gd"):
		_sound = load("res://scripts/audio/sound.gd")


## A character figure ("knight", "orc", "orc_archer", "karrok", "aldric").
static func figure(kind: String) -> Figure:
	_check()
	if _chars and _chars.has_method("create"):
		var f = _chars.create(kind)
		if f:
			return f
	return KnightBuilder.build()


static func portrait(kind: String) -> Texture2D:
	_check()
	if kind == "":
		return null
	if kind == "knight" and hero_model == "tripo" and ResourceLoader.exists("res://assets/portraits/halvard.png"):
		return load("res://assets/portraits/halvard.png")
	if _portraits == null:
		return null
	return _portraits.get_portrait(kind)


static func sfx(id: String, volume_db := 0.0, pitch := 1.0) -> void:
	_check()
	if _sound:
		_sound.sfx(id, volume_db, pitch)


static func sfx_at(id: String, pos: Vector3, volume_db := 0.0) -> void:
	_check()
	if _sound:
		_sound.sfx_at(id, pos, volume_db)


static func music(id: String, fade := 1.0) -> void:
	_check()
	if _sound:
		_sound.music(id, fade)


static func ambient(id: String, fade := 1.0) -> void:
	_check()
	if _sound:
		_sound.ambient(id, fade)


static func jingle(id: String) -> void:
	_check()
	if _sound:
		_sound.jingle(id)
