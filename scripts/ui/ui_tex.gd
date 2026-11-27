class_name UiTex
extends RefCounted
## Procedural textures of the medieval UI (parchment, dark wood and wrought iron, gold leaf, wax).
## Baked to res://assets/ui/*.png by tools/ui_bake.gd; UiTheme.tex() loads them (or generates on the fly).

const DIR := "res://assets/ui/"
const NAMES := [
	"parchment", "panel_wood", "panel_dark", "btn_normal", "btn_hover", "btn_pressed", "btn_disabled", "btn_focus",
	"plaque", "plaque_pressed", "plaque_ink", "ribbon", "divider_line", "divider_center", "seal", "rivet", "coin",
	"key", "heart_0", "heart_1", "heart_2", "heart_3", "heart_4", "slot", "minimap_frame", "portrait_frame",
	"ember", "slider_track", "slider_fill", "grabber", "grabber_hl", "initial", "cross", "smudge",
]

# palette
const PARCH_HI := Color("f1e4c3")
const PARCH := Color("e2cc9c")
const PARCH_LO := Color("c9a874")
const PARCH_BURN := Color("7a4a22")
const INK := Color("2a1a10")
const GOLD := Color("c99a3e")
const GOLD_HI := Color("fff1b8")
const GOLD_LO := Color("6e4c1c")
const IRON := Color("54555c")
const IRON_HI := Color("d8dce6")
const WOOD_DK := Color("1e120b")
const WOOD := Color("3e2617")
const WOOD_HI := Color("6a4227")
const CRIMSON := Color("8f1a17")
const CRIMSON_DK := Color("4e0b0b")
const WAX := Color("9c1b17")


static func bake_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for n in NAMES:
		var t := Time.get_ticks_msec()
		gen(n).save_png(ProjectSettings.globalize_path(DIR + n + ".png"))
		print("baked ", n, " ", Time.get_ticks_msec() - t, " ms")


static func gen(n: String) -> Image:
	match n:
		"parchment": return parchment(512, 40, 3)
		"panel_wood": return panel_wood()
		"panel_dark": return panel_dark()
		"btn_normal": return button(0)
		"btn_hover": return button(1)
		"btn_pressed": return button(2)
		"btn_disabled": return button(3)
		"btn_focus": return button_focus()
		"plaque": return plaque(false)
		"plaque_pressed": return plaque(true)
		"plaque_ink": return plaque_ink()
		"ribbon": return ribbon()
		"divider_line": return divider_line()
		"divider_center": return divider_center()
		"seal": return seal()
		"rivet": return rivet()
		"coin": return coin()
		"key": return key()
		"heart_0": return heart(0)
		"heart_1": return heart(1)
		"heart_2": return heart(2)
		"heart_3": return heart(3)
		"heart_4": return heart(4)
		"slot": return slot()
		"minimap_frame": return minimap_frame()
		"portrait_frame": return portrait_frame()
		"ember": return ember()
		"slider_track": return slider(false)
		"slider_fill": return slider(true)
		"grabber": return grabber(false)
		"grabber_hl": return grabber(true)
		"initial": return initial()
		"cross": return cross()
		"smudge": return smudge()
	push_error("UiTex: unknown texture " + n)
	return Image.create(4, 4, false, Image.FORMAT_RGBA8)


# --- shared materials ---------------------------------------------------------------------------

class ParchNoise:
	var p: int
	var lo: PackedFloat32Array
	var mid: PackedFloat32Array
	var fine: PackedFloat32Array
	var fib: PackedFloat32Array
	func _init(period: int, seed: int) -> void:
		p = period
		lo = UiCanvas.noise(period, period, 2.0 / period, 2, seed)
		mid = UiCanvas.noise(period, period, 6.0 / period, 3, seed + 7)
		fine = UiCanvas.noise(period, period, 0.5, 2, seed + 13)
		fib = UiCanvas.noise(maxi(period / 6, 8), period, 0.35, 2, seed + 21)


## Parchment colour at texture pixel (x, y); coordinates are wrapped with the nine-patch period.
static func parch_col(pn: ParchNoise, u: int, v: int) -> Color:
	var lo := UiCanvas.samp(pn.lo, pn.p, pn.p, u, v)
	var mid := UiCanvas.samp(pn.mid, pn.p, pn.p, u, v)
	var fine := pn.fine[posmod(v, pn.p) * pn.p + posmod(u, pn.p)]
	var fib := UiCanvas.samp(pn.fib, maxi(pn.p / 6, 8), pn.p, u / 6.0, v)
	var c := PARCH_HI.lerp(PARCH, clampf(lo * 1.1 - 0.05, 0.0, 1.0) * 0.55)
	c = c.lerp(PARCH_LO, smoothstep(0.62, 0.95, mid) * 0.16)
	# faint stains (rings)
	var ring := absf(mid - 0.7)
	c = c.lerp(PARCH_LO.darkened(0.1), (1.0 - smoothstep(0.0, 0.02, ring)) * 0.08)
	c = c.darkened((fine - 0.5) * 0.07 + (fib - 0.5) * 0.09)
	c.a = 1.0
	return c


## Dark wood along a direction: u = along the grain, v = across.
static func wood_col(n: PackedFloat32Array, np: int, u: float, v: float, tone := 0.0) -> Color:
	var g := UiCanvas.samp(n, np, 64, u / 5.0, v * 0.8)
	var g2 := UiCanvas.samp(n, np, 64, u / 5.0 + 17.0, v * 3.0)
	var ring := 0.5 + 0.5 * sin(v * 0.55 + g * 11.0)
	var c := WOOD_DK.lerp(WOOD, ring * 0.65 + g2 * 0.35)
	c = c.lerp(WOOD_HI, smoothstep(0.78, 1.0, ring * g2 + tone) * 0.45)
	c.a = 1.0
	return c


# --- parchment -----------------------------------------------------------------------------------

