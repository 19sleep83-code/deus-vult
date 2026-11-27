class_name HudStub
extends CanvasLayer
## Stand-in for the real HUD (used only if scenes/ui/hud.tscn is missing, and in headless tests).

signal confirmed

var auto := true


func say(_portrait: Texture2D, speaker: String, text: String) -> void:
	print("[%s] %s" % [speaker, text])
	await get_tree().create_timer(0.05).timeout


func choose(_portrait: Texture2D, speaker: String, text: String, options: PackedStringArray) -> int:
	print("[%s] %s %s" % [speaker, text, options])
	await get_tree().create_timer(0.05).timeout
	return 0


func show_hint(text: String, _sec := 8.0) -> void: print("HINT ", text)
func hide_hint() -> void: pass
func region_title(text: String) -> void: print("REGION ", text)
func toast(text: String) -> void: print("TOAST ", text)
func flash(_c: Color, _a: float, _ms: float) -> void: pass
func set_hearts(_hp: int, _max: int) -> void: pass
func set_coins(_n: int) -> void: pass
func set_keys(_n: int) -> void: pass
func set_item(_icon: Texture2D, _label: String) -> void: pass


func fade_out(ms := 600.0) -> void:
	await get_tree().create_timer(ms / 1000.0).timeout


func fade_in(ms := 600.0) -> void:
	await get_tree().create_timer(ms / 1000.0).timeout


func card(lines: PackedStringArray) -> void:
	print("CARD ", lines)
	await get_tree().create_timer(0.1).timeout
