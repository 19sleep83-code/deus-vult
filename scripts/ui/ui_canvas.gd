class_name UiCanvas
extends RefCounted
## Float RGBA canvas for the procedural UI textures: "over" compositing, signed distance helpers,
## tileable noise and height-field lighting (embossed metal, wax and enamel).

var w: int
var h: int
var px := PackedFloat32Array()  # straight (non-premultiplied) RGBA, row major

const LIGHT := Vector3(-0.42, -0.62, 0.66)


func _init(width: int, height: int) -> void:
	w = width
	h = height
	px.resize(w * h * 4)
	px.fill(0.0)


func over(x: int, y: int, c: Color) -> void:
	if c.a <= 0.0005 or x < 0 or y < 0 or x >= w or y >= h:
		return
	var i := (y * w + x) * 4
	var da := px[i + 3]
	var ia := 1.0 - c.a
	var oa := c.a + da * ia
	px[i] = (c.r * c.a + px[i] * da * ia) / oa
	px[i + 1] = (c.g * c.a + px[i + 1] * da * ia) / oa
	px[i + 2] = (c.b * c.a + px[i + 2] * da * ia) / oa
	px[i + 3] = oa


## Pixel colour (straight alpha).
func get_c(x: int, y: int) -> Color:
	var i := (clampi(y, 0, h - 1) * w + clampi(x, 0, w - 1)) * 4
	return Color(px[i], px[i + 1], px[i + 2], px[i + 3])


func set_c(x: int, y: int, c: Color) -> void:
	var i := (y * w + x) * 4
	px[i] = c.r; px[i + 1] = c.g; px[i + 2] = c.b; px[i + 3] = c.a


## Multiplies the alpha of every pixel by m(x, y) (used for masks / fades).
func mul_alpha(x: int, y: int, m: float) -> void:
	var i := (y * w + x) * 4 + 3
	px[i] *= m


func image() -> Image:
	var b := PackedByteArray()
	b.resize(w * h * 4)
	for i in w * h * 4:
		b[i] = clampi(int(px[i] * 255.0 + 0.5), 0, 255)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)


## Soft drop shadow of everything already painted (offset, blur radius in px, strength).
func drop_shadow(ox: int, oy: int, radius: int, strength: float) -> void:
	var a := PackedFloat32Array()
	a.resize(w * h)
	for i in w * h:
		a[i] = px[i * 4 + 3]
	a = _blur(a, w, h, radius)
	var old := px.duplicate()
	px.fill(0.0)
	for y in h:
		for x in w:
			var sx := x - ox; var sy := y - oy
			var sa := 0.0
			if sx >= 0 and sy >= 0 and sx < w and sy < h:
				sa = a[sy * w + sx] * strength
			if sa > 0.0:
				set_c(x, y, Color(0.04, 0.02, 0.01, minf(sa, 1.0)))
			var i := (y * w + x) * 4
			over(x, y, Color(old[i], old[i + 1], old[i + 2], old[i + 3]))


static func _blur(a: PackedFloat32Array, bw: int, bh: int, r: int) -> PackedFloat32Array:
	if r <= 0:
		return a
	var tmp := PackedFloat32Array(); tmp.resize(bw * bh)
	var out := PackedFloat32Array(); out.resize(bw * bh)
	for _pass in 2:
		for y in bh:
			for x in bw:
				var s := 0.0
				for k in range(-r, r + 1):
					s += a[y * bw + clampi(x + k, 0, bw - 1)]
				tmp[y * bw + x] = s / (2 * r + 1)
		for y in bh:
			for x in bw:
				var s := 0.0
				for k in range(-r, r + 1):
					s += tmp[clampi(y + k, 0, bh - 1) * bw + x]
				out[y * bw + x] = s / (2 * r + 1)
		a = out.duplicate()
	return out


# --- signed distances (negative inside) -------------------------------------------------------

static func sd_box(p: Vector2, half: Vector2, r := 0.0) -> float:
	var q := Vector2(absf(p.x), absf(p.y)) - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func sd_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var pa := p - a; var ba := b - a
	var t := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * t).length()