## Deckled, edge-burned parchment sheet. S = size, m = nine-patch margin.
static func parchment(S: int, m: int, seed: int) -> Image:
	var cv := UiCanvas.new(S, S)
	var P := S - 2 * m
	var pn := ParchNoise.new(P, seed)
	var edge := UiCanvas.noise(P, 4, 0.06, 3, seed + 31)
	for y in S:
		for x in S:
			var u := x - m; var v := y - m
			var c := parch_col(pn, u, v)
			# distance into the sheet with a ragged edge
			var dx := mini(x, S - 1 - x); var dy := mini(y, S - 1 - y)
			var ex := UiCanvas.samp(edge, P, 4, v, 1.0) if dx < dy else UiCanvas.samp(edge, P, 4, u, 2.0)
			var d := float(mini(dx, dy))
			# rounded corners
			if dx < 12 and dy < 12:
				d = 12.0 - Vector2(12 - dx, 12 - dy).length()
			d -= 3.0 + ex * 5.0
			var a := clampf(d + 0.5, 0.0, 1.0)
			var burn := 1.0 - smoothstep(0.0, 22.0, d + ex * 6.0)
			c = c.lerp(PARCH_LO, smoothstep(0.0, 1.0, 1.0 - smoothstep(0.0, 34.0, d)) * 0.5)
			c = c.lerp(PARCH_BURN, pow(burn, 1.6) * 0.75)
			c = c.lerp(Color("3a200e"), (1.0 - smoothstep(0.0, 2.5, d)) * 0.8)
			c.a = a
			cv.set_c(x, y, c)
	return cv.image()


# --- framed parchment (dark wood, gold bead, iron corner brackets) --------------------------------

static func panel_wood() -> Image:
	var S := 512; var m := 76; var T := 30
	var P := S - 2 * m
	var cv := UiCanvas.new(S, S)
	var pn := ParchNoise.new(P, 5)
	var wn := UiCanvas.noise(P / 5, 64, 0.11, 3, 11)
	var pat := UiCanvas.noise(P, P, 0.08, 3, 19)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	var kind := PackedInt32Array(); kind.resize(S * S)  # 0 parch, 1 wood, 2 gold, 3 iron
	for y in S:
		for x in S:
			var dx := mini(x, S - 1 - x); var dy := mini(y, S - 1 - y)
			var d := mini(dx, dy)
			var hh := 0.0; var k := 0
			if d < T:
				k = 1
				var v := float(d)
				hh = 6.0 * smoothstep(0.0, 7.0, v) - 1.5 * smoothstep(9.0, 18.0, v) + 0.5 * smoothstep(20.0, 22.0, v)
				if v >= T - 7 and v < T - 2:
					k = 2
					hh = 4.5 + sin((v - (T - 7)) / 5.0 * PI) * 2.0
				elif v >= T - 2:
					hh = 2.0 - (v - (T - 2)) * 1.2
			# iron bracket in each corner (mirrored)
			var q := Vector2(dx, dy)
			var sb := minf(UiCanvas.sd_box(q - Vector2(36, 17), Vector2(33, 14), 4), UiCanvas.sd_box(q - Vector2(17, 36), Vector2(14, 33), 4))
			sb = minf(sb, (q - Vector2(62, 17)).length() - 11.0)
			sb = minf(sb, (q - Vector2(17, 62)).length() - 11.0)
			sb = minf(sb, UiCanvas.sd_box(q - Vector2(20, 20), Vector2(17, 17), 5))
			if sb < 0.6:
				var a := UiCanvas.cov(sb)
				var ih := 3.5 + 6.0 + clampf(-sb, 0.0, 2.0) * 0.8
				# engraved groove inside the bracket
				if sb < -4.0 and sb > -5.6:
					ih -= 1.0
				for r: Vector2 in [Vector2(14, 14), Vector2(62, 17), Vector2(17, 62), Vector2(40, 17), Vector2(17, 40)]:
					var rd := (q - r).length()
					if rd < 4.6:
						ih += sqrt(1.0 - (rd / 4.6) * (rd / 4.6)) * 3.0
				hh = lerpf(hh, ih, a)
				if a > 0.5:
					k = 3
			hb[y * S + x] = hh
			kind[y * S + x] = k
	for y in S:
		for x in S:
			var dx := mini(x, S - 1 - x); var dy := mini(y, S - 1 - y)
			var d := mini(dx, dy)
			var k := kind[y * S + x]
			var lit := UiCanvas.light_at(hb, S, S, x, y, 0.9, 30.0)
			var c: Color
			if k == 0:
				c = parch_col(pn, x - m, y - m)
				var sh := 1.0 - smoothstep(0.0, 16.0, float(d - T))
				c = c.lerp(PARCH_BURN, sh * 0.45).darkened(sh * 0.35)
			elif k == 1:
				var horiz := dy <= dx
				var u := float(x - m) if horiz else float(y - m)
				c = wood_col(wn, P / 5, u, float(d) + (0.0 if horiz else 9.0))
				c = c * (0.55 + lit.x * 0.75) + Color(1, 0.85, 0.6) * lit.y * 0.12
				if d == 0:
					c = c.darkened(0.6)
			elif k == 2:
				var pt := UiCanvas.samp(pat, P, P, x - m, y - m)
				c = UiCanvas.metal(GOLD.lerp(GOLD_LO, pt * 0.35), GOLD_HI, lit, 0.3)
			else:
				var pt := UiCanvas.samp(pat, P, P, x - m, y - m)
				c = UiCanvas.metal(IRON.lerp(Color("2c2a2a"), pt * 0.6), IRON_HI, lit, 0.32)
				c = c.lerp(Color("5a3a22"), smoothstep(0.65, 0.9, pt) * 0.35)  # a little rust
			c.a = 1.0
			cv.set_c(x, y, c)
	return cv.image()


# --- dark panel (stained leather, iron rim, rivets) ------------------------------------------------

