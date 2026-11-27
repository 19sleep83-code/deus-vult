class_name UiTheme
extends RefCounted
## The medieval UI theme: fonts (Cinzel headings, Alegreya Sans body), colours, nine-patch styles from the
## procedural textures in res://assets/ui (see UiTex), shared shaders and small helpers used by all UI scenes.

# colours
const TEXT := Color("efe3c8")        # light text on dark wood / over the world
const TEXT_DIM := Color("b9a98c")
const INK := Color("2b1b10")         # text on parchment
const INK_SOFT := Color("5e4632")
const GOLD := Color("e2bb66")
const GOLD_HI := Color("fbe8aa")
const GOLD_DK := Color("8d6424")
const CRIMSON := Color("8e1b17")
const CRIMSON_HI := Color("b8281f")
const DISABLED := Color("8a8076")
const SHADOW := Color(0.02, 0.01, 0.0, 0.75)

const FONT_DIR := "res://assets/fonts/"
const FONTS := {
	"head": ["cinzel", "700-normal"],
	"head_reg": ["cinzel", "400-normal"],
	"head_black": ["cinzel", "900-normal"],
	"body": ["alegreya-sans", "500-normal"],
	"body_reg": ["alegreya-sans", "400-normal"],
	"body_bold": ["alegreya-sans", "700-normal"],
	"body_italic": ["alegreya-sans", "400-italic"],
}

static var _theme: Theme
static var _tex := {}
static var _fonts := {}
static var _mats := {}


# --- resources ------------------------------------------------------------------------------------

## A UI texture by name (see UiTex.NAMES): the baked PNG if present, otherwise generated now.
static func tex(n: String) -> Texture2D:
	if _tex.has(n):
		return _tex[n]
	var path := UiTex.DIR + n + ".png"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img:
			t = ImageTexture.create_from_image(img)
	if t == null:
		t = ImageTexture.create_from_image(UiTex.gen(n))
	_tex[n] = t
	return t


