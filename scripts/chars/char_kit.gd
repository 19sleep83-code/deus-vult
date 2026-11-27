class_name CharKit
extends RefCounted
## Shared building blocks for the code-built figures (ported from the browser version's helpers and refined):
## limbs, heads, hair, beards, horns, weapons, bows, capes, plus tube / wedge geometry.

const CAPE_SHADER := preload("res://scripts/chars/cape_fx.gdshader")
const NOOUT := Figure.F_NOOUT
const NOSHADOW := Figure.F_NOSHADOW


# ============================================================ materials
static func eye_mat() -> StandardMaterial3D: return MatKit.m(Color("15121a"), {"r": 0.15, "c": 1.0, "outline": false})
static func wood() -> StandardMaterial3D:
	return MatKit.m(Color.WHITE, {"r": 0.7, "c": 0.15, "map": CharTex.get_tex("wood"), "nrm": CharTex.get_tex("wood_n"), "nrm_s": 0.6})
## Neutral leather texture tinted with `col`.
static func leather(col: String, uv := Vector3(2, 2, 1)) -> StandardMaterial3D:
	return MatKit.m(Color(col), {"r": 0.62, "c": 0.18, "map": CharTex.get_tex("leather"), "nrm": CharTex.get_tex("leather_n"), "nrm_s": 0.7, "uv": uv})
## Woven cloth (normal-mapped weave).
static func cloth(col: String, uv := Vector3(8, 8, 1)) -> StandardMaterial3D:
	return MatKit.m(Color(col), {"r": 0.85, "c": 0.0, "nrm": CharTex.get_tex("weave_n"), "nrm_s": 0.5, "uv": uv})
static func orc_skin(col: String) -> StandardMaterial3D:
	return MatKit.m(Color(col), {"r": 0.52, "c": 0.22, "rim": 0.12, "map": CharTex.get_tex("orc_skin"), "nrm": CharTex.get_tex("orc_skin_n"), "nrm_s": 0.8, "uv": Vector3(2, 2, 1)})
static func human_skin(col: String) -> StandardMaterial3D:
	return MatKit.m(Color(col), {"r": 0.5, "c": 0.25, "rim": 0.15, "nrm": CharTex.get_tex("human_skin_n"), "nrm_s": 0.35, "uv": Vector3(2, 2, 1)})
static func hair_mat(col: String, uv := Vector3(3, 1, 1)) -> StandardMaterial3D:
	return MatKit.m(Color(col), {"r": 0.55, "c": 0.3, "map": CharTex.get_tex("hair"), "nrm": CharTex.get_tex("hair_n"), "nrm_s": 0.9, "uv": uv})
## Hammered iron / steel (normal-mapped dents).
static func forged(col: String, r := 0.32, m := 0.6, c := 0.6, uv := Vector3(2, 2, 1)) -> StandardMaterial3D:
	return MatKit.m(Color(col), {"r": r, "m": m, "c": c, "map": CharTex.get_tex("hammered"), "nrm": CharTex.get_tex("hammered_n"), "nrm_s": 0.6, "uv": uv})
static func fur(col: String, uv := Vector3(2, 1, 1)) -> StandardMaterial3D:
	return MatKit.m(Color(col), {"r": 0.95, "c": 0.0, "map": CharTex.get_tex("hair"), "nrm": CharTex.get_tex("hair_n"), "nrm_s": 1.0, "uv": uv})


# ============================================================ small helpers
## Depth of a point on a sphere of radius r at (x, dy) from its centre, slightly flattened.
static func z_on(r: float, x: float, dy: float, sz := 0.95) -> float:
	return sqrt(maxf(0.0, r * r - x * x - dy * dy)) * sz


static func quad(a: Vector2, c: Vector2, b: Vector2, n: int, skip_first := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(1 if skip_first else 0, n + 1):
		var t := float(i) / n
		out.append(a * (1 - t) * (1 - t) + c * 2.0 * t * (1 - t) + b * t * t)
	return out


## Catmull-Rom resample of a polyline (smooth curves through the control points).
static func smooth_path(pts: Array, per_seg := 5) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := pts.size()
	for i in n - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]; var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]; var p3: Vector3 = pts[mini(i + 2, n - 1)]
		for s in per_seg:
			var t := float(s) / per_seg
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[n - 1])
	return out