static func panel_dark() -> Image:
	var S := 192; var m := 40; var T := 8
	var P := S - 2 * m
	var cv := UiCanvas.new(S, S)
	var n1 := UiCanvas.noise(P, P, 0.05, 4, 41)
	var n2 := UiCanvas.noise(P, P, 0.4, 2, 43)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	for y in S:
		for x in S:
			var dx := mini(x, S - 1 - x); var dy := mini(y, S - 1 - y)
			var d := float(mini(dx, dy))
			if dx < 6 and dy < 6:
				d = 6.0 - Vector2(6 - dx, 6 - dy).length()
			var hh := 0.0
			if d < T:
				hh = 4.0 * sin(clampf(d / T, 0.0, 1.0) * PI * 0.85)
			var q := Vector2(dx, dy)
			var rd := (q - Vector2(14, 14)).length()
			if rd < 5.0:
				hh = maxf(hh, 3.0 + sqrt(1.0 - (rd / 5.0) * (rd / 5.0)) * 3.0)
			hb[y * S + x] = hh
	for y in S:
		for x in S:
			var dx := mini(x, S - 1 - x); var dy := mini(y, S - 1 - y)
			var d := float(mini(dx, dy))
			if dx < 6 and dy < 6:
				d = 6.0 - Vector2(6 - dx, 6 - dy).length()
			var a := clampf(d + 0.5, 0.0, 1.0)
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.0, 26.0)
			var u := x - m; var v := y - m
			var nn := UiCanvas.samp(n1, P, P, u, v)
			var ff := n2[posmod(v, P) * P + posmod(u, P)]
			var c := Color("241811").lerp(Color("35241a"), nn).darkened((ff - 0.5) * 0.25)
			var sh := 1.0 - smoothstep(0.0, 14.0, d - T)
			c = c.darkened(sh * 0.45)
			if d >= T + 2.0 and d < T + 3.5:
				c = c.lerp(GOLD.darkened(0.15), 0.75)
			var rd := (Vector2(dx, dy) - Vector2(14, 14)).length()
			if d < T or rd < 5.0:
				c = UiCanvas.metal(IRON.darkened(0.1), IRON_HI, lit, 0.3)
				if d < 1.0:
					c = c.darkened(0.5)
			c.a = a
			cv.set_c(x, y, c)
	return cv.image()


# --- buttons ----------------------------------------------------------------------------------------

## state 0 normal, 1 hover, 2 pressed, 3 disabled. 256x72, nine-patch margins 30/26.
static func button(state: int) -> Image:
	var W := 256; var H := 72; var mx := 30
	var P := W - 2 * mx
	var cv := UiCanvas.new(W, H)
	var wn := UiCanvas.noise(P / 5, 64, 0.12, 3, 61)
	var hb := PackedFloat32Array(); hb.resize(W * H)
	var c0 := Vector2(W, H) * 0.5
	var half := Vector2(W * 0.5 - 4, H * 0.5 - 4)
	for y in H:
		for x in W:
			var d := UiCanvas.sd_box(Vector2(x + 0.5, y + 0.5) - c0, half, 7)
			var hh := 0.0
			if d < 0:
				hh = clampf(-d, 0.0, 3.0) * 1.2
				if d < -3.0:
					hh = 3.6 - smoothstep(3.0, 5.0, -d) * 1.6
				if state == 2:
					hh = 1.0 + clampf(-d, 0.0, 2.0) * 0.4
			hb[y * W + x] = hh
	var gold := GOLD.darkened(0.12)
	var tone := 0.0
	match state:
		1: gold = GOLD.lightened(0.15); tone = 0.12
		2: gold = GOLD.darkened(0.25); tone = -0.15
		3: gold = Color("6b6158"); tone = -0.2
	for y in H:
		for x in W:
			var d := UiCanvas.sd_box(Vector2(x + 0.5, y + 0.5) - c0, half, 7)
			if d > 1.0:
				continue
			var lit := UiCanvas.light_at(hb, W, H, x, y, 1.0, 30.0)
			var c: Color
			if d > -3.2:
				c = UiCanvas.metal(gold, GOLD_HI if state != 3 else Color("a8a098"), lit, 0.35)
				if d > -0.6:
					c = c.darkened(0.45)
			else:
				var w := wood_col(wn, P / 5, float(x - mx), float(y) * 0.6, tone)
				var vy := float(y) / H
				w = w.lightened(0.10 * (1.0 - vy) + tone * 0.6) if tone >= 0 else w.darkened(-tone)
				if state == 3:
					var g := w.get_luminance()
					w = Color(g, g * 0.95, g * 0.9)
				# inner shadow below the bevel
				var sh := 1.0 - smoothstep(3.0, 9.0, -d)
				w = w.darkened(sh * 0.4)
				if state == 2:
					w = w.darkened((1.0 - smoothstep(0.0, 0.5, vy)) * 0.3)
				if state == 1:
					# warm inner glow
					var g2 := 1.0 - absf(vy - 0.55) * 1.6
					w = w.lerp(Color("8a5424"), clampf(g2, 0.0, 1.0) * 0.18)
				c = w
				# gold end bars
				var ex := mini(x, W - 1 - x)
				if ex >= 11 and ex < 13 and state != 3:
					c = c.lerp(gold, 0.55)
			c.a = UiCanvas.cov(d)
			cv.set_c(x, y, c)
	return cv.image()


## Gold glow ring for focused buttons (texture inset 24 px; use expand margins of 24).
static func button_focus() -> Image:
	var I := 24
	var W := 256 + I * 2; var H := 72 + I * 2
	var cv := UiCanvas.new(W, H)
	var c0 := Vector2(W, H) * 0.5
	var half := Vector2(128 - 4, 36 - 4)
	for y in H:
		for x in W:
			var d := UiCanvas.sd_box(Vector2(x + 0.5, y + 0.5) - c0, half, 7)
			var a := 0.0
			var col := Color("ffcf6a")
			if d > 0:
				a = exp(-d / 6.5) * 0.75
			else:
				a = exp(d / 3.0) * 0.35
			var rim := 1.0 - smoothstep(0.6, 2.0, absf(d + 0.8))
			col = col.lerp(GOLD_HI, rim)
			a = maxf(a, rim)
			cv.set_c(x, y, Color(col, a))
	return cv.image()


