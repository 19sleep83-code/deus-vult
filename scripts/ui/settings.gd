class_name Settings
extends RefCounted
## Player settings, persisted in user://settings.cfg. Static access everywhere:
##   Settings.ensure_loaded()            # once at startup (UI scenes call it too)
##   Settings.set_value("vol_music", 0.5) # applies, saves and emits Settings.changed("vol_music")
##   Settings.changed.connect(func(key): if key == "quality": ...)
## Window mode, v-sync, audio buses, vibration and language are applied here; graphics quality is
## applied by the game (listen for key "quality", values QUALITY_LOW..QUALITY_ULTRA).

const PATH := "user://settings.cfg"
enum { QUALITY_LOW, QUALITY_MEDIUM, QUALITY_HIGH, QUALITY_ULTRA }
const QUALITY_KEYS := ["UI_QUALITY_LOW", "UI_QUALITY_MEDIUM", "UI_QUALITY_HIGH", "UI_QUALITY_ULTRA"]
const TEXT_SPEED_KEYS := ["UI_SPEED_SLOW", "UI_SPEED_NORMAL", "UI_SPEED_FAST", "UI_SPEED_INSTANT"]
const TEXT_CPS := [22.0, 40.0, 75.0, 100000.0]
const LANGUAGES := ["de", "en"]
const LANGUAGE_KEYS := ["UI_LANG_DE", "UI_LANG_EN"]
const BUSES := {"vol_master": "Master", "vol_music": "Music", "vol_sfx": "SFX", "vol_ambient": "Ambient"}

static var quality := QUALITY_HIGH
static var fullscreen := false
static var vsync := true
static var vol_master := 1.0
static var vol_music := 0.8
static var vol_sfx := 0.9
static var vol_ambient := 0.8
static var vibration := true
static var text_speed := 1
static var language := "de"

const KEYS := ["quality", "fullscreen", "vsync", "vol_master", "vol_music", "vol_sfx", "vol_ambient",
	"vibration", "text_speed", "language"]


class Bus:
	extends RefCounted
	signal changed(key: String)


static var bus := Bus.new()
## Emitted with the setting key after every change (and with "all" after loading).
static var changed: Signal = bus.changed
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	load_settings()


static func load_settings() -> void:
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in KEYS:
			if cf.has_section_key("settings", k):
				var v = cf.get_value("settings", k)
				if typeof(v) == typeof(get_value(k)) or (typeof(v) in [TYPE_INT, TYPE_FLOAT] and typeof(get_value(k)) in [TYPE_INT, TYPE_FLOAT]):
					_assign(k, v)
	apply_all()
	changed.emit("all")


static func save() -> void:
	var cf := ConfigFile.new()
	for k in KEYS:
		cf.set_value("settings", k, get_value(k))
	cf.save(PATH)


static func get_value(key: String) -> Variant:
	match key:
		"quality": return quality
		"fullscreen": return fullscreen
		"vsync": return vsync
		"vol_master": return vol_master
		"vol_music": return vol_music
		"vol_sfx": return vol_sfx
		"vol_ambient": return vol_ambient
		"vibration": return vibration
		"text_speed": return text_speed
		"language": return language
	return null


## Changes a setting, applies it, saves the file and emits `changed`.
static func set_value(key: String, v: Variant) -> void:
	ensure_loaded()
	_assign(key, v)
	apply(key)
	save()
	changed.emit(key)


static func _assign(key: String, v: Variant) -> void:
	match key:
		"quality": quality = clampi(int(v), QUALITY_LOW, QUALITY_ULTRA)
		"fullscreen": fullscreen = bool(v)
		"vsync": vsync = bool(v)
		"vol_master": vol_master = clampf(float(v), 0.0, 1.0)
		"vol_music": vol_music = clampf(float(v), 0.0, 1.0)
		"vol_sfx": vol_sfx = clampf(float(v), 0.0, 1.0)
		"vol_ambient": vol_ambient = clampf(float(v), 0.0, 1.0)
		"vibration": vibration = bool(v)
		"text_speed": text_speed = clampi(int(v), 0, TEXT_CPS.size() - 1)
		"language": language = String(v) if String(v) in LANGUAGES else "de"


static func apply_all() -> void:
	for k in KEYS:
		apply(k)


static func apply(key: String) -> void:
	match key:
		"fullscreen":
			if DisplayServer.get_name() == "headless":
				return
			var mode := DisplayServer.window_get_mode()
			var is_fs := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
			if fullscreen and not is_fs:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			elif not fullscreen and is_fs:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		"vsync":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		"vibration":
			Controls.vibration = vibration
		"language":
			if language == "en" and not english_available():
				language = "de"
			TranslationServer.set_locale(language)
		_:
			if BUSES.has(key):
				var idx := AudioServer.get_bus_index(BUSES[key])
				if idx >= 0:
					var v: float = get_value(key)
					AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
					AudioServer.set_bus_mute(idx, v <= 0.001)


## Characters per second of the dialog typewriter.
static func text_cps() -> float:
	ensure_loaded()
	return TEXT_CPS[text_speed]


## True once the English UI strings exist (otherwise the option is greyed out).
static func english_available() -> bool:
	var t := TranslationServer.get_translation_object("en")
	if t == null or t.locale.begins_with("de"):
		return false
	var m := String(t.get_message("UI_NEW_GAME"))
	return m != "" and m != "UI_NEW_GAME"
