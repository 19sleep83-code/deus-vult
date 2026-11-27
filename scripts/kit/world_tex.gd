class_name WorldTex
extends RefCounted
## Procedural textures for the world (stone, wood, effects). Cached under res://assets/textures like CharTex.

const DIR := "res://assets/textures/"
const NAMES := ["glow", "cobble", "cobble_n", "brick", "brick_n", "planks", "planks_n", "flame", "smoke", "spark", "banner", "dirt"]

static var _mem := {}


static func get_tex(name: String) -> Texture2D:
	if _mem.has(name):
		return _mem[name]
	var path := DIR + name + ".png"
	var t: Texture2D
	if ResourceLoader.exists(path):
		t = load(path)
	else:
		var img := _gen(name)
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_mem[name] = t
	return t


static func bake_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for n in NAMES:
		_gen(n).save_png(ProjectSettings.globalize_path(DIR + n + ".png"))
		print("baked ", n)


static func _gen(n: String) -> Image:
	match n:
		"cobble": return _cobble(false)
		"cobble_n": return _cobble(true)
		"brick": return _brick(false)
		"brick_n": return _brick(true)
		"planks": return _planks(false)
		"planks_n": return _planks(true)
		"flame": return _flame()
		"glow": return _radial(Color(1, 1, 1), 1.6)
		"smoke": return _puff()
		"spark": return _radial(Color(1, 1, 1), 3.0, 32)
		"banner": return _banner()
		"dirt": return _dirt()
	push_error("unknown texture " + n)
	return Image.create(4, 4, false, Image.FORMAT_RGBA8)


## Rounded cobblestones from a jittered Voronoi pattern (tileable). Height -> normal map.
static func _cobble(normal: bool) -> Image:
	var S := 512
	var cells := 9
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	var pts := []
	for y in cells:
		for x in cells:
			pts.append(Vector2((x + 0.15 + rng.randf() * 0.7) / cells, (y + 0.15 + rng.randf() * 0.7) / cells))
	var tones := []
	for i in pts.size():
		tones.append(rng.randf())
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var p := Paint.new(4, 4)
	p.w = S; p.h = S
	for y in S:
		for x in S:
			var uv := Vector2(x + 0.5, y + 0.5) / S
			var d1 := 9.0; var d2 := 9.0; var id := 0
			var cx := int(uv.x * cells); var cy := int(uv.y * cells)
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var gx: int = cx + ox; var gy: int = cy + oy
					var k := posmod(gy, cells) * cells + posmod(gx, cells)
					var q: Vector2 = pts[k] + Vector2(floor(float(gx) / cells), floor(float(gy) / cells))
					var d := uv.distance_squared_to(q)
					if d < d1:
						d2 = d1; d1 = d; id = k
					elif d < d2:
						d2 = d
			var edge := (sqrt(d2) - sqrt(d1)) * cells       # 0 at the joint
			var hgt := smoothstep(0.0, 0.16, edge)
			var n := p.fbm(x, y, 16, 4, 5)
			if normal:
				var hh := hgt * 0.85 + n * 0.15
				img.set_pixel(x, y, Color(hh, hh, hh))
			else:
				var t: float = tones[id]
				var base := Color("6f6a66").lerp(Color("8d8579"), t).lerp(Color("5d6168"), clampf(t * 2.0 - 1.2, 0, 1))
				var c := base * (0.78 + n * 0.4)
				c = c.lerp(Color("3a332c"), (1.0 - hgt) * 0.7)   # mortar / dirt in the joints
				c.a = 1.0
				img.set_pixel(x, y, c)
	if normal:
		img.bump_map_to_normal_map(5.0)
	return img


## Castle wall: offset rows of rough blocks.
static func _brick(normal: bool) -> Image:
	var S := 512
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var p := Paint.new(4, 4); p.w = S; p.h = S
	var rows := 6
	var rng := RandomNumberGenerator.new(); rng.seed = 33
	var tones := {}
	var rh := S / float(rows)
	for y in S:
		var r := int(y / rh)
		var off := 0.5 if r % 2 else 0.0
		for x in S:
			var bw := S / 3.0
			var fx := x / bw + off
			var b := int(floor(fx))
			var key := "%d_%d" % [r, posmod(b, 3)]
			if not tones.has(key):
				tones[key] = rng.randf()
			var ex := minf(fx - floor(fx), 1.0 - (fx - floor(fx))) * bw
			var ey := minf(y - r * rh, (r + 1) * rh - y)
			var n := p.fbm(x, y, 12, 4, 8)
			var edge := minf(ex, ey) + (n - 0.5) * 10.0
			var hgt := smoothstep(2.0, 12.0, edge)
			if normal:
				var hh := hgt * 0.8 + n * 0.2
				img.set_pixel(x, y, Color(hh, hh, hh))
			else:
				var t: float = tones[key]
				var base := Color("8a8378").lerp(Color("a39a8a"), t).lerp(Color("6e7078"), clampf(t * 2.5 - 1.6, 0, 1))
				var c := base * (0.75 + n * 0.45)
				c = c.lerp(Color("3a342e"), (1.0 - hgt) * 0.8)
				c.a = 1.0
				img.set_pixel(x, y, c)
	if normal:
		img.bump_map_to_normal_map(6.0)
	return img