## Fonts: head (Cinzel Bold), head_reg, head_black, body (Alegreya Sans Medium), body_reg, body_bold, body_italic.
static func font(kind := "body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var spec: Array = FONTS.get(kind, FONTS["body"])
	var main := _load_font("%s%s-latin-%s.woff2" % [FONT_DIR, spec[0], spec[1]])
	var ext := _load_font("%s%s-latin-ext-%s.woff2" % [FONT_DIR, spec[0], spec[1]])
	var f: Font = main
	if main and ext:
		var fv := FontVariation.new()
		fv.base_font = main
		fv.fallbacks = [ext]
		f = fv
	if f == null:
		f = ThemeDB.fallback_font
	_fonts[kind] = f
	return f


## A font with extra letter spacing (Cinzel headings look best slightly tracked).
static func font_spaced(kind: String, spacing: int) -> Font:
	var key := "%s@%d" % [kind, spacing]
	if _fonts.has(key):
		return _fonts[key]
	var fv := FontVariation.new()
	var base := font(kind)
	if base is FontVariation:
		fv.base_font = (base as FontVariation).base_font
		fv.fallbacks = base.fallbacks
	else:
		fv.base_font = base
	fv.spacing_glyph = spacing
	_fonts[key] = fv
	return fv


static func _load_font(path: String) -> FontFile:
	var f: FontFile = null
	if ResourceLoader.exists(path):
		f = load(path) as FontFile
	if f == null and FileAccess.file_exists(path):
		f = FontFile.new()
		if f.load_dynamic_font(path) != OK:
			f = null
	return f


# --- styleboxes -----------------------------------------------------------------------------------

## Nine-patch stylebox. m = texture margins [l, t, r, b] (or one value), cm = content margins.
static func sb(n: String, m, cm = null, tile := true, expand := 0.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex(n)
	var mm: Array = m if m is Array else [m, m, m, m]
	s.texture_margin_left = mm[0]; s.texture_margin_top = mm[1]
	s.texture_margin_right = mm[2]; s.texture_margin_bottom = mm[3]
	var cc: Array = mm
	if cm != null:
		cc = cm if cm is Array else [cm, cm, cm, cm]
	s.content_margin_left = cc[0]; s.content_margin_top = cc[1]
	s.content_margin_right = cc[2]; s.content_margin_bottom = cc[3]
	if tile:
		s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	if expand > 0.0:
		s.expand_margin_left = expand; s.expand_margin_right = expand
		s.expand_margin_top = expand; s.expand_margin_bottom = expand
	return s


static func panel_wood(cm = [64, 56, 64, 56]) -> StyleBoxTexture:
	return sb("panel_wood", 76, cm)


static func panel_parch(cm = 36) -> StyleBoxTexture:
	return sb("parchment", 40, cm)


static func panel_dark(cm = [26, 18, 26, 18]) -> StyleBoxTexture:
	return sb("panel_dark", 40, cm)


static func empty(cm = 0) -> StyleBoxEmpty:
	var s := StyleBoxEmpty.new()
	var cc: Array = cm if cm is Array else [cm, cm, cm, cm]
	s.content_margin_left = cc[0]; s.content_margin_top = cc[1]
	s.content_margin_right = cc[2]; s.content_margin_bottom = cc[3]
	return s


# --- theme ----------------------------------------------------------------------------------------

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 28

	# labels
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", SHADOW)
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_constant("shadow_outline_size", "Label", 4)
	t.set_constant("line_spacing", "Label", 2)
	_label_var(t, "InkLabel", font("body"), 28, INK, false)
	_label_var(t, "InkSoft", font("body_italic"), 24, INK_SOFT, false)
	_label_var(t, "InkHeading", font_spaced("head", 2), 40, INK, false)
	_label_var(t, "InkCaption", font_spaced("head", 4), 22, CRIMSON, false)
	_label_var(t, "Heading", font_spaced("head", 2), 44, GOLD_HI, true)
	_label_var(t, "Caption", font_spaced("head", 4), 22, GOLD, true)
	_label_var(t, "Small", font("body"), 23, TEXT, true)
	_label_var(t, "Counter", font_spaced("head", 1), 30, TEXT, true)
	t.set_color("font_outline_color", "Counter", Color(0.05, 0.03, 0.02, 0.9))
	t.set_constant("outline_size", "Counter", 6)

	# rich text (dialog, card)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("body_bold"))
	t.set_font("italics_font", "RichTextLabel", font("body_italic"))
	t.set_font_size("normal_font_size", "RichTextLabel", 30)
	t.set_font_size("bold_font_size", "RichTextLabel", 30)
	t.set_font_size("italics_font_size", "RichTextLabel", 30)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_constant("line_separation", "RichTextLabel", 4)
	t.set_stylebox("normal", "RichTextLabel", empty())
	t.set_stylebox("focus", "RichTextLabel", empty())

	# panels
	t.set_stylebox("panel", "Panel", panel_wood())
	t.set_stylebox("panel", "PanelContainer", panel_wood())
	t.set_type_variation("WoodPanel", "PanelContainer")
	t.set_stylebox("panel", "WoodPanel", panel_wood())
	t.set_type_variation("ParchPanel", "PanelContainer")
	t.set_stylebox("panel", "ParchPanel", panel_parch())
	t.set_type_variation("DarkPanel", "PanelContainer")
	t.set_stylebox("panel", "DarkPanel", panel_dark())
	t.set_type_variation("BarePanel", "PanelContainer")
	t.set_stylebox("panel", "BarePanel", empty())

	# standard buttons: dark wood plaque with a gold bevel
	var bm := [30, 26, 30, 26]
	var bc := [34, 12, 34, 14]
	t.set_stylebox("normal", "Button", sb("btn_normal", bm, bc))
	t.set_stylebox("hover", "Button", sb("btn_hover", bm, bc))
	t.set_stylebox("pressed", "Button", sb("btn_pressed", bm, bc))
	t.set_stylebox("hover_pressed", "Button", sb("btn_pressed", bm, bc))
	t.set_stylebox("disabled", "Button", sb("btn_disabled", bm, bc))
	t.set_stylebox("focus", "Button", sb("btn_focus", [54, 50, 54, 50], 0, true, 24))
	t.set_font("font", "Button", font_spaced("head", 1))
	t.set_font_size("font_size", "Button", 26)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD_HI)
	t.set_color("font_focus_color", "Button", GOLD_HI)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_hover_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", DISABLED)
	t.set_constant("h_separation", "Button", 12)

	# title / pause menu entries: text only, a gilded band when focused
	t.set_type_variation("TitleButton", "Button")
	var pm := [200, 14, 200, 14]
	var pc := [40, 10, 40, 12]
	t.set_stylebox("normal", "TitleButton", empty(pc))
	t.set_stylebox("disabled", "TitleButton", empty(pc))
	t.set_stylebox("hover", "TitleButton", sb("plaque", pm, pc))
	t.set_stylebox("pressed", "TitleButton", sb("plaque_pressed", pm, pc))
	t.set_stylebox("hover_pressed", "TitleButton", sb("plaque_pressed", pm, pc))
	t.set_stylebox("focus", "TitleButton", sb("plaque", pm, pc))
	t.set_font("font", "TitleButton", font_spaced("head", 3))
	t.set_font_size("font_size", "TitleButton", 34)
	t.set_color("font_color", "TitleButton", TEXT)
	t.set_color("font_hover_color", "TitleButton", GOLD_HI)
	t.set_color("font_focus_color", "TitleButton", GOLD_HI)
	t.set_color("font_pressed_color", "TitleButton", GOLD)
	t.set_color("font_hover_pressed_color", "TitleButton", GOLD)
	t.set_color("font_disabled_color", "TitleButton", Color(TEXT_DIM, 0.45))
	t.set_color("font_outline_color", "TitleButton", Color(0.04, 0.02, 0.01, 0.85))
	t.set_constant("outline_size", "TitleButton", 8)

	# dialog choices on parchment
	t.set_type_variation("ChoiceButton", "Button")
	var cm := [120, 10, 120, 10]
	var cc := [56, 8, 24, 10]
	t.set_stylebox("normal", "ChoiceButton", empty(cc))
	t.set_stylebox("hover", "ChoiceButton", sb("plaque_ink", cm, cc))
	t.set_stylebox("pressed", "ChoiceButton", sb("plaque_ink", cm, cc))
	t.set_stylebox("hover_pressed", "ChoiceButton", sb("plaque_ink", cm, cc))
	t.set_stylebox("focus", "ChoiceButton", sb("plaque_ink", cm, cc))
	t.set_font("font", "ChoiceButton", font("body"))
	t.set_font_size("font_size", "ChoiceButton", 29)
	t.set_color("font_color", "ChoiceButton", INK_SOFT)
	t.set_color("font_hover_color", "ChoiceButton", CRIMSON)
	t.set_color("font_focus_color", "ChoiceButton", CRIMSON)
	t.set_color("font_pressed_color", "ChoiceButton", CRIMSON)
	t.set_color("font_hover_pressed_color", "ChoiceButton", CRIMSON)

	# save slot cards
	t.set_type_variation("SlotCard", "Button")
	var sm := [40, 40, 40, 40]
	t.set_stylebox("normal", "SlotCard", sb("parchment", sm, 30))
	t.set_stylebox("hover", "SlotCard", sb("parchment", sm, 30))
	t.set_stylebox("pressed", "SlotCard", sb("parchment", sm, 30))
	t.set_stylebox("hover_pressed", "SlotCard", sb("parchment", sm, 30))
	t.set_stylebox("disabled", "SlotCard", sb("parchment", sm, 30))
	t.set_stylebox("focus", "SlotCard", sb("btn_focus", [54, 50, 54, 50], 0, true, 18))

	# sliders
	t.set_stylebox("slider", "HSlider", sb("slider_track", [14, 13, 14, 13], [0, 13, 0, 13], false))
	t.set_stylebox("grabber_area", "HSlider", sb("slider_fill", [14, 13, 14, 13], [0, 13, 0, 13], false))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb("slider_fill", [14, 13, 14, 13], [0, 13, 0, 13], false))
	t.set_icon("grabber", "HSlider", tex("grabber"))
	t.set_icon("grabber_highlight", "HSlider", tex("grabber_hl"))
	t.set_icon("grabber_disabled", "HSlider", tex("grabber"))
	t.set_stylebox("focus", "HSlider", empty())

	# scroll bars (thin gold)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(GOLD_DK, 0.8)
	grab.set_corner_radius_all(4)
	grab.content_margin_left = 6; grab.content_margin_right = 6
	var grab_hl := grab.duplicate() as StyleBoxFlat
	grab_hl.bg_color = GOLD
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0.06, 0.03, 0.25)
	track.set_corner_radius_all(4)
	track.content_margin_left = 6; track.content_margin_right = 6
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_hl)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_hl)
	t.set_stylebox("scroll", "VScrollBar", track)

	# tooltips
	t.set_stylebox("panel", "TooltipPanel", panel_dark([16, 10, 16, 10]))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 22)

	_theme = t
	return t


