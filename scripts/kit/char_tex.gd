class_name CharTex
extends RefCounted
## Procedural textures for the figures. Generated once and cached as PNG under res://assets/textures
## (run tools/bake_assets.gd to refresh); falls back to generating at runtime.

const RED := Color("b81f2b")
const CLOTH := Color("f5f1e8")
const DIR := "res://assets/textures/"

static var _mem := {}


static func get_tex(name: String) -> Texture2D:
	if _mem.has(name):
		return _mem[name]
	var path := DIR + name + ".png"
	var t: Texture2D
	if ResourceLoader.exists(path):
		t = load(path)
	else:
		var img: Image = _gen(name)
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_mem[name] = t
	return t


## Bake every texture to res://assets/textures (editor / tools only).
const NAMES := ["surcoat", "skirt", "cape", "mail", "mail_n", "shield", "wood", "dleather",
	"orc_skin", "orc_skin_n", "leather", "leather_n", "fur", "fur_n", "hair", "hair_n", "hammered", "hammered_n",
	"weave_n", "wood_n", "human_skin_n", "horn"]


static func bake_all(only: Array = []) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for n in (only if not only.is_empty() else NAMES):
		var img: Image = _gen(n)
		img.save_png(ProjectSettings.globalize_path(DIR + n + ".png"))
		print("baked ", n)


static func _gen(n: String) -> Image:
	match n:
		"surcoat": return _surcoat()
		"skirt": return _skirt()
		"cape": return _cape()
		"mail": return _mail()
		"mail_n": return _mail_n()
		"shield": return _shield()
		"wood": return _wood()
		"dleather": return _dleather()
		"orc_skin": return _orc_skin(false)
		"orc_skin_n": return _orc_skin(true)
		"leather": return _leather(false)
		"leather_n": return _leather(true)
		"fur": return _fur(false)
		"fur_n": return _fur(true)
		"hair": return _hair(false)
		"hair_n": return _hair(true)
		"hammered": return _hammered(false)
		"hammered_n": return _hammered(true)
		"weave_n": return _weave_n()
		"wood_n": return _wood_n()
		"human_skin_n": return _human_skin_n()
		"horn": return _horn()
	push_error("unknown texture " + n)
	return Image.create(4, 4, false, Image.FORMAT_RGBA8)


# ------------------------------------------------------------ cloth helpers
static func _weave(p: Paint, strength := 0.05, seed := 3) -> void:
	# fine linen weave + low-frequency dirt
	for y in p.h:
		for x in p.w:
			var wv := (0.5 + 0.5 * sin(x * PI * 0.9)) * (0.5 + 0.5 * sin(y * PI * 0.9))
			var dirt := p.fbm(x, y, 4, 3, seed)
			var k := (wv - 0.5) * strength + (dirt - 0.5) * strength * 1.6
			var c := p.img.get_pixel(x, y)
			p.img.set_pixel(x, y, Color(clampf(c.r + k, 0, 1), clampf(c.g + k, 0, 1), clampf(c.b + k * 1.1, 0, 1)))


static func _surcoat() -> Image:
	var p := Paint.new(512, 512, CLOTH)
	p.folds_soft(12, 0.07)
	p.pattee(256, 236, 184, RED)           # front cross (u = 0.5)
	p.pattee(0, 236, 140, RED, true)       # back cross across the seam (u = 0 / 1)
	_weave(p, 0.05, 1)
	return p.img


static func _skirt() -> Image:
	var p := Paint.new(512, 128, CLOTH)
	p.folds_soft(16, 0.16)
	p.rect(0, 0, 512, 10, Color(RED, 0.95))
	_weave(p, 0.05, 2)
	return p.img


static func _cape() -> Image:
	var p := Paint.new(256, 512, Color("f2eee4"))
	p.folds_soft(6, 0.12)
	p.pattee(128, 148, 132, RED)
	p.rect(0, 492, 256, 20, Color(120 / 255.0, 100 / 255.0, 80 / 255.0, 0.18))
	_weave(p, 0.05, 4)
	return p.img


static func _mail() -> Image:
	var p := Paint.new(128, 128, Color("5d6272"))
	for row in 18:
		for col in 9:
			var x := col * 16.0 + (8.0 if row % 2 else 0.0)
			var y := row * 7.2
			p.arc(x, y + 1.5, 6.4, 0, TAU, 3.2, Color(20 / 255.0, 22 / 255.0, 30 / 255.0, 0.6))
			p.arc(x, y, 6.4, PI * 1.05, PI * 2.1, 2.6, Color("b6bccb"))
	return p.img


