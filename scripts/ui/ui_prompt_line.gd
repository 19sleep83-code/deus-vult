class_name UiPromptLine
extends HBoxContainer
## One line of text with inline button prompts. Tokens such as {ATTACK} {BLOCK} {USE} {SWITCH} {INV}
## {PAUSE} {MOVE} {AIM} {BACK} {CONFIRM} {DELETE} (or any input action name in braces) become UiPrompt icons
## that follow the active device. The text is translated first (pass a key or a literal string).

const TOKENS := {
	"ATTACK": "attack", "BLOCK": "block", "USE": "use", "SWITCH": "switch", "INV": "inventory",
	"PAUSE": "pause", "MOVE": "move", "AIM": "aim", "BACK": "back", "CONFIRM": "confirm",
	"DELETE": "delete", "PREV": "item_prev", "NEXT": "item_next", "DPAD": "dpad",
}

var label_variation := "Small"
var icon_height := 38.0
var text := "":
	set(v):
		text = v
		_build()


func _init(variation := "Small", icon_h := 38.0) -> void:
	label_variation = variation
	icon_height = icon_h
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var s := tr(text)
	var re := RegEx.create_from_string("\\{([A-Za-z_]+)\\}")
	var parts: Array = []
	var pos := 0
	for m in re.search_all(s):
		parts.append(["t", s.substr(pos, m.get_start() - pos).strip_edges()])
		var tok := m.get_string(1)
		parts.append(["p", TOKENS.get(tok.to_upper(), tok.to_lower())])
		pos = m.get_end()
	parts.append(["t", s.substr(pos).strip_edges()])
	var prev := ""
	for part in parts:
		if part[0] == "t" and part[1] == "":
			continue
		if prev == "t" and part[0] == "p":
			var sp := Control.new()
			sp.custom_minimum_size.x = 22
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(sp)
		if part[0] == "p":
			var p := UiPrompt.new()
			p.icon_height = icon_height
			p.action = part[1]
			p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			add_child(p)
		else:
			var l := UiTheme.label(part[1], label_variation)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			add_child(l)
		prev = part[0]