static func _label_var(t: Theme, name: String, f: Font, size: int, col: Color, shadow: bool) -> void:
	t.set_type_variation(name, "Label")
	t.set_font("font", name, f)
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, col)
	t.set_color("font_shadow_color", name, SHADOW if shadow else Color(0, 0, 0, 0))


# --- shared materials -----------------------------------------------------------------------------

const GOLD_SHADER := """
shader_type canvas_item;
// Gold-leaf text: fills (white font colour) get a burnished gradient; outlines/shadows keep their colour.
uniform vec4 top_color : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform vec4 mid_color : source_color = vec4(0.91, 0.72, 0.33, 1.0);
uniform vec4 low_color : source_color = vec4(0.52, 0.33, 0.1, 1.0);
uniform float top_y = 0.0;
uniform float height = 100.0;
uniform float shimmer = 1.0;
varying vec2 lp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { lp = VERTEX; }
void fragment() {
	vec4 c = COLOR;
	float fill = smoothstep(0.35, 0.75, (c.r + c.g + c.b) / 3.0);
	float t = clamp((lp.y - top_y) / max(height, 1.0), 0.0, 1.0);
	vec3 g = t < 0.5 ? mix(top_color.rgb, mid_color.rgb, t * 2.0) : mix(mid_color.rgb, low_color.rgb, (t - 0.5) * 2.0);
	// horizontal burnish line just under the middle and fine leaf grain
	g += vec3(0.25, 0.2, 0.1) * exp(-pow((t - 0.42) * 9.0, 2.0));
	g *= 0.93 + 0.12 * hash(floor(lp / 2.0));
	// slow travelling glint
	float sweep = fract(TIME * 0.07) * 3.0 - 1.0;
	float gl = exp(-pow((lp.x / 900.0 - sweep - t * 0.25) * 9.0, 2.0)) * shimmer;
	g = mix(g, vec3(1.0, 0.97, 0.86), gl * 0.55);
	c.rgb = mix(c.rgb, g, fill);
	COLOR = c;
}
"""