## Height map of the rings -> normal map.
static func _mail_n() -> Image:
	var p := Paint.new(128, 128, Color(0, 0, 0))
	for row in 18:
		for col in 9:
			var x := col * 16.0 + (8.0 if row % 2 else 0.0)
			var y := row * 7.2
			p.arc(x, y, 6.4, 0, TAU, 3.0, Color(1, 1, 1))
	p.img.bump_map_to_normal_map(6.0)
	return p.img


static func _shield() -> Image:
	var p := Paint.new(256, 384, CLOTH)
	# subtle paint wear toward the rim
	for y in p.h:
		for x in p.w:
			var u := float(x) / p.w
			var e := pow(absf(u - 0.5) * 2.0, 3.0) * 0.25
			var n := p.fbm(x, y, 6, 3, 9)
			var c := p.img.get_pixel(x, y)
			var k := -e * 0.5 + (n - 0.5) * 0.08
			p.img.set_pixel(x, y, Color(c.r + k, c.g + k, c.b + k * 1.2))
	p.rect(108, 0, 40, 384, RED)
	p.rect(0, 124, 256, 40, RED)
	_weave(p, 0.03, 7)
	return p.img


static func _wood() -> Image:
	var p := Paint.new(128, 256, Color("8b5a33"))
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for i in 30:
		var x := rng.randf() * p.w
		var col := Color(60 / 255.0, 34 / 255.0, 16 / 255.0, 0.2 + rng.randf() * 0.3)
		var wdt := 2.0 + rng.randf() * 4.0
		var pts := []
		for k in 9:
			pts.append(Vector2(x + (rng.randf() - 0.5) * 10.0, k * p.h / 8.0))
		for k in 8:
			p.line(pts[k], pts[k + 1], wdt, col)
	return p.img


static func _dleather() -> Image:
	var p := Paint.new(128, 128, Color("3f2817"))
	for y in p.h:
		for x in p.w:
			var n := p.fbm(x, y, 8, 4, 11)
			var c := p.img.get_pixel(x, y)
			var k := (n - 0.5) * 0.12
			p.img.set_pixel(x, y, Color(c.r + k, c.g + k, c.b + k))
	return p.img


# ------------------------------------------------------------ orcs, fur, hair (albedo maps are neutral and get
# tinted by the material colour; *_n are normal maps baked from height fields)

## Height field helper: h in [0,1] per pixel -> normal map.
static func _to_normal(hgt: Image, strength: float) -> Image:
	hgt.bump_map_to_normal_map(strength)
	return hgt


static func _gray(v: float) -> Color:
	return Color(v, v, v)


## Mottled skin with pores, warts and a few scars (tileable).
static func _orc_skin(normal: bool) -> Image:
	var p := Paint.new(256, 256, Color(0.5, 0.5, 0.5) if normal else Color(0.93, 0.93, 0.9))
	for y in p.h:
		for x in p.w:
			var n := p.fbm(x, y, 5, 4, 21)
			var f := p.fbm(x, y, 32, 2, 23)
			if normal:
				p.img.set_pixel(x, y, _gray(0.5 + (n - 0.5) * 0.25 + (f - 0.5) * 0.35))
			else:
				var k := 0.9 + (n - 0.5) * 0.26 + (f - 0.5) * 0.08
				var warm := (p.fbm(x, y, 3, 3, 25) - 0.5) * 0.12
				p.img.set_pixel(x, y, Color(clampf(k + warm, 0, 1), clampf(k, 0, 1), clampf(k - warm * 0.8, 0, 1)))
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	for i in 420:   # pores
		var x := rng.randf() * p.w; var y := rng.randf() * p.h
		p.ellipse(x, y, 1.1, 1.1, _gray(0.25) if normal else Color(0.55, 0.55, 0.5, 0.25), 0.0, true)
	for i in 26:    # warts
		var x := rng.randf() * p.w; var y := rng.randf() * p.h; var r := 1.8 + rng.randf() * 2.6
		p.ellipse(x, y, r, r, _gray(0.85) if normal else Color(0.78, 0.8, 0.66, 0.5), 0.0, true)
		p.ellipse(x - r * 0.25, y - r * 0.25, r * 0.5, r * 0.5, _gray(0.95) if normal else Color(1, 1, 0.92, 0.25), 0.0, true)
	for i in 4:     # old scars
		var a := Vector2(rng.randf() * p.w, rng.randf() * p.h)
		var b := a + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))
		p.line(a, b, 3.0, _gray(0.3) if normal else Color(0.72, 0.6, 0.55, 0.45))
		p.line(a, b, 1.2, _gray(0.7) if normal else Color(0.95, 0.85, 0.8, 0.35))
	return _to_normal(p.img, 2.5) if normal else p.img