## Heart, tip at (0,0), lobes reach y ~ 1.1 (y up), width ~ +-0.62.
static func sd_heart(p: Vector2) -> float:
	p.x = absf(p.x)
	if p.y + p.x > 1.0:
		return (p - Vector2(0.25, 0.75)).length() - sqrt(2.0) / 4.0
	var m := 0.5 * maxf(p.x + p.y, 0.0)
	return sqrt(minf((p - Vector2(0.0, 1.0)).length_squared(), (p - Vector2(m, m)).length_squared())) * signf(p.x - p.y)


static func sd_poly(p: Vector2, v: PackedVector2Array) -> float:
	var d := (p - v[0]).length_squared()
	var s := 1.0
	var j := v.size() - 1
	for i in v.size():
		var e := v[j] - v[i]
		var ww := p - v[i]
		var b := ww - e * clampf(ww.dot(e) / e.dot(e), 0.0, 1.0)
		d = minf(d, b.length_squared())
		var c1 := p.y >= v[i].y
		var c2 := p.y < v[j].y
		var c3 := e.x * ww.y > e.y * ww.x
		if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
			s = -s
		j = i
	return s * sqrt(d)


## Cross pattée outline (unit half-size), scaled by s around c.
static func pattee_poly(c: Vector2, s: float, inner := 0.15, outer := 0.44, notch := 0.86) -> PackedVector2Array:
	var base := [
		Vector2(inner, -inner), Vector2(outer, -1), Vector2(0, -notch), Vector2(-outer, -1),
		Vector2(-inner, -inner), Vector2(-1, -outer), Vector2(-notch, 0), Vector2(-1, outer),
		Vector2(-inner, inner), Vector2(-outer, 1), Vector2(0, notch), Vector2(outer, 1),
		Vector2(inner, inner), Vector2(1, outer), Vector2(notch, 0), Vector2(1, -outer)]
	var out := PackedVector2Array()
	for b in base:
		out.append(c + b * s)
	return out


## Coverage from a signed distance (1px antialiasing).
static func cov(d: float, soft := 0.75) -> float:
	return clampf(0.5 - d / (2.0 * soft), 0.0, 1.0)


# --- noise -------------------------------------------------------------------------------------

## Seamless fractal noise (0..1) of size nw x nh.
static func noise(nw: int, nh: int, freq: float, octaves: int, seed: int, cellular := false) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = octaves
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	var img := n.get_seamless_image(nw, nh, false, false, 0.15, true)
	img.convert(Image.FORMAT_L8)
	var d := img.get_data()
	var out := PackedFloat32Array()
	out.resize(d.size())
	for i in d.size():
		out[i] = d[i] / 255.0
	return out


## Bilinear wrap-around lookup.
static func samp(a: PackedFloat32Array, aw: int, ah: int, x: float, y: float) -> float:
	var x0 := floori(x); var y0 := floori(y)
	var fx := x - x0; var fy := y - y0
	var xa := posmod(x0, aw); var xb := posmod(x0 + 1, aw)
	var ya := posmod(y0, ah) * aw; var yb := posmod(y0 + 1, ah) * aw
	return lerpf(lerpf(a[ya + xa], a[ya + xb], fx), lerpf(a[yb + xa], a[yb + xb], fx), fy)


# --- height field lighting ----------------------------------------------------------------------

## Returns Vector2(diffuse, specular) for a height buffer hb (w x h) at (x, y).
static func light_at(hb: PackedFloat32Array, bw: int, bh: int, x: int, y: int, k: float, shin := 24.0) -> Vector2:
	var hl := hb[y * bw + maxi(x - 1, 0)]
	var hr := hb[y * bw + mini(x + 1, bw - 1)]
	var hu := hb[maxi(y - 1, 0) * bw + x]
	var hd := hb[mini(y + 1, bh - 1) * bw + x]
	var n := Vector3((hl - hr) * k, (hu - hd) * k, 1.0).normalized()
	var l := LIGHT.normalized()
	var diff := maxf(n.dot(l), 0.0)
	var hv := (l + Vector3(0, 0, 1)).normalized()
	var spec := pow(maxf(n.dot(hv), 0.0), shin)
	return Vector2(diff, spec)


## Metal colouring helper: base tint lit by diffuse + spec.
static func metal(base: Color, hi: Color, lit: Vector2, amb := 0.35) -> Color:
	var c := base * (amb + lit.x * 0.9)
	c = c.lerp(hi, clampf(lit.y, 0.0, 1.0))
	c.a = 1.0
	return c