## Title-menu highlight: a dark band with gold hairlines fading out at both ends. 640x84, margins 200/14.
static func plaque(pressed: bool) -> Image:
	var W := 640; var H := 84
	var cv := UiCanvas.new(W, H)
	for y in H:
		for x in W:
			var ex := float(mini(x, W - 1 - x))
			var fade := smoothstep(0.0, 190.0, ex)
			var c := Color(0.05, 0.025, 0.015, 0.0)
			if y >= 12 and y < H - 12:
				var vy := absf((y - H * 0.5) / (H * 0.5 - 12))
				c.a = (0.72 - vy * 0.18) * fade
				var warm := (1.0 - vy) * (1.0 - absf(ex / (W * 0.5) - 1.0)) * 0.0
				c = c.lerp(Color(0.45, 0.22, 0.06, c.a), 0.25 * (1.0 - vy) * fade + warm)
				if pressed:
					c.a = minf(c.a * 1.2, 0.9)
			cv.set_c(x, y, c)
			var line_a := 0.0
			for ly: int in [10, H - 11]:
				var dd := absf(y + 0.5 - (ly + 0.5))
				line_a = maxf(line_a, 1.0 - smoothstep(0.3, 1.3, dd))
			if line_a > 0.0:
				var la := line_a * smoothstep(0.0, 170.0, ex) * 0.95
				cv.over(x, y, Color(GOLD.lerp(GOLD_HI, 0.35 * fade), la))
	return cv.image()


## Choice highlight on parchment: warm translucent band with a crimson hairline. 512x60, margins 120/10.
static func plaque_ink() -> Image:
	var W := 512; var H := 60
	var cv := UiCanvas.new(W, H)
	for y in H:
		for x in W:
			var ex := float(mini(x, W - 1 - x))
			var fade := smoothstep(0.0, 120.0, ex)
			var vy := absf((y + 0.5 - H * 0.5) / (H * 0.5))
			var c := Color(0.55, 0.25, 0.08, (0.26 - vy * 0.12) * fade)
			if y >= H - 4 and y < H - 2:
				c = Color(CRIMSON, 0.7 * smoothstep(0.0, 160.0, ex))
			cv.set_c(x, y, c)
	return cv.image()


# --- crimson ribbon banner (name plates, headings) ----------------------------------------------------

static func ribbon() -> Image:
	var W := 512; var H := 104; var mx := 72
	var P := W - 2 * mx
	var cv := UiCanvas.new(W, H)
	var weave := UiCanvas.noise(P, 32, 0.5, 2, 71)
	var top := 16.0; var bot := 88.0
	for y in H:
		for x in W:
			var ex := float(mini(x, W - 1 - x))
			# swallowtail: notch at the far ends
			var vy := (y + 0.5 - (top + bot) * 0.5) / ((bot - top) * 0.5)
			var notch := 4.0 + 20.0 * (1.0 - absf(vy))
			var d := minf(minf(y + 0.5 - top, bot - y - 0.5), ex - notch)
			if d < -1.0:
				continue
			var n := weave[posmod(y, 32) * P + posmod(x - mx, P)]
			var c := CRIMSON.lerp(Color("b02a22"), 0.5 - vy * 0.5).darkened(absf(vy) * 0.35 + (n - 0.5) * 0.12)
			# fold shading near the tails
			var fold := smoothstep(52.0, 70.0, ex)
			c = c.darkened((1.0 - fold) * 0.35)
			if ex > 56.0 and ex < 64.0:
				c = c.darkened(0.35 * (1.0 - absf(ex - 60.0) / 4.0))
			# gold embroidered edges
			var gy := minf(absf(y + 0.5 - (top + 5.0)), absf(y + 0.5 - (bot - 5.0)))
			if gy < 1.6 and ex > 30.0:
				var stitch := 0.75 + 0.25 * sin(x * 1.3)
				c = c.lerp(GOLD.lerp(GOLD_HI, 0.25), (1.0 - smoothstep(0.6, 1.6, gy)) * stitch)
			c = c.darkened((1.0 - smoothstep(0.0, 2.0, d)) * 0.4)
			c.a = clampf(d + 0.8, 0.0, 1.0)
			cv.set_c(x, y, c)
	cv.drop_shadow(0, 4, 4, 0.55)
	return cv.image()


# --- dividers ---------------------------------------------------------------------------------------

## Tapered gold rule: thin at the left, ~4 px at the right end (where the centre ornament sits).
static func divider_line() -> Image:
	var W := 512; var H := 24
	var cv := UiCanvas.new(W, H)
	for y in H:
		for x in W:
			var t := float(x) / W
			var th := 0.6 + 2.4 * pow(t, 1.3)
			var d := absf(y + 0.5 - 12.0) - th * 0.5
			var a := UiCanvas.cov(d, 0.6) * smoothstep(0.0, 0.25, t)
			var d2 := absf(y + 0.5 - 17.5) - 0.5
			var a2 := UiCanvas.cov(d2, 0.6) * smoothstep(0.45, 0.85, t) * 0.7
			var col := GOLD_HI.lerp(GOLD, clampf((y - 10.5) / 3.0, 0.0, 1.0))
			cv.over(x, y, Color(col, a))
			cv.over(x, y, Color(GOLD, a2))
	cv.drop_shadow(0, 1, 1, 0.6)
	return cv.image()