static func _planks(normal: bool) -> Image:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var p := Paint.new(4, 4); p.w = S; p.h = S
	var n_pl := 4
	var rng := RandomNumberGenerator.new(); rng.seed = 41
	var tones := []
	for i in n_pl:
		tones.append(rng.randf())
	for y in S:
		for x in S:
			var fx := x / (S / float(n_pl))
			var i := int(fx)
			var e := minf(fx - i, 1.0 - (fx - i)) * (S / float(n_pl))
			var grain := p.fbm(x * 0.25, y * 3.0, 8, 3, 3 + i)
			var hgt := smoothstep(0.5, 3.0, e)
			if normal:
				var hh := hgt * 0.8 + grain * 0.2
				img.set_pixel(x, y, Color(hh, hh, hh))
			else:
				var base := Color("7a4e2c").lerp(Color("94633a"), tones[i])
				var c := base * (0.7 + grain * 0.5)
				c = c.lerp(Color("2a1a10"), (1.0 - hgt) * 0.9)
				c.a = 1.0
				img.set_pixel(x, y, c)
	if normal:
		img.bump_map_to_normal_map(4.0)
	return img


static func _radial(c: Color, power: float, S := 64) -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var d := Vector2(x + 0.5 - S / 2.0, y + 0.5 - S / 2.0).length() / (S / 2.0)
			var a := pow(clampf(1.0 - d, 0, 1), power)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return img


## Teardrop flame tongue (white, alpha shaped), tinted by the particle colour.
static func _flame() -> Image:
	var W := 64; var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var p := Paint.new(4, 4); p.w = W; p.h = H
	for y in H:
		for x in W:
			var v := float(y) / H            # 0 top .. 1 bottom
			var u := (x + 0.5) / W * 2.0 - 1.0
			var n := p.fbm(x, y * 0.6, 4, 3, 21)
			var width := pow(v, 0.65) * (0.85 - 0.25 * v) + (n - 0.5) * 0.25
			var core := 1.0 - absf(u) / maxf(width, 0.01)
			var a := clampf(core * 1.6, 0, 1) * smoothstep(0.0, 0.25, v) * smoothstep(1.0, 0.8, v)
			var hot := clampf(core * 1.4 - 0.3, 0, 1) * smoothstep(0.35, 0.9, v)
			img.set_pixel(x, y, Color(1, 0.85 + 0.15 * hot, 0.6 + 0.4 * hot, a * a))
	return img


static func _puff() -> Image:
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var p := Paint.new(4, 4); p.w = S; p.h = S
	for y in S:
		for x in S:
			var d := Vector2(x + 0.5 - S / 2.0, y + 0.5 - S / 2.0).length() / (S / 2.0)
			var n := p.fbm(x, y, 4, 4, 13)
			var a := clampf((1.0 - d) * 1.6 - 0.2 + (n - 0.5) * 0.9, 0, 1)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return img


static func _banner() -> Image:
	var p := Paint.new(256, 512, Color("f2eee4"))
	p.folds_soft(5, 0.12)
	p.rect(0, 0, 256, 24, Color("b81f2b"))
	p.pattee(128, 220, 170, Color("b81f2b"))
	# frayed / burnt lower edge
	for x in 256:
		var cut := 470.0 + Paint.vnoise(x / 9.0, 0.0, 64, 3) * 40.0
		for y in range(int(cut), 512):
			p.img.set_pixel(x, y, Color(0, 0, 0, 0))
		for y in range(int(cut) - 6, int(cut)):
			p.blend(x, y, Color(0.12, 0.08, 0.05, 0.7))
	return p.img


static func _dirt() -> Image:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var p := Paint.new(4, 4); p.w = S; p.h = S
	for y in S:
		for x in S:
			var n := p.fbm(x, y, 6, 5, 17)
			img.set_pixel(x, y, Color(0.1, 0.08, 0.07, clampf((n - 0.42) * 3.0, 0, 1)))
	return img
