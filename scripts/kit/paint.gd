class_name Paint
extends RefCounted
## Tiny software painter for procedural textures (alpha-blended fills, shapes, strokes).

var img: Image
var w: int
var h: int


func _init(width: int, height: int, bg := Color.WHITE) -> void:
	w = width; h = height
	img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(bg)


func blend(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	if c.a >= 0.999:
		img.set_pixel(x, y, c)
	else:
		var d := img.get_pixel(x, y)
		img.set_pixel(x, y, Color(lerpf(d.r, c.r, c.a), lerpf(d.g, c.g, c.a), lerpf(d.b, c.b, c.a), 1.0))


func rect(x: float, y: float, rw: float, rh: float, c: Color) -> void:
	for yy in range(maxi(0, int(y)), mini(h, int(ceil(y + rh)))):
		for xx in range(maxi(0, int(x)), mini(w, int(ceil(x + rw)))):
			blend(xx, yy, c)


## Ellipse (rotated by rot), soft edge of ~1px. wrap_x repeats it across the left/right border.
func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color, rot := 0.0, wrap_x := false) -> void:
	var r := maxf(rx, ry) + 1.5
	var cs := cos(rot); var sn := sin(rot)
	for yy in range(int(cy - r), int(cy + r) + 1):
		if yy < 0 or yy >= h:
			continue
		for xx in range(int(cx - r), int(cx + r) + 1):
			var dx := xx + 0.5 - cx; var dy := yy + 0.5 - cy
			var u := (dx * cs + dy * sn) / rx; var v := (-dx * sn + dy * cs) / ry
			var d := sqrt(u * u + v * v)
			if d < 1.0 + 1.0 / maxf(rx, 1.0):
				var a := clampf((1.0 - d) * maxf(rx, ry), 0.0, 1.0)
				var px := xx
				if wrap_x:
					px = posmod(xx, w)
				blend(px, yy, Color(c, c.a * a))


## Filled polygon (even-odd scanline).
func poly(pts: PackedVector2Array, c: Color, wrap_x := false) -> void:
	var ymin := INF; var ymax := -INF
	for p in pts:
		ymin = minf(ymin, p.y); ymax = maxf(ymax, p.y)
	for yy in range(maxi(0, int(floor(ymin))), mini(h, int(ceil(ymax)) + 1)):
		var sy := yy + 0.5
		var xs: Array[float] = []
		for k in pts.size():
			var a := pts[k]; var b := pts[(k + 1) % pts.size()]
			if (a.y <= sy and b.y > sy) or (b.y <= sy and a.y > sy):
				xs.append(a.x + (sy - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			for xx in range(int(round(xs[k])), int(round(xs[k + 1]))):
				blend(posmod(xx, w) if wrap_x else xx, yy, c)


## Thick line segment.
func line(a: Vector2, b: Vector2, width: float, c: Color) -> void:
	var len := a.distance_to(b)
	var steps := maxi(1, int(len / maxf(width * 0.4, 0.5)))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		ellipse(p.x, p.y, width * 0.5, width * 0.5, c)


## Arc stroke from angle a0 to a1 (radians).
func arc(cx: float, cy: float, r: float, a0: float, a1: float, width: float, c: Color) -> void:
	var steps := maxi(4, int(absf(a1 - a0) * r / maxf(width * 0.35, 0.5)))
	for i in steps + 1:
		var a := lerpf(a0, a1, float(i) / steps)
		var px := cx + cos(a) * r; var py := cy + sin(a) * r
		for yy in range(int(py - width), int(py + width) + 1):
			for xx in range(int(px - width), int(px + width) + 1):
				var d := Vector2(xx + 0.5 - px, yy + 0.5 - py).length()
				if d < width * 0.5:
					blend(posmod(xx, w), posmod(yy, h), c)


## Cross pattée (flared arms with concave ends) centred at (cx, cy), total size s.
func pattee(cx: float, cy: float, s: float, c: Color, wrap_x := false) -> void:
	for arm in 4:
		var rot := arm * PI * 0.5
		var q := PackedVector2Array()
		q.append(Vector2(-s * 0.09, 0)); q.append(Vector2(-s * 0.25, -s * 0.5))
		for i in range(1, 12):
			var t := i / 12.0
			var p0 := Vector2(-s * 0.25, -s * 0.5); var p1 := Vector2(0, -s * 0.42); var p2 := Vector2(s * 0.25, -s * 0.5)
			q.append(p0 * (1 - t) * (1 - t) + p1 * 2 * t * (1 - t) + p2 * t * t)
		q.append(Vector2(s * 0.25, -s * 0.5)); q.append(Vector2(s * 0.09, 0))
		for k in q.size():
			q[k] = Vector2(cx, cy) + q[k].rotated(rot)
		poly(q, c, wrap_x)


## Original-style folds: soft vertical bands of darker cloth.
func folds_soft(n: int, a: float) -> void:
	for i in n:
		var x := (i + 0.5) * (w / float(n))
		var hw := w / float(n) / 2.0
		for xx in range(int(x - hw), int(x + hw)):
			var t := 1.0 - absf(xx + 0.5 - x) / hw
			for yy in h:
				blend(posmod(xx, w), yy, Color(120 / 255.0, 100 / 255.0, 80 / 255.0, a * t))


## Vertical cloth folds: soft darker/lighter stripes.
func folds(count: int, strength: float, seed := 1) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	for i in count:
		var x := rng.randf() * w
		var ww := w / float(count) * (0.4 + rng.randf() * 0.6)
		var dark := rng.randf() < 0.55
		for xx in range(int(x - ww), int(x + ww)):
			var t := 1.0 - absf(xx - x) / ww
			var col := Color(0.25, 0.2, 0.15, strength * t * t) if dark else Color(1, 1, 1, strength * 0.6 * t * t)
			for yy in h:
				blend(posmod(xx, w), yy, col)


## Value noise in [0,1] (tileable on period px).
static func vnoise(x: float, y: float, period: int, seed := 0) -> float:
	var xi := int(floor(x)); var yi := int(floor(y))
	var fx := x - xi; var fy := y - yi
	var sx := fx * fx * (3.0 - 2.0 * fx); var sy := fy * fy * (3.0 - 2.0 * fy)
	var a := _h(posmod(xi, period), posmod(yi, period), seed)
	var b := _h(posmod(xi + 1, period), posmod(yi, period), seed)
	var c := _h(posmod(xi, period), posmod(yi + 1, period), seed)
	var d := _h(posmod(xi + 1, period), posmod(yi + 1, period), seed)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)


static func _h(x: int, y: int, seed: int) -> float:
	var n := x * 374761393 + y * 668265263 + seed * 2147483647
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


## Fractal noise, tileable over the image size (cells = base cell count across the image).
func fbm(x: float, y: float, cells: int, octaves := 4, seed := 0) -> float:
	var v := 0.0; var amp := 0.5; var tot := 0.0
	var c := cells
	for o in octaves:
		v += amp * vnoise(x / w * c, y / h * c, c, seed + o * 17)
		tot += amp; amp *= 0.5; c *= 2
	return v / tot


func texture(mipmaps := true) -> ImageTexture:
	if mipmaps:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