const BLUR_SHADER := """
shader_type canvas_item;
// Darkened, softened copy of the screen behind menus.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 2.5;
uniform float dim = 0.55;
uniform vec4 tint : source_color = vec4(0.06, 0.035, 0.02, 1.0);
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, blur).rgb;
	vec2 q = SCREEN_UV - 0.5;
	float vig = smoothstep(0.85, 0.2, length(q * vec2(1.0, 0.8)));
	c = mix(tint.rgb, c, (1.0 - dim) * (0.55 + 0.45 * vig));
	COLOR = vec4(c, COLOR.a);
}
"""

const DISC_SHADER := """
shader_type canvas_item;
// Round mask (minimap content).
uniform float radius = 0.5;
uniform float zoom = 1.0;
uniform vec2 center = vec2(0.5);
void fragment() {
	vec2 uv = (UV - 0.5) / zoom + center;
	vec4 c = texture(TEXTURE, uv) * COLOR;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) c = vec4(0.1, 0.07, 0.045, 1.0);
	float d = length(UV - 0.5);
	c.a *= smoothstep(radius, radius - 0.006, d);
	COLOR = c;
}
"""


static func material(kind: String) -> ShaderMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var sh := Shader.new()
	match kind:
		"gold": sh.code = GOLD_SHADER
		"blur": sh.code = BLUR_SHADER
		"disc": sh.code = DISC_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	_mats[kind] = m
	return m