## Worn leather: grain, creases, scuffs (neutral, tinted by the material).
static func _leather(normal: bool) -> Image:
	var p := Paint.new(256, 256, Color(0.5, 0.5, 0.5) if normal else Color(0.88, 0.88, 0.88))
	for y in p.h:
		for x in p.w:
			var g := p.fbm(x, y, 48, 2, 31)
			var n := p.fbm(x, y, 6, 4, 32)
			if normal:
				p.img.set_pixel(x, y, _gray(0.5 + (g - 0.5) * 0.5))
			else:
				var k := 0.86 + (n - 0.5) * 0.3 + (g - 0.5) * 0.08
				p.img.set_pixel(x, y, _gray(clampf(k, 0, 1)))
	var rng := RandomNumberGenerator.new(); rng.seed = 33
	for i in 60:    # creases
		var a := Vector2(rng.randf() * p.w, rng.randf() * p.h)
		var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6, 22)
		var m := a + d * 0.5 + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
		var col := _gray(0.28) if normal else Color(0.35, 0.3, 0.28, 0.35)
		p.line(a, m, 1.4, col); p.line(m, a + d, 1.2, col)
	if not normal:
		for i in 18:   # scuffs
			p.ellipse(rng.randf() * p.w, rng.randf() * p.h, rng.randf_range(4, 14), rng.randf_range(2, 6), Color(1, 0.97, 0.92, 0.12), rng.randf() * PI, true)
	return _to_normal(p.img, 2.0) if normal else p.img


## Dark fur: strands running down, ragged tufts at the hem (alpha cut in the bottom rows).
static func _fur(normal: bool) -> Image:
	var p := Paint.new(256, 512, Color(0.45, 0.45, 0.45) if normal else Color("3b3430"))
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	for i in 3400:
		var x := rng.randf() * p.w; var y := rng.randf() * p.h
		var l := rng.randf_range(10, 26)
		var dx := rng.randf_range(-3, 3)
		var light := rng.randf() < 0.5
		var col: Color
		if normal:
			col = _gray(0.85 if light else 0.15)
		else:
			col = Color(0.46, 0.41, 0.36, 0.5) if light else Color(0.08, 0.06, 0.05, 0.45)
		p.line(Vector2(x, y), Vector2(x + dx, y + l), 1.6, col)
		if not normal and rng.randf() < 0.08:
			p.line(Vector2(x, y), Vector2(x + dx, y + l * 0.7), 1.0, Color(0.62, 0.56, 0.5, 0.55))
	# ragged hem
	for x in p.w:
		var tuft := pow(absf(sin(x * PI / 21.0 + sin(x * 0.11) * 1.3)), 0.7)
		var cut := p.h - 4 - int(30.0 * (1.0 - tuft) + 6.0 * Paint.vnoise(x * 0.3, 0.0, 77, 5))
		for y in range(cut, p.h):
			var c := p.img.get_pixel(x, y)
			p.img.set_pixel(x, y, Color(0.5, 0.5, 0.5, 0.0) if normal else Color(c.r, c.g, c.b, 0.0))
		if not normal:
			for y in range(maxi(0, cut - 14), cut):   # lighter tips
				var c := p.img.get_pixel(x, y)
				var k := float(y - (cut - 14)) / 14.0 * 0.12
				p.img.set_pixel(x, y, Color(c.r + k, c.g + k * 0.9, c.b + k * 0.8, 1.0))
	return _to_normal(p.img, 3.0) if normal else p.img


## Light hair/beard strands (tinted white/grey/brown by the material).
static func _hair(normal: bool) -> Image:
	var p := Paint.new(128, 256, Color(0.5, 0.5, 0.5) if normal else Color(0.9, 0.9, 0.9))
	var rng := RandomNumberGenerator.new(); rng.seed = 13
	for i in 900:
		var x := rng.randf() * p.w; var y := rng.randf() * p.h
		var l := rng.randf_range(20, 60)
		var dx := rng.randf_range(-4, 4)
		var light := rng.randf() < 0.55
		var col: Color
		if normal:
			col = _gray(0.8 if light else 0.2)
		else:
			col = Color(1, 1, 1, 0.5) if light else Color(0.62, 0.6, 0.58, 0.4)
		var a := Vector2(x, y); var m := Vector2(x + dx * 0.6, y + l * 0.5); var b := Vector2(x + dx, y + l)
		for o in [0.0, float(p.w)]:
			p.line(a - Vector2(o, 0), m - Vector2(o, 0), 1.3, col); p.line(m - Vector2(o, 0), b - Vector2(o, 0), 1.3, col)
	# wrap vertically
	return _to_normal(p.img, 2.0) if normal else p.img


