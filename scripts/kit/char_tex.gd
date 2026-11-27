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
static func bake_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for n in ["surcoat", "skirt", "cape", "mail", "mail_n", "shield", "wood", "dleather"]:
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