static func divider_center() -> Image:
	var W := 192; var H := 56
	var cv := UiCanvas.new(W, H)
	var hb := PackedFloat32Array(); hb.resize(W * H)
	var al := PackedFloat32Array(); al.resize(W * H)
	var red := PackedFloat32Array(); red.resize(W * H)
	var c := Vector2(96, 28)
	var cr := UiCanvas.pattee_poly(c, 9.5, 0.2, 0.46, 0.8)
	for y in H:
		for x in W:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := p - c
			var dl := absf(q.x) + absf(q.y) * 1.25 - 21.0
			var d := dl
			d = minf(d, (Vector2(absf(q.x), q.y) - Vector2(33, 0)).length() - 4.5)
			d = minf(d, absf(Vector2(absf(q.x), q.y).x - 47.0) + absf(q.y) * 1.3 - 5.5)
			d = minf(d, UiCanvas.sd_box(Vector2(absf(q.x) - 74.0, q.y), Vector2(22, 1.6), 1.0))
			# scroll curls above / below the lozenge
			var cq := Vector2(absf(q.x) - 22.0, absf(q.y) - 7.0)
			d = minf(d, absf(cq.length() - 6.0) - 1.1 if cq.x > -2.0 else 99.0)
			var hh := 0.0
			if d < 0.0:
				hh = clampf(-d, 0.0, 2.5)
			var dc := UiCanvas.sd_poly(p, cr)
			var inner := dl < -3.0
			if inner:
				hh = 1.0
				if dc < 0.0:
					hh = 1.0 + clampf(-dc, 0.0, 1.5)
			hb[y * W + x] = hh
			al[y * W + x] = UiCanvas.cov(d)
			red[y * W + x] = 1.0 if (inner and dc >= 0.0) else 0.0
	for y in H:
		for x in W:
			var a := al[y * W + x]
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, W, H, x, y, 1.4, 22.0)
			var col := UiCanvas.metal(GOLD, GOLD_HI, lit, 0.4)
			if red[y * W + x] > 0.5:
				col = UiCanvas.metal(CRIMSON, Color("ff9c8a"), lit, 0.5)
			cv.set_c(x, y, Color(col, a))
	cv.drop_shadow(0, 1, 1, 0.6)
	return cv.image()


# --- wax seal ----------------------------------------------------------------------------------------

static func seal() -> Image:
	var S := 192
	var cv := UiCanvas.new(S, S)
	var c := Vector2(96, 92)
	var en := UiCanvas.noise(256, 4, 0.03, 3, 81)
	var sn := UiCanvas.noise(S, S, 0.09, 3, 83)
	var cr := UiCanvas.pattee_poly(c, 30.0)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	var al := PackedFloat32Array(); al.resize(S * S)
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var r := p.length()
			var ang := atan2(p.y, p.x)
			var R := 66.0 + (UiCanvas.samp(en, 256, 4, (ang + PI) / TAU * 256.0, 1.0) - 0.5) * 22.0
			var d := r - R
			var a := UiCanvas.cov(d)
			al[y * S + x] = a
			if a <= 0.0:
				continue
			var hh := 10.0 * smoothstep(0.0, 14.0, -d)
			# pressed stamp: lower field with a raised ring and cross
			var field := smoothstep(52.0, 49.0, r)
			hh -= field * 3.0
			var ring := 1.0 - smoothstep(1.2, 2.6, absf(r - 44.0))
			hh += ring * 2.2
			var beads := 0.0
			var bang := fposmod(ang + PI, TAU / 28.0) - TAU / 56.0
			var bp := Vector2(bang * 48.5, r - 48.5)
			if bp.length() < 2.3 and r < 51.0:
				beads = sqrt(1.0 - bp.length_squared() / (2.3 * 2.3)) * 1.6
			hh += beads
			var dc := UiCanvas.sd_poly(Vector2(x + 0.5, y + 0.5), cr)
			hh += smoothstep(1.0, -1.5, dc) * 2.6
			hh += (UiCanvas.samp(sn, S, S, x, y) - 0.5) * 0.8
			hb[y * S + x] = hh
	for y in S:
		for x in S:
			var a := al[y * S + x]
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 0.75, 40.0)
			var col := WAX * (0.35 + lit.x * 0.85)
			col = col.lerp(Color("ffb0a0"), clampf(lit.y * 0.7, 0.0, 1.0))
			cv.set_c(x, y, Color(col, a))
	cv.drop_shadow(2, 4, 4, 0.6)
	return cv.image()


# --- small metal pieces ----------------------------------------------------------------------------

static func rivet() -> Image:
	var S := 32
	var cv := UiCanvas.new(S, S)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	for y in S:
		for x in S:
			var r := Vector2(x + 0.5 - 15.0, y + 0.5 - 15.0).length()
			hb[y * S + x] = sqrt(maxf(0.0, 1.0 - (r / 9.0) * (r / 9.0))) * 6.0
	for y in S:
		for x in S:
			var r := Vector2(x + 0.5 - 15.0, y + 0.5 - 15.0).length()
			var a := UiCanvas.cov(r - 9.0)
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.0, 26.0)
			cv.set_c(x, y, Color(UiCanvas.metal(IRON, IRON_HI, lit, 0.3), a))
	cv.drop_shadow(1, 2, 2, 0.7)
	return cv.image()


static func coin() -> Image:
	var S := 96
	var cv := UiCanvas.new(S, S)
	var c := Vector2(47, 46)
	var cr := UiCanvas.pattee_poly(c, 19.0)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var r := (p - c).length()
			var hh := 0.0
			if r < 40.0:
				hh = 3.0 + 3.0 * (1.0 - smoothstep(0.0, 4.0, absf(r - 36.0)))
				hh -= smoothstep(33.0, 31.0, r) * 1.0
				hh += smoothstep(1.0, -1.0, UiCanvas.sd_poly(p, cr)) * 2.2
				var ang := atan2(p.y - c.y, p.x - c.x)
				var bp := Vector2((fposmod(ang, TAU / 20.0) - TAU / 40.0) * 28.0, r - 28.0)
				if bp.length() < 1.8:
					hh += 1.2
			hb[y * S + x] = hh
	for y in S:
		for x in S:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := UiCanvas.cov(r - 40.0)
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.1, 18.0)
			var col := UiCanvas.metal(Color("d9a53c"), GOLD_HI, lit, 0.45)
			if r > 39.0:
				col = col.darkened(0.4)
			cv.set_c(x, y, Color(col, a))
	cv.drop_shadow(2, 3, 3, 0.7)
	return cv.image()