## Hammered iron: soft dents and fine grain (neutral albedo with darker blotches).
static func _hammered(normal: bool) -> Image:
	var p := Paint.new(256, 256, Color(0.5, 0.5, 0.5) if normal else Color(0.9, 0.9, 0.9))
	for y in p.h:
		for x in p.w:
			var n := p.fbm(x, y, 8, 4, 41)
			var f := p.fbm(x, y, 64, 1, 43)
			if normal:
				p.img.set_pixel(x, y, _gray(0.5 + (f - 0.5) * 0.12))
			else:
				var k := 0.88 + (n - 0.5) * 0.28 + (f - 0.5) * 0.06
				p.img.set_pixel(x, y, _gray(clampf(k, 0, 1)))
	var rng := RandomNumberGenerator.new(); rng.seed = 47
	for i in 140:
		var x := rng.randf() * p.w; var y := rng.randf() * p.h; var r := rng.randf_range(5, 13)
		if normal:
			for s in 4:
				p.ellipse(x, y, r * (1.0 - s * 0.22), r * (1.0 - s * 0.22), Color(0.2, 0.2, 0.2, 0.18), 0.0, true)
		else:
			p.ellipse(x, y, r, r, Color(1, 1, 1, 0.05), 0.0, true)
	return _to_normal(p.img, 3.0) if normal else p.img


## Linen / wool weave for cloth (normal only, tile it 6-10x).
static func _weave_n() -> Image:
	var p := Paint.new(64, 64, Color(0.5, 0.5, 0.5))
	for y in p.h:
		for x in p.w:
			var u := x / 4.0; var v := y / 4.0
			var warp := 0.5 + 0.5 * sin(u * PI)          # vertical threads
			var weft := 0.5 + 0.5 * sin(v * PI)          # horizontal threads
			var over := (int(u) + int(v)) % 2 == 0
			var h := (warp if over else weft) * 0.7 + p.fbm(x, y, 8, 2, 51) * 0.3
			p.img.set_pixel(x, y, _gray(h))
	return _to_normal(p.img, 1.5)


static func _wood_n() -> Image:
	var p := Paint.new(128, 256, Color(0.6, 0.6, 0.6))
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for i in 30:   # same grain lines as _wood()
		var x := rng.randf() * p.w
		var a := 0.2 + rng.randf() * 0.3
		var wdt := 2.0 + rng.randf() * 4.0
		var pts := []
		for k in 9:
			pts.append(Vector2(x + (rng.randf() - 0.5) * 10.0, k * p.h / 8.0))
		for k in 8:
			p.line(pts[k], pts[k + 1], wdt, Color(0.1, 0.1, 0.1, a * 1.5))
	return _to_normal(p.img, 2.0)


## Very soft skin (fine pores, faint creases) for human faces and hands.
static func _human_skin_n() -> Image:
	var p := Paint.new(128, 128, Color(0.5, 0.5, 0.5))
	for y in p.h:
		for x in p.w:
			p.img.set_pixel(x, y, _gray(0.5 + (p.fbm(x, y, 24, 2, 61) - 0.5) * 0.3))
	return _to_normal(p.img, 1.0)


## Horn / tusk: growth rings along v (base at v = 0), bone colour darkening to a near-black tip.
static func _horn() -> Image:
	var p := Paint.new(64, 256, Color("e6dcc0"))
	for y in p.h:
		var v := float(y) / p.h
		var ring := 0.5 + 0.5 * sin(v * 70.0 + sin(v * 9.0) * 2.0)
		for x in p.w:
			var n := p.fbm(x, y, 4, 3, 71)
			var base := Color("ebe2c8").lerp(Color("9c8a66"), smoothstep(0.35, 0.8, v)).lerp(Color("2a2420"), smoothstep(0.72, 1.0, v))
			var k := (ring - 0.5) * 0.08 * (1.0 - v) + (n - 0.5) * 0.08
			p.img.set_pixel(x, y, Color(clampf(base.r + k, 0, 1), clampf(base.g + k, 0, 1), clampf(base.b + k * 0.8, 0, 1)))
	return p.img