## A fresh gold-leaf material for a label of the given text height.
static func gold_material(text_top: float, text_height: float, shimmer := 1.0) -> ShaderMaterial:
	var m := material("gold").duplicate() as ShaderMaterial
	m.set_shader_parameter("top_y", text_top)
	m.set_shader_parameter("height", text_height)
	m.set_shader_parameter("shimmer", shimmer)
	return m


# --- helpers --------------------------------------------------------------------------------------

## Label with a theme type variation.
static func label(text: String, variation := "", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func tex_rect(n: String, size: Vector2, stretch := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(n)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = stretch
	r.custom_minimum_size = size
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func nine(n: String, m: Array, size := Vector2.ZERO) -> NinePatchRect:
	var r := NinePatchRect.new()
	r.texture = tex(n)
	r.patch_margin_left = m[0]; r.patch_margin_top = m[1]; r.patch_margin_right = m[2]; r.patch_margin_bottom = m[3]
	r.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size != Vector2.ZERO:
		r.size = size
		r.custom_minimum_size = size
	return r


## Presses a wax seal onto a panel as a free overlay (not part of the container layout).
## anchor: point of the panel (0..1), offset: seal centre relative to that point.
static func seal_on(panel: Control, size: float, anchor: Vector2, offset: Vector2, rot := 0.0) -> TextureRect:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(layer)
	var seal := tex_rect("seal", Vector2(size, size))
	seal.anchor_left = anchor.x; seal.anchor_right = anchor.x
	seal.anchor_top = anchor.y; seal.anchor_bottom = anchor.y
	seal.offset_left = offset.x - size * 0.5; seal.offset_right = offset.x + size * 0.5
	seal.offset_top = offset.y - size * 0.5; seal.offset_bottom = offset.y + size * 0.5
	seal.pivot_offset = Vector2(size, size) * 0.5
	seal.rotation = rot
	layer.add_child(seal)
	return seal


## Makes hovering with the mouse move the keyboard/pad focus, so there is only one highlight.
static func hover_focus(root: Node) -> void:
	for c in root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and not ctl.has_meta("_hover_focus"):
			ctl.set_meta("_hover_focus", true)
			ctl.mouse_entered.connect(func() -> void: _hover(ctl))


static func _hover(c: Control) -> void:
	if c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled):
		c.grab_focus()


## Roman numerals for chapter / slot numbers.
static func roman(n: int) -> String:
	var vals := [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
	var syms := ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
	var s := ""
	for i in vals.size():
		while n >= vals[i]:
			s += syms[i]
			n -= vals[i]
	return s


## Makes sure menus work with a controller: A confirms (ui_accept), B cancels (ui_cancel). Godot's default
## ui_accept has no pad button. Also creates the game actions (Controls) if the autoload has not yet.
static func ensure_input() -> void:
	Controls.ensure_actions()
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var has := false
		for e in InputMap.action_get_events(pair[0]):
			if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == pair[1]:
				has = true
		if not has:
			var j := InputEventJoypadButton.new()
			j.button_index = pair[1]
			InputMap.action_add_event(pair[0], j)


## Loads the UI translations if the project does not register them yet (integration safety net).
static func ensure_translations() -> void:
	ensure_input()
	if TranslationServer.translate("UI_NEW_GAME") != "UI_NEW_GAME":
		return
	for loc in ["de", "en"]:
		var p := "res://i18n/ui.%s.translation" % loc
		if ResourceLoader.exists(p):
			var tr_res := load(p) as Translation
			if tr_res:
				TranslationServer.add_translation(tr_res)