static func key() -> Image:
	var S := 96
	var cv := UiCanvas.new(S, S)
	var c := Vector2(48, 48)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	var al := PackedFloat32Array(); al.resize(S * S)
	for y in S:
		for x in S:
			var q := (Vector2(x + 0.5, y + 0.5) - c).rotated(PI * 0.25)
			var d := absf((q - Vector2(-24, 0)).length() - 10.5) - 4.2
			d = minf(d, UiCanvas.sd_box(q - Vector2(8, 0), Vector2(26, 3.4), 1.5))
			d = minf(d, UiCanvas.sd_box(q - Vector2(-9, 0), Vector2(2.6, 6.5), 1.5))
			var bit := UiCanvas.sd_box(q - Vector2(26, 9), Vector2(7.5, 7.5), 1.0)
			bit = maxf(bit, -UiCanvas.sd_box(q - Vector2(26, 12), Vector2(1.8, 3.0), 0.5))
			d = minf(d, bit)
			d = minf(d, UiCanvas.sd_box(q - Vector2(16, 6), Vector2(2.0, 4.0), 0.8))
			al[y * S + x] = UiCanvas.cov(d)
			hb[y * S + x] = clampf(-d, 0.0, 3.5) * 1.3
	for y in S:
		for x in S:
			var a := al[y * S + x]
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.2, 20.0)
			cv.set_c(x, y, Color(UiCanvas.metal(Color("b98f4a"), GOLD_HI, lit, 0.4), a))
	cv.drop_shadow(2, 3, 3, 0.75)
	return cv.image()


# --- hearts (quarter states) -------------------------------------------------------------------------

static func heart(quarters: int) -> Image:
	var W := 96; var H := 90
	var cv := UiCanvas.new(W, H)
	var S := 64.0
	var tip := Vector2(48, 82)
	var ctr := Vector2(48, 46)
	var f := quarters / 4.0
	var hb := PackedFloat32Array(); hb.resize(W * H)
	var dd := PackedFloat32Array(); dd.resize(W * H)
	var fill := PackedFloat32Array(); fill.resize(W * H)
	for y in H:
		for x in W:
			var p := Vector2((x + 0.5 - tip.x) / S, (tip.y - y - 0.5) / S)
			var d := UiCanvas.sd_heart(p) * S
			dd[y * W + x] = d
			var q := Vector2(x + 0.5, y + 0.5) - ctr
			var ang := fposmod(atan2(q.x, -q.y), TAU)
			var fa := 0.0
			if f >= 1.0:
				fa = 1.0
			elif f > 0.0:
				var lim := f * TAU
				var da := minf(lim - ang, ang) if ang < lim else -minf(ang - lim, TAU - ang)
				fa = clampf(0.5 + da * maxf(q.length(), 4.0) / 1.2, 0.0, 1.0)
			fill[y * W + x] = fa
			var hh := 0.0
			if d < 0.0:
				var rim := 1.0 - smoothstep(0.0, 3.2, absf(d + 3.4))
				hh = rim * 3.2
				if d < -6.0:
					hh = lerpf(0.6, 0.6 + sqrt(clampf((-d - 6.0) / 18.0, 0.0, 1.0)) * 4.0, fa)
			hb[y * W + x] = hh
	for y in H:
		for x in W:
			var d := dd[y * W + x]
			var a := UiCanvas.cov(d)
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, W, H, x, y, 1.0, 28.0)
			var col: Color
			if d > -6.4:
				col = UiCanvas.metal(GOLD, GOLD_HI, lit, 0.4)
				if d > -0.8:
					col = col.darkened(0.5)
			else:
				var fa := fill[y * W + x]
				var t := clampf((y - 14.0) / 64.0, 0.0, 1.0)
				var red := Color("d8352a").lerp(Color("6e0d0c"), t)
				red = red * (0.55 + lit.x * 0.6)
				red = red.lerp(Color("ffd6c8"), clampf(lit.y * 0.9, 0.0, 1.0))
				var empty := Color("2a1412").lerp(Color("180b0a"), t)
				empty = empty * (0.7 + lit.x * 0.4)
				col = empty.lerp(red, fa)
				# inner shadow below the rim
				col = col.darkened((1.0 - smoothstep(6.0, 10.0, -d)) * 0.35)
				col.a = 1.0
			cv.set_c(x, y, Color(col, a))
	cv.drop_shadow(1, 3, 2, 0.75)
	return cv.image()


# --- frames ---------------------------------------------------------------------------------------

## Round item slot: iron ring, gold inner ring, dark well. 176x176.
static func slot() -> Image:
	var S := 176
	var cv := UiCanvas.new(S, S)
	var c := Vector2(88, 88)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	var rv: Array[Vector2] = []
	for i in 4:
		rv.append(c + Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * 75.0)
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var r := p.distance_to(c)
			var hh := 0.0
			if r < 82.0 and r > 64.0:
				hh = 4.0 * sin(clampf((82.0 - r) / 14.0, 0.0, 1.0) * PI * 0.9)
				if r < 68.0:
					hh = 3.5 + sin((68.0 - r) / 4.0 * PI) * 1.5
			for rp in rv:
				var rd := p.distance_to(rp)
				if rd < 4.5:
					hh = maxf(hh, 4.0 + sqrt(1.0 - (rd / 4.5) * (rd / 4.5)) * 3.0)
			hb[y * S + x] = hh
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var r := p.distance_to(c)
			var a := UiCanvas.cov(r - 82.0)
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.0, 28.0)
			var col: Color
			var near_rivet := false
			for rp in rv:
				if p.distance_to(rp) < 4.5:
					near_rivet = true
			if r < 64.0:
				col = Color("2e2118").lerp(Color("120c08"), smoothstep(10.0, 64.0, r))
				col = col.darkened((1.0 - smoothstep(4.0, 12.0, 64.0 - r)) * 0.5)
				col.a = 0.9
				cv.set_c(x, y, col)
				continue
			elif r < 68.0 and not near_rivet:
				col = UiCanvas.metal(GOLD, GOLD_HI, lit, 0.4)
			else:
				col = UiCanvas.metal(IRON, IRON_HI, lit, 0.3)
				if r > 81.0:
					col = col.darkened(0.5)
			cv.set_c(x, y, Color(col, a))
	cv.drop_shadow(2, 4, 3, 0.6)
	return cv.image()