# ============================================================ geometry
## Tube along a path with per-point radii (parallel-transport frames, smooth normals, caps). u around, v along.
static func tube(pts: PackedVector3Array, radii: PackedFloat32Array, sides := 10, caps := true) -> ArrayMesh:
	var n := pts.size()
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var tan0 := (pts[1] - pts[0]).normalized()
	var nrm := tan0.cross(Vector3.UP if absf(tan0.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in n:
		var tg := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		nrm = (nrm - tg * nrm.dot(tg)).normalized()
		var bi := tg.cross(nrm)
		for k in sides + 1:
			var a := TAU * k / sides
			var d := nrm * cos(a) + bi * sin(a)
			v.append(pts[i] + d * radii[i]); nn.append(d); uv.append(Vector2(float(k) / sides, float(i) / (n - 1)))
	for i in n - 1:
		for k in sides:
			var a := i * (sides + 1) + k
			var b := a + sides + 1
			ix.append_array([a, b, a + 1, a + 1, b, b + 1])
	if caps:
		for end in [0, n - 1]:
			var tg := (pts[1] - pts[0]).normalized() if end == 0 else (pts[n - 1] - pts[n - 2]).normalized()
			var dir := -tg if end == 0 else tg
			var c := v.size()
			v.append(pts[end]); nn.append(dir); uv.append(Vector2(0.5, 0.5))
			for k in sides + 1:
				v.append(v[end * (sides + 1) + k]); nn.append(dir); uv.append(Vector2(0.5, 0.5))
			for k in sides:
				ix.append_array([c, c + 1 + k, c + 2 + k])
	return MeshKit._commit(v, nn, uv, ix)


## Flat polygon with a thickness that varies linearly with x (a wedge: thick at x0, thin at x1). Bbox UVs.
static func wedge(poly: PackedVector2Array, t0: float, t1: float, x0: float, x1: float) -> ArrayMesh:
	var pl := PackedVector2Array(poly)
	if Geometry2D.is_polygon_clockwise(pl):
		pl.reverse()
	var tri := Geometry2D.triangulate_polygon(pl)
	var bb := Rect2(pl[0], Vector2.ZERO)
	for p in pl:
		bb = bb.expand(p)
	var slope := (t1 - t0) / (x1 - x0)
	var th := func(x: float) -> float: return maxf(0.001, t0 + (x - x0) * slope)
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for side in [1.0, -1.0]:
		var base := v.size()
		var fn := Vector3(-slope * 0.5, 0, side).normalized()
		for p in pl:
			v.append(Vector3(p.x, p.y, side * th.call(p.x) * 0.5)); n.append(fn)
			uv.append(Vector2((p.x - bb.position.x) / bb.size.x, 1.0 - (p.y - bb.position.y) / bb.size.y))
		for k in range(0, tri.size(), 3):
			ix.append_array([base + tri[k], base + tri[k + 1], base + tri[k + 2]])
	var cnt := pl.size()
	for k in cnt:
		var a := pl[k]; var b := pl[(k + 1) % cnt]
		var e := (b - a).normalized()
		var wn := Vector3(e.y, -e.x, 0)
		var base := v.size()
		v.append(Vector3(a.x, a.y, th.call(a.x) * 0.5)); v.append(Vector3(b.x, b.y, th.call(b.x) * 0.5))
		v.append(Vector3(a.x, a.y, -th.call(a.x) * 0.5)); v.append(Vector3(b.x, b.y, -th.call(b.x) * 0.5))
		for _i in 4:
			n.append(wn); uv.append(Vector2(0.98, 0.5))
		ix.append_array([base, base + 2, base + 1, base + 1, base + 2, base + 3])
	return MeshKit._commit(v, n, uv, ix)


# ============================================================ limbs
## o: thighR, shinR, mat, shin_mat, foot, fw, fh, fd, knee, boot (bool: rounded toe + sole), wraps (strap material)
static func legs(f: Figure, o: Dictionary) -> void:
	var K := f.K
	var fl: float = K.hipY - K.thigh
	var fw: float = o.get("fw", 0.075); var fh: float = o.get("fh", 0.045); var fd: float = o.get("fd", 0.12)
	for s in ["R", "L"]:
		var lg: Node3D = f.J["leg" + s]
		var sh: Node3D = f.J["shin" + s]
		f.part(lg, MeshKit.capsule(o.thighR, K.thigh * 0.8, 16), o.mat, Vector3(0, -K.thigh / 2.0, 0))
		var sl: float = fl - fh
		f.part(sh, MeshKit.capsule(o.shinR, sl * 0.75, 16), o.get("shin_mat", o.mat), Vector3(0, -sl / 2.0, 0))
		var fy: float = -fl + fh / 2.0
		if o.get("boot", false):
			# boot: rounded upper, toe cap and a darker sole
			f.part(sh, MeshKit.rbox(fw, fh * 0.9, fd * 0.8, 0.022), o.foot, Vector3(0, fy + fh * 0.05, fd * 0.12))
			f.part(sh, MeshKit.sphere(fw * 0.5, 18, 12, 0, TAU, 0, PI / 2), o.foot, Vector3(0, fy - fh * 0.42, fd * 0.5), Vector3.ZERO, Vector3(1, fh * 1.6 / fw, 0.9))
			f.part(sh, MeshKit.rbox(fw * 1.06, fh * 0.22, fd * 1.04, 0.008), MatKit.m(Color("241712"), {"r": 0.8, "c": 0.0}), Vector3(0, fy - fh * 0.42, fd * 0.24))
			f.part(sh, MeshKit.cylinder(o.shinR * 1.18, o.shinR * 1.25, fh * 0.9, 18), o.foot, Vector3(0, fy + fh * 0.75, 0.0))
		else:
			f.part(sh, MeshKit.rbox(fw, fh, fd, 0.02), o.foot, Vector3(0, fy, fd * 0.22))
		if o.has("knee"):
			f.part(sh, MeshKit.sphere(o.shinR * 1.25, 16, 12), o.knee, Vector3(0, 0, 0.01))
		if o.has("wraps"):
			for i in 3:
				var y: float = -sl * (0.25 + i * 0.22)
				f.part(sh, MeshKit.torus(o.shinR * 1.04, 0.008, TAU, 24, 6), o.wraps, Vector3(0, y, 0), Vector3(PI / 2 + 0.25 * (1 if i % 2 else -1), 0, 0), null, NOSHADOW)


## o: upR, foreR, mat, fore_mat, hand, handR, shoulder, shoulderR, cuff, thumb (bool)
static func arms(f: Figure, o: Dictionary) -> void:
	var K := f.K
	for s in ["R", "L"]:
		var sx := -1.0 if s == "R" else 1.0
		var a: Node3D = f.J["arm" + s]; var fo: Node3D = f.J["fore" + s]; var hd: Node3D = f.J["hand" + s]
		f.part(a, MeshKit.capsule(o.upR, K.upper * 0.75, 16), o.mat, Vector3(0, -K.upper / 2.0, 0))
		f.part(fo, MeshKit.capsule(o.foreR, K.fore * 0.7, 16), o.get("fore_mat", o.mat), Vector3(0, -K.fore / 2.0, 0))
		var hr: float = o.handR
		f.part(hd, MeshKit.sphere(hr, 18, 14), o.hand, Vector3(0, -hr * 0.45, 0), Vector3.ZERO, Vector3(1, 1.05, 0.95))
		if o.get("thumb", false):
			f.part(hd, MeshKit.sphere(hr * 0.42, 12, 10), o.hand, Vector3(-sx * hr * 0.55, -hr * 0.2, hr * 0.55), Vector3(0, 0, -sx * 0.5), Vector3(0.9, 1.3, 0.9), NOOUT)
		if o.has("shoulder"):
			f.part(a, MeshKit.sphere(o.get("shoulderR", o.upR * 1.35), 18, 12), o.shoulder, Vector3(0, -0.005, 0))
		if o.has("cuff"):
			f.part(fo, MeshKit.cylinder(o.foreR * 1.25, o.foreR * 1.3, 0.035, 18), o.cuff, Vector3(0, -K.fore + 0.025, 0))


# ============================================================ heads
## Human head. o: skin, cy, r, eyeY, eyeX, eyeR, brow (material), nose, ears, cheeks, mouth, old
static func human_head(f: Figure, head: Node3D, o: Dictionary) -> void:
	var cy: float = o.cy; var r: float = o.r
	var skin: Material = o.skin
	f.part(head, MeshKit.sphere(r, 30, 22), skin, Vector3(0, cy, 0), Vector3.ZERO, Vector3(1, 0.98, 0.95))
	var ey: float = o.get("eyeY", cy - 0.01); var ex: float = o.get("eyeX", r * 0.36); var er: float = o.get("eyeR", r * 0.13)
	var old: bool = o.get("old", false)
	for sx in [-1.0, 1.0]:
		var ez := z_on(r, ex, ey - cy)
		f.part(head, MeshKit.sphere(er, 14, 12), eye_mat(), Vector3(sx * ex, ey, ez - er * 0.15), Vector3(0, sx * 0.3, 0), Vector3(0.8, 1.15, 0.55), NOOUT)
		f.part(head, MeshKit.sphere(er * 0.3, 8, 6), MatKit.glow("ffffff", 0.6), Vector3(sx * ex + er * 0.25, ey + er * 0.4, ez + er * 0.08), Vector3.ZERO, null, NOOUT | NOSHADOW)
		if old:   # heavy eyelids
			f.part(head, MeshKit.sphere(er * 1.05, 14, 8, 0, TAU, 0, PI * 0.5), skin, Vector3(sx * ex, ey + er * 0.15, ez - er * 0.35), Vector3(-0.35, sx * 0.3, 0), Vector3(1.0, 0.8, 0.75), NOOUT)
		if o.has("brow"):
			var bw := er * (3.0 if old else 2.4)
			f.part(head, MeshKit.rbox(bw, er * (0.8 if old else 0.6), er * 0.9, er * 0.3), o.brow, Vector3(sx * ex, ey + er * 2.0, z_on(r, ex, ey + er * 2.0 - cy) - er * 0.1), Vector3(0, sx * 0.3, sx * (0.25 if old else -0.08)), null, NOOUT)
		if o.get("ears", true):
			f.part(head, MeshKit.sphere(r * 0.2, 14, 10), skin, Vector3(sx * r * 0.97, cy - r * 0.05, -r * 0.05), Vector3.ZERO, Vector3(0.55, 1, 0.8))
		if o.get("cheeks", false):
			f.part(head, MeshKit.sphere(r * 0.16, 12, 10), MatKit.m(Color("e8907c"), {"r": 0.6, "c": 0.0}), Vector3(sx * r * 0.55, cy - r * 0.32, z_on(r, r * 0.55, -r * 0.32) - r * 0.08), Vector3.ZERO, Vector3(1, 0.7, 0.4), NOOUT | NOSHADOW)
	if o.get("nose", true):
		var ns := Vector3(0.9, 1.15, 0.9) if old else Vector3(0.9, 0.9, 0.8)
		f.part(head, MeshKit.sphere(r * 0.15, 14, 10), skin, Vector3(0, cy - r * 0.2, z_on(r, 0, -r * 0.2) + r * 0.02), Vector3.ZERO, ns, NOOUT)
	if old:   # forehead wrinkles
		var wr := MatKit.m(Color("b98a6c"), {"r": 0.7, "c": 0.0, "outline": false})
		for i in 2:
			var y := cy + r * (0.42 + i * 0.12)
			f.part(head, MeshKit.torus(z_on(r, 0, y - cy, 1.0) * 0.99, 0.0022, 0.7, 14, 4), wr, Vector3(0, y, 0), Vector3(PI / 2, 0, PI / 2 - 0.35), Vector3(1, 0.95, 1), NOOUT | NOSHADOW)
	if o.get("mouth", false):
		f.part(head, MeshKit.rbox(r * 0.28, r * 0.05, r * 0.05, r * 0.02), MatKit.m(Color("6b2a26"), {"r": 0.6, "c": 0.0}), Vector3(0, cy - r * 0.48, z_on(r, 0, -r * 0.48) - r * 0.01), Vector3(-0.4, 0, 0), null, NOOUT)


## style: short | bun | bald | long | boy | tonsure | receding
static func hair(f: Figure, head: Node3D, style: String, m: Material, cy: float, r: float) -> void:
	if style == "bald":
		return
	var cap_r := r * 1.06
	if style == "tonsure":
		f.part(head, MeshKit.torus(r * 0.8, r * 0.22, TAU, 32), m, Vector3(0, cy + r * 0.38, -r * 0.08), Vector3(PI / 2 + 0.3, 0, 0))
		return
	var theta := 1.15 if style == "receding" else (1.6 if style == "boy" else 1.45)
	var tilt := -0.9 if style == "receding" else -0.55
	var cap_pos := Vector3(0, cy + r * 0.04, -r * 0.03)
	f.part(head, MeshKit.hemi(cap_r, theta, 30), m, cap_pos, Vector3(tilt, 0, 0))
	# rolled hairline along the cap's edge: closes the gap between cap and scalp (no dark rim from the outline shell)
	var rim_c := cap_pos + Basis.from_euler(Vector3(tilt, 0, 0)) * Vector3(0, cap_r * cos(theta), 0)
	f.part(head, MeshKit.torus(cap_r * sin(theta) - r * 0.03, r * 0.075, TAU, 40, 8), m, rim_c, Vector3(tilt - PI / 2, 0, 0))
	match style:
		"receding":
			f.part(head, MeshKit.sphere(r * 0.5, 18, 14), m, Vector3(0, cy - r * 0.1, -r * 0.55), Vector3.ZERO, Vector3(1.6, 1.1, 0.8))
			# wispy tufts over the ears
			for sx in [-1.0, 1.0]:
				f.part(head, MeshKit.sphere(r * 0.3, 14, 10), m, Vector3(sx * r * 0.86, cy + r * 0.1, -r * 0.22), Vector3(0, 0, sx * 0.3), Vector3(0.6, 1.0, 1.1))
		"boy":
			for i in range(-2, 3):
				f.part(head, MeshKit.sphere(r * 0.22, 10, 8), m, Vector3(i * r * 0.22, cy + r * 0.72, r * 0.52), Vector3.ZERO, Vector3(1, 0.6, 1))
		"bun":
			f.part(head, MeshKit.sphere(r * 0.38, 16, 12), m, Vector3(0, cy + r * 0.62, -r * 0.62))
		"long":
			f.part(head, MeshKit.sphere(r * 0.95, 18, 14), m, Vector3(0, cy - r * 0.35, -r * 0.42), Vector3.ZERO, Vector3(1.05, 1.15, 0.6))
			for i in 4:
				f.part(head, MeshKit.sphere(r * 0.17, 10, 8), m, Vector3(r * 0.55, cy - r * (0.9 + i * 0.28), r * 0.05 - i * 0.02))


## Beard with moustache and sideburns; `long` adds flowing locks down the chest.
static func beard(f: Figure, head: Node3D, m: Material, cy: float, r: float, long: bool) -> void:
	f.part(head, MeshKit.sphere(r * 0.62, 22, 16), m, Vector3(0, cy - r * (0.62 if long else 0.5), r * 0.55), Vector3.ZERO, Vector3(1.1, 1.25, 0.65) if long else Vector3(1.15, 0.85, 0.65))
	for sx in [-1.0, 1.0]:
		f.part(head, MeshKit.sphere(r * 0.2, 14, 10), m, Vector3(sx * r * 0.17, cy - r * 0.32, z_on(r, r * 0.17, -r * 0.32) + r * 0.03), Vector3(0, 0, sx * 0.5), Vector3(1.5, 0.6, 0.7))
		f.part(head, MeshKit.sphere(r * 0.3, 14, 10), m, Vector3(sx * r * 0.78, cy - r * 0.25, r * 0.18), Vector3.ZERO, Vector3(0.55, 1.2, 0.8))
		if long:   # drooping moustache ends
			f.part(head, MeshKit.sphere(r * 0.1, 10, 8), m, Vector3(sx * r * 0.36, cy - r * 0.5, z_on(r, r * 0.36, -r * 0.5) + r * 0.06), Vector3(0, 0, sx * 0.2), Vector3(0.8, 1.8, 0.8))
	if long:
		# flowing locks: a tapering column over the chest, slightly parted
		var locks := [[0.0, 1.02, 0.4, 0.66], [-0.16, 0.98, 0.26, 0.6], [0.16, 0.98, 0.26, 0.6], [0.0, 1.32, 0.27, 0.72], [0.04, 1.55, 0.14, 0.76]]
		for l in locks:
			f.part(head, MeshKit.sphere(r * l[2], 18, 14), m, Vector3(r * l[0], cy - r * l[1], r * l[3]), Vector3(0.12, 0, l[0] * 0.8), Vector3(1.05, 1.35, 0.62))


## Orc head: heavy brow, snout, glowing eyes, pointed ears; the lower jaw (underbite, tusks) is its own joint.
static func orc_head(f: Figure, head: Node3D, skin: Material, eyes: Material, r := 0.155, earring := false) -> Node3D:
	var cy := 0.13
	f.part(head, MeshKit.sphere(r, 30, 22), skin, Vector3(0, cy, -0.01), Vector3.ZERO, Vector3(1.1, 0.95, 1))
	f.part(head, MeshKit.capsule(0.034, 0.16, 16), skin, Vector3(0, cy + 0.035, r * 0.82), Vector3(0, 0, PI / 2))
	f.part(head, MeshKit.sphere(0.04, 16, 12), skin, Vector3(0, cy - 0.015, r * 0.95), Vector3.ZERO, Vector3(1.2, 0.8, 0.8))
	var dark := MatKit.m(Color("1d0c06"), {"r": 0.6, "c": 0.0})
	for sx in [-1.0, 1.0]:
		f.part(head, MeshKit.sphere(0.032, 14, 10), dark, Vector3(sx * 0.058, cy + 0.006, r * 0.86), Vector3.ZERO, Vector3(1.2, 0.85, 0.5), NOOUT)
		f.part(head, MeshKit.sphere(0.0205, 12, 10), eyes, Vector3(sx * 0.058, cy + 0.006, r * 0.905), Vector3.ZERO, Vector3(1.15, 0.8, 0.6), NOOUT | NOSHADOW)
		f.part(head, MeshKit.sphere(0.0055, 6, 5), MatKit.glow("fff6d0", 3.0), Vector3(sx * 0.058 + 0.006, cy + 0.012, r * 0.905 + 0.011), Vector3.ZERO, null, NOOUT | NOSHADOW)
		# nostrils
		f.part(head, MeshKit.sphere(0.008, 8, 6), dark, Vector3(sx * 0.016, cy - 0.03, r * 0.95 + 0.026), Vector3.ZERO, Vector3(1, 0.7, 0.6), NOOUT | NOSHADOW)
		# ear with a darker inner hollow
		f.part(head, MeshKit.cone(0.045, 0.15, 14), skin, Vector3(sx * r * 1.05, cy + 0.02, -0.02), Vector3(0.3, 0, -sx * 1.25), Vector3(1, 1, 0.55))
		f.part(head, MeshKit.cone(0.03, 0.1, 10), MatKit.m(Color("2e3d1c"), {"r": 0.7, "c": 0.0, "outline": false}), Vector3(sx * r * 1.1, cy + 0.03, -0.005), Vector3(0.3, 0, -sx * 1.25), Vector3(1, 1, 0.35), NOOUT | NOSHADOW)
		if earring and sx > 0:
			f.part(head, MeshKit.torus(0.016, 0.0045, TAU, 18, 6), MatKit.brass(), Vector3(sx * r * 1.12, cy - 0.005, -0.01), Vector3(0, PI / 2, 0))
	# mouth interior (shows when the jaw drops)
	f.part(head, MeshKit.sphere(0.07, 14, 10), MatKit.m(Color("2a0e0a"), {"r": 0.7, "c": 0.0, "outline": false}), Vector3(0, cy - 0.06, 0.085), Vector3.ZERO, Vector3(1.2, 0.6, 0.9), NOOUT | NOSHADOW)
	var jaw := f.grp("jaw", head, Vector3(0, cy - 0.05, 0.02))
	f.J["jaw"] = jaw
	f.part(jaw, MeshKit.sphere(0.12, 26, 16), skin, Vector3(0, -0.03, 0.05), Vector3.ZERO, Vector3(1.15, 0.62, 0.95))
	f.part(jaw, MeshKit.rbox(0.13, 0.012, 0.03, 0.005), MatKit.m(Color("2a0e0a"), {"r": 0.7, "c": 0.0}), Vector3(0, -0.003, 0.15), Vector3.ZERO, null, NOOUT)
	var tusk := MatKit.m(Color("f3ead0"), {"r": 0.35, "c": 0.4})
	for sx in [-1.0, 1.0]:
		# (a little shorter than the browser version so the tips end just below the eyes in front views)
		f.part(jaw, MeshKit.cone(0.02, 0.06, 12), tusk, Vector3(sx * 0.068, 0.022, 0.137), Vector3(-0.2, 0, sx * 0.05))
		f.part(jaw, MeshKit.cone(0.008, 0.022, 8), tusk, Vector3(sx * 0.022, 0.006, 0.152), Vector3(-0.1, 0, 0), null, NOOUT)
	return jaw


## Tapered curved horn through the control points, with ring texture from base to tip.
static func horn(f: Figure, parent: Node3D, ctrl: Array, r0: float, m: Material) -> void:
	var pts := smooth_path(ctrl, 6)
	var radii := PackedFloat32Array()
	for i in pts.size():
		var t := float(i) / (pts.size() - 1)
		radii.append(lerpf(r0, 0.003, pow(t, 0.9)))
	f.part(parent, tube(pts, radii, 12), m)


# ============================================================ weapons & props
static func _axe_shape() -> PackedVector2Array:
	var s := PackedVector2Array()
	s.append_array(quad(Vector2(0, 0.05), Vector2(0.08, 0.07), Vector2(0.115, 0.1), 10))
	s.append_array(quad(Vector2(0.115, 0.1), Vector2(0.09, 0.0), Vector2(0.115, -0.09), 14, true))
	s.append_array(quad(Vector2(0.115, -0.09), Vector2(0.08, -0.04), Vector2(0, -0.035), 10, true))
	return s


## Wedge-shaped axe head (thick at the eye, thin at the edge) with a polished cutting edge band.
static func axe_head(f: Figure, parent: Node3D, pos: Vector3, rot: Vector3, scl: float, head_mat: Material, edge_mat: Material) -> void:
	var shape := _axe_shape()
	var t0 := 0.022; var t1 := 0.004
	f.part(parent, wedge(shape, t0, t1, 0.0, 0.115), head_mat, pos, rot, Vector3.ONE * scl)
	# edge band = (edge curve .. edge curve shifted inwards) clipped to the head outline
	var edge := quad(Vector2(0.115, 0.1), Vector2(0.09, 0.0), Vector2(0.115, -0.09), 14)
	var band := PackedVector2Array()
	band.append(edge[0] + Vector2(0.01, 0.02))
	band.append_array(edge)
	band.append(edge[edge.size() - 1] + Vector2(0.01, -0.02))
	var inner := PackedVector2Array()
	for i in range(edge.size() - 1, -1, -1):
		inner.append(edge[i] - Vector2(0.02, 0))
	band.append(inner[0] + Vector2(-0.01, -0.02))
	band.append_array(inner)
	band.append(inner[inner.size() - 1] + Vector2(-0.01, 0.02))
	var ccw := PackedVector2Array(shape)
	if Geometry2D.is_polygon_clockwise(ccw):
		ccw.reverse()
	if Geometry2D.is_polygon_clockwise(band):
		band.reverse()
	var clipped := Geometry2D.intersect_polygons(band, ccw)
	for poly in clipped:
		f.part(parent, wedge(poly, t0 + 0.0016, t1 + 0.0016, 0.0, 0.115), edge_mat, pos, rot, Vector3.ONE * scl, NOOUT)


## Axe along hand-local +Z (built along +Y, then turned). Returns the weapon group; sets J.tip at the edge.
static func axe(f: Figure, parent: Node3D, haft := 0.36, head_s := 1.0, double := false, head_mat: Material = null) -> Node3D:
	if head_mat == null:
		head_mat = forged("5d6272", 0.36, 0.75, 0.5)
	var g := f.grp("weapon", parent); g.rotation.x = PI / 2
	f.J["weapon"] = g
	var cy := haft * 0.32
	var iron := MatKit.iron()
	f.part(g, MeshKit.cylinder(0.013, 0.015, haft, 14), wood(), Vector3(0, cy, 0))
	f.part(g, MeshKit.sphere(0.018, 12, 10), iron, Vector3(0, cy - haft / 2.0, 0))
	# leather grip wraps around the hand
	var grip := leather("3f2817", Vector3(1, 1, 1))
	for i in 5:
		f.part(g, MeshKit.torus(0.0148, 0.0042, TAU, 18, 6), grip, Vector3(0, -0.04 + i * 0.019, 0), Vector3(PI / 2 + 0.25, 0, 0), null, NOOUT)
	var hy := cy + haft / 2.0 - 0.05
	var edge := MatKit.m(Color("dfe4ee"), {"r": 0.16, "m": 0.85, "c": 0.9})
	axe_head(f, g, Vector3(0.006, hy, 0), Vector3.ZERO, head_s, head_mat, edge)
	if double:
		axe_head(f, g, Vector3(-0.006, hy, 0), Vector3(0, PI, 0), head_s, head_mat, edge)
		f.part(g, MeshKit.cone(0.014, 0.07 * head_s, 10), iron, Vector3(0, hy + 0.06 * head_s, 0))
	f.part(g, MeshKit.rbox(0.03, 0.06 * head_s, 0.03, 0.006), iron, Vector3(0, hy, 0))
	for sy in [-1.0, 1.0]:
		f.part(g, MeshKit.cylinder(0.017, 0.017, 0.01, 14), iron, Vector3(0, hy + sy * 0.036 * head_s, 0), Vector3.ZERO, null, NOOUT)
	f.J["tip"] = f.grp("tip", g, Vector3(0.006 + 0.095 * head_s, hy, 0))
	return g


static func club(f: Figure, parent: Node3D, len: float, r: float, spikes: int, banded := false) -> Node3D:
	var g := f.grp("weapon", parent); g.rotation.x = PI / 2
	f.J["weapon"] = g
	var w := wood()
	f.part(g, MeshKit.lathe([Vector2(0, -0.06), Vector2(r * 0.32, -0.055), Vector2(r * 0.38, 0.1 * len), Vector2(r * 0.7, 0.55 * len), Vector2(r, 0.85 * len), Vector2(r * 0.9, len * 0.98), Vector2(0, len)], 20), w)
	var rng := RandomNumberGenerator.new(); rng.seed = spikes * 7 + int(round(len * 100))
	for i in spikes:
		var a := rng.randf() * TAU; var y := len * (0.55 + rng.randf() * 0.4)
		var rad := r * (0.7 + (y / len - 0.55) * 0.9)
		var sp := f.part(g, MeshKit.cone(r * 0.16, r * 0.55, 8), MatKit.iron() if banded else w, Vector3(sin(a) * rad, y, cos(a) * rad))
		sp.quaternion = Quaternion(Vector3.UP, Vector3(sin(a), 0.15, cos(a)).normalized())
	if banded:
		f.part(g, MeshKit.torus(r * 0.72, r * 0.09, TAU, 24), MatKit.iron(), Vector3(0, len * 0.55, 0), Vector3(PI / 2, 0, 0))
		f.part(g, MeshKit.torus(r * 0.98, r * 0.1, TAU, 24), MatKit.iron(), Vector3(0, len * 0.86, 0), Vector3(PI / 2, 0, 0))
	f.J["tip"] = f.grp("tip", g, Vector3(0, len, 0))
	return g


## Recurve bow along hand-local Z (vertical while aiming), string side = +Y (towards the archer).
## Joints: bow, strT, strB (string halves, scaled to length), arrow (nocked arrow, moved by the draw).
static func bow(f: Figure, parent: Node3D, L := 0.42) -> Node3D:
	var g := f.grp("bow", parent)
	f.J["bow"] = g
	var limb := MatKit.m(Color("6b3f1f"), {"r": 0.5, "c": 0.35, "map": CharTex.get_tex("wood"), "nrm": CharTex.get_tex("wood_n"), "nrm_s": 0.5})
	# quadratic belly with slightly recurved tips
	var pts := PackedVector3Array(); var radii := PackedFloat32Array()
	var n := 24
	for i in n + 1:
		var t := float(i) / n
		var z := lerpf(-L / 2.0, L / 2.0, t)
		var y := 0.01 * (1 - t) * (1 - t) + 2.0 * t * (1 - t) * -0.11 + 0.01 * t * t
		var e := absf(t - 0.5) * 2.0
		y -= pow(e, 6.0) * 0.012   # recurve
		pts.append(Vector3(0, y, z))
		radii.append(lerpf(0.012, 0.0065, e))
	f.part(g, tube(pts, radii, 8), limb)
	f.part(g, MeshKit.cylinder(0.0165, 0.0165, 0.075, 14), leather("3f2817", Vector3(1, 1, 1)), Vector3(0, -0.05, 0), Vector3(PI / 2, 0, 0))
	var horn_m := MatKit.m(Color("e6dcc0"), {"r": 0.4, "c": 0.4})
	for sz in [-1.0, 1.0]:
		f.part(g, MeshKit.sphere(0.009, 10, 8), horn_m, Vector3(0, 0.004, sz * L / 2.0), Vector3.ZERO, Vector3(1, 1, 1.6), NOOUT)
	var sm := MatKit.m(Color("e8e0c8"), {"r": 0.8, "c": 0.0})
	var st := f.grp("strT", g, Vector3(0, 0.01, L / 2.0))
	var sb := f.grp("strB", g, Vector3(0, 0.01, -L / 2.0))
	st.set_meta("half", L / 2.0); sb.set_meta("half", L / 2.0)
	for sg in [st, sb]:
		f.part(sg, MeshKit.cylinder(0.0032, 0.0032, 1.0, 5), sm, Vector3(0, 0.5, 0), Vector3.ZERO, null, NOOUT | NOSHADOW)
	f.J["strT"] = st; f.J["strB"] = sb
	st.rotation.x = -PI / 2; st.scale.y = L / 2.0
	sb.rotation.x = PI / 2; sb.scale.y = L / 2.0
	var ar := f.grp("arrow", g, Vector3(0, 0.01, 0))
	f.J["arrow"] = ar
	arrow(f, ar, 0.32)
	ar.visible = false
	return g


## Arrow pointing down -Y from the nock at the origin.
static func arrow(f: Figure, parent: Node3D, len := 0.32) -> void:
	f.part(parent, MeshKit.cylinder(0.0048, 0.0048, len, 6), wood(), Vector3(0, -len / 2.0, 0), Vector3.ZERO, null, NOOUT)
	f.part(parent, MeshKit.cone(0.012, 0.035, 4), MatKit.iron(), Vector3(0, -len - 0.01, 0), Vector3(PI, PI / 4, 0), Vector3(1, 1, 0.4))
	var fl := MatKit.plastic("c43a2a")
	for i in 3:
		f.part(parent, MeshKit.rbox(0.0025, 0.05, 0.016, 0.001), fl, Vector3(0, -0.03, 0), Vector3(0, i * TAU / 3.0, 0), null, NOOUT)
	f.part(parent, MeshKit.sphere(0.0055, 6, 5), MatKit.m(Color("e8e0c8"), {"r": 0.8, "c": 0.0}), Vector3(0, -0.002, 0), Vector3.ZERO, null, NOOUT | NOSHADOW)


# ============================================================ cape
## Shader-driven cloth cape hanging from the shoulders. spec: w0, w1, len, y, z, wrap, rest, tex, nrm, nrm_s, cut
## (alpha cut for ragged hems), rough, uv, collar (material for a fur collar).
static func cape(f: Figure, spine: Node3D, spec: Dictionary) -> MeshInstance3D:
	var cg := f.grp("cape", spine, Vector3(0, spec.y, spec.z))
	var cm := ShaderMaterial.new()
	cm.shader = CAPE_SHADER
	cm.set_shader_parameter("albedo_tex", spec.tex)
	for k in ["w0", "w1", "len", "wrap", "rest"]:
		cm.set_shader_parameter(k, spec[k])
	if spec.has("nrm"):
		cm.set_shader_parameter("normal_tex", spec.nrm)
		cm.set_shader_parameter("normal_s", spec.get("nrm_s", 1.0))
	cm.set_shader_parameter("alpha_cut", spec.get("cut", 0.0))
	cm.set_shader_parameter("roughness_v", spec.get("rough", 0.85))
	cm.set_shader_parameter("uv_scale", spec.get("uv", Vector2.ONE))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.subdivide_width = 16; pm.subdivide_depth = 14
	mi.mesh = pm
	mi.material_override = cm
	mi.custom_aabb = AABB(Vector3(-0.45, -0.75, -0.65), Vector3(0.9, 0.85, 0.95))
	mi.set_meta("nomerge", true)
	cg.add_child(mi)
	f.cape_mat = cm
	f.J["cape"] = cg
	if spec.has("collar"):
		for i in 13:
			var a := -PI * 0.66 + float(i) / 12.0 * PI * 1.32
			var s := 1.0 + 0.18 * sin(i * 2.3)
			f.part(spine, MeshKit.sphere(0.052 * s, 16, 12), spec.collar, Vector3(sin(a) * 0.155, spec.y + 0.008 + 0.01 * cos(i * 1.7), cos(a) * 0.125 + 0.004), Vector3(0.3, a, 0.2 * sin(i * 1.3)), Vector3(1.0, 0.82, 1.15))
	return mi