## Round minimap frame (transparent centre). 352x352, inner radius 148.
static func minimap_frame() -> Image:
	var S := 352
	var cv := UiCanvas.new(S, S)
	var c := Vector2(176, 176)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	var pn := UiCanvas.noise(S, S, 0.06, 3, 91)
	var rv: Array[Vector2] = []
	for i in 8:
		rv.append(c + Vector2.from_angle(PI / 8.0 + i * PI / 4.0) * 162.0)
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := p - c
			var r := q.length()
			var hh := 0.0
			if r < 172.0 and r > 146.0:
				hh = 5.0 * sin(clampf((172.0 - r) / 20.0, 0.0, 1.0) * PI * 0.85)
				if r < 152.0:
					hh = 4.0 + sin((152.0 - r) / 6.0 * PI) * 2.0
			# lozenges at N / E / S / W
			var ax := absf(q.x); var ay := absf(q.y)
			var dl := minf(ax + absf(ay - 162.0) * 0.6 - 9.0, ay + absf(ax - 162.0) * 0.6 - 9.0)
			if dl < 0.0:
				hh = 6.0 + clampf(-dl, 0.0, 3.0)
			for rp in rv:
				var rd := p.distance_to(rp)
				if rd < 5.0:
					hh = maxf(hh, 5.0 + sqrt(1.0 - (rd / 5.0) * (rd / 5.0)) * 3.0)
			hb[y * S + x] = hh
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5)
			var q := p - c
			var r := q.length()
			var a := UiCanvas.cov(r - 172.0) * UiCanvas.cov(146.0 - r)
			var ax := absf(q.x); var ay := absf(q.y)
			var dl := minf(ax + absf(ay - 162.0) * 0.6 - 9.0, ay + absf(ax - 162.0) * 0.6 - 9.0)
			a = maxf(a, UiCanvas.cov(dl))
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 0.9, 28.0)
			var col: Color
			var on_rivet := false
			for rp in rv:
				if p.distance_to(rp) < 5.0:
					on_rivet = true
			if dl < 0.5:
				col = UiCanvas.metal(GOLD, GOLD_HI, lit, 0.45)
			elif r < 152.0 and not on_rivet:
				col = UiCanvas.metal(GOLD, GOLD_HI, lit, 0.4)
			else:
				var pt := pn[y * S + x]
				col = UiCanvas.metal(IRON.lerp(Color("2a2828"), pt * 0.6), IRON_HI, lit, 0.3)
				col = col.lerp(Color("5a3a22"), smoothstep(0.68, 0.92, pt) * 0.3)
				if r > 171.0:
					col = col.darkened(0.5)
			cv.set_c(x, y, Color(col, a))
	cv.drop_shadow(2, 5, 4, 0.6)
	return cv.image()


## Gilded picture frame for character portraits (transparent centre). 256x256, margin 48.
static func portrait_frame() -> Image:
	var S := 256; var T := 30
	var cv := UiCanvas.new(S, S)
	var P := S - 96
	var pn := UiCanvas.noise(P, P, 0.1, 3, 101)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	for y in S:
		for x in S:
			var dx := mini(x, S - 1 - x); var dy := mini(y, S - 1 - y)
			var d := float(mini(dx, dy))
			var hh := 0.0
			if d < T:
				hh = 5.0 * smoothstep(0.0, 5.0, d)
				hh -= 2.5 * smoothstep(6.0, 12.0, d) * (1.0 - smoothstep(14.0, 18.0, d))
				if d >= 16.0 and d < 22.0:
					# bead row
					var along := float(x if dy <= dx else y)
					var bp := Vector2(fposmod(along, 8.0) - 4.0, d - 19.0)
					hh = 3.0 + maxf(0.0, 1.0 - bp.length_squared() / 9.0) * 2.5
				if d >= 22.0:
					hh = 3.5 - (d - 22.0) * 0.4
			var rq := Vector2(dx, dy) - Vector2(15, 15)
			if rq.length() < 10.0:
				hh = 6.0 + sqrt(1.0 - rq.length_squared() / 100.0) * 3.0 - (1.5 if rq.length() < 4.0 else 0.0)
			hb[y * S + x] = hh
	for y in S:
		for x in S:
			var dx := mini(x, S - 1 - x); var dy := mini(y, S - 1 - y)
			var d := float(mini(dx, dy))
			if d >= T:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 0.9, 26.0)
			var pt := UiCanvas.samp(pn, P, P, x - 48, y - 48)
			var base := GOLD.lerp(GOLD_LO, pt * 0.4)
			if d >= 6.0 and d < 16.0:
				base = base.darkened(0.25)
			var col := UiCanvas.metal(base, GOLD_HI, lit, 0.35)
			if d < 1.0 or d > T - 1.5:
				col = col.darkened(0.55)
			cv.set_c(x, y, col)
	return cv.image()


# --- misc ------------------------------------------------------------------------------------------

static func ember() -> Image:
	var S := 32
	var cv := UiCanvas.new(S, S)
	for y in S:
		for x in S:
			var r := Vector2(x + 0.5 - 16, y + 0.5 - 16).length()
			var a := exp(-pow(r / 6.0, 2.0)) * 0.9 + exp(-pow(r / 2.2, 2.0)) * 0.6
			cv.set_c(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	return cv.image()


## Slider groove (fill = false) or gold fill bar. 256x28, margins 14.
static func slider(filled: bool) -> Image:
	var W := 256; var H := 28
	var cv := UiCanvas.new(W, H)
	var hb := PackedFloat32Array(); hb.resize(W * H)
	var half := Vector2(W * 0.5 - 2, 6.0)
	if filled:
		half = Vector2(W * 0.5 - 4, 4.0)
	for y in H:
		for x in W:
			var d := UiCanvas.sd_box(Vector2(x + 0.5 - W * 0.5, y + 0.5 - H * 0.5), half, half.y)
			hb[y * W + x] = (clampf(-d, 0.0, 3.0) * (1.0 if filled else -1.0))
	for y in H:
		for x in W:
			var d := UiCanvas.sd_box(Vector2(x + 0.5 - W * 0.5, y + 0.5 - H * 0.5), half, half.y)
			var a := UiCanvas.cov(d)
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, W, H, x, y, 1.2, 20.0)
			var col: Color
			if filled:
				col = UiCanvas.metal(GOLD, GOLD_HI, lit, 0.5)
			else:
				col = Color("140d09").lerp(Color("2a1d14"), lit.x * 0.6)
				if d > -1.5:
					col = UiCanvas.metal(IRON, IRON_HI, lit, 0.35).darkened(0.2)
			cv.set_c(x, y, Color(col, a))
	return cv.image()


static func grabber(hl: bool) -> Image:
	var S := 44
	var cv := UiCanvas.new(S, S)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	for y in S:
		for x in S:
			var q := Vector2(x + 0.5 - 22, y + 0.5 - 22)
			var d := absf(q.x) + absf(q.y) - 15.0
			hb[y * S + x] = clampf(-d, 0.0, 6.0) * 0.8 + (1.0 if q.length() < 5.5 else 0.0)
	for y in S:
		for x in S:
			var q := Vector2(x + 0.5 - 22, y + 0.5 - 22)
			var d := (absf(q.x) + absf(q.y) - 15.0) / 1.41
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.0, 24.0)
			if hl and d > 0.0:
				cv.set_c(x, y, Color(1.0, 0.8, 0.4, exp(-d / 3.0) * 0.8))
			var a := UiCanvas.cov(d)
			if a <= 0.0:
				continue
			var col := UiCanvas.metal(GOLD.lightened(0.15 if hl else 0.0), GOLD_HI, lit, 0.45)
			if q.length() < 5.5:
				col = UiCanvas.metal(CRIMSON.lightened(0.2 if hl else 0.0), Color("ffc0b0"), lit, 0.5)
			cv.over(x, y, Color(col, a))
	return cv.image()


## Illuminated initial: gilded square, blue field with gold diaper pattern. 192x192.
static func initial() -> Image:
	var S := 192
	var cv := UiCanvas.new(S, S)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	for y in S:
		for x in S:
			var d := float(mini(mini(x, S - 1 - x), mini(y, S - 1 - y)))
			var hh := 0.0
			if d < 12.0:
				hh = 4.0 * sin(clampf(d / 12.0, 0.0, 1.0) * PI)
			hb[y * S + x] = hh
	for y in S:
		for x in S:
			var d := float(mini(mini(x, S - 1 - x), mini(y, S - 1 - y)))
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.0, 26.0)
			var col: Color
			if d < 12.0:
				col = UiCanvas.metal(GOLD, GOLD_HI, lit, 0.4)
				if d < 1.0:
					col = col.darkened(0.5)
			elif d < 15.0:
				col = CRIMSON
			else:
				var u := fposmod(x + y, 24.0) - 12.0
				var v := fposmod(x - y, 24.0) - 12.0
				col = Color("1f3266").lerp(Color("142048"), clampf((x + y) / 380.0, 0.0, 1.0))
				var dl := minf(absf(u), absf(v))
				if dl < 0.8:
					col = col.lerp(GOLD, 0.45)
				var dot := Vector2(fposmod(x, 24.0) - 12.0, fposmod(y, 24.0) - 12.0).length()
				if dot < 2.2:
					col = col.lerp(GOLD_HI.lerp(GOLD, 0.5), UiCanvas.cov(dot - 2.0))
				col = col.darkened((1.0 - smoothstep(15.0, 26.0, d)) * 0.4)
			col.a = 1.0
			cv.set_c(x, y, col)
	return cv.image()


## Small gold cross pattée (menu markers, bullets). 48x48.
static func cross() -> Image:
	var S := 48
	var cv := UiCanvas.new(S, S)
	var poly := UiCanvas.pattee_poly(Vector2(24, 24), 17.0, 0.17, 0.45, 0.82)
	var hb := PackedFloat32Array(); hb.resize(S * S)
	for y in S:
		for x in S:
			hb[y * S + x] = clampf(-UiCanvas.sd_poly(Vector2(x + 0.5, y + 0.5), poly), 0.0, 3.0)
	for y in S:
		for x in S:
			var d := UiCanvas.sd_poly(Vector2(x + 0.5, y + 0.5), poly)
			var a := UiCanvas.cov(d)
			if a <= 0.0:
				continue
			var lit := UiCanvas.light_at(hb, S, S, x, y, 1.2, 20.0)
			cv.set_c(x, y, Color(UiCanvas.metal(GOLD, GOLD_HI, lit, 0.45), a))
	cv.drop_shadow(1, 2, 2, 0.7)
	return cv.image()


## Soft dark elliptical smudge (behind floating text). 256x128.
static func smudge() -> Image:
	var W := 256; var H := 128
	var cv := UiCanvas.new(W, H)
	for y in H:
		for x in W:
			var q := Vector2((x + 0.5 - W * 0.5) / (W * 0.5), (y + 0.5 - H * 0.5) / (H * 0.5))
			var a := pow(clampf(1.0 - q.length(), 0.0, 1.0), 1.6)
			cv.set_c(x, y, Color(0.02, 0.01, 0.0, a))
	return cv.image()
