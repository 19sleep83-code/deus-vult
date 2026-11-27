class_name MeshKit
extends RefCounted
## Procedural geometry for the code-built models.
## Conventions (same as the original browser version): Y up, the front of a figure faces +Z.
## All generators return an ArrayMesh with one surface (vertex, normal, uv, tangent).

const TAU_ := PI * 2.0


static func _commit(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in verts.size():
		st.set_normal(norms[i])
		st.set_uv(uvs[i])
		st.add_vertex(verts[i])
	for i in idx:
		st.add_index(i)
	st.generate_tangents()
	return _fix_winding(st.commit())


## Sphere segment (three.js layout: seam at -X, u = 0.25 faces +Z... ). theta = from the top (0) down to PI.
static func sphere(r: float, w: int = 20, h: int = 14, phi_start := 0.0, phi_len := TAU_, theta_start := 0.0, theta_len := PI) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for j in h + 1:
		var t := float(j) / h
		var th := theta_start + t * theta_len
		for i in w + 1:
			var u := float(i) / w
			var ph := phi_start + u * phi_len
			var d := Vector3(-cos(ph) * sin(th), cos(th), sin(ph) * sin(th))   # same layout as three.js
			v.append(d * r); n.append(d); uv.append(Vector2(u, t))
	for j in h:
		for i in w:
			var a := j * (w + 1) + i
			var b := a + w + 1
			ix.append_array([a, a + 1, b, a + 1, b + 1, b])
	return _commit(v, n, uv, ix)


static func hemi(r: float, theta := PI / 2.0, w := 22) -> ArrayMesh:
	return sphere(r, w, 10, 0.0, TAU_, 0.0, theta)


## Surface of revolution around Y. pts = [Vector2(radius, y)] from bottom to top. u = 0.5 faces +Z.
static func lathe(pts: Array, seg := 28) -> ArrayMesh:
	var q: Array = pts.duplicate()
	if q[0].y > q[q.size() - 1].y:
		q.reverse()
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	# profile normals (2D) per point, averaged from adjacent segments
	var pn: Array[Vector2] = []
	for k in q.size():
		var a: Vector2 = q[max(k - 1, 0)]
		var b: Vector2 = q[min(k + 1, q.size() - 1)]
		var d := (b - a).normalized()
		pn.append(Vector2(d.y, -d.x))
	var total := 0.0
	var acc: Array[float] = [0.0]
	for k in range(1, q.size()):
		total += (q[k] - q[k - 1]).length()
		acc.append(total)
	for k in q.size():
		var p: Vector2 = q[k]
		for i in seg + 1:
			var u := float(i) / seg
			var ph := PI + u * TAU_
			var s := sin(ph); var c := cos(ph)
			v.append(Vector3(max(p.x, 0.0001) * s, p.y, max(p.x, 0.0001) * c))
			n.append(Vector3(pn[k].x * s, pn[k].y, pn[k].x * c).normalized())
			uv.append(Vector2(u, 1.0 - float(k) / (q.size() - 1)))   # index-based like three.js
	for k in q.size() - 1:
		for i in seg:
			var a := k * (seg + 1) + i
			var b := a + seg + 1
			ix.append_array([a, b, a + 1, a + 1, b, b + 1])
	return _commit(v, n, uv, ix)


static func cylinder(rt: float, rb: float, h: float, s := 18, caps := true) -> ArrayMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = s; m.rings = 1
	m.cap_top = caps; m.cap_bottom = caps
	return _to_array(m)


static func cone(r: float, h: float, s := 12) -> ArrayMesh:
	return cylinder(0.0, r, h, s)


## Capsule like three.js: radius + straight middle length (total height = len + 2r).
static func capsule(r: float, len: float, rs := 14) -> ArrayMesh:
	var m := CapsuleMesh.new()
	m.radius = r; m.height = len + 2.0 * r; m.radial_segments = rs; m.rings = 6
	return _to_array(m)


## Torus in the XY plane (axis = Z), like three.js TorusGeometry. arc < TAU makes a partial ring starting at +X.
static func torus(R: float, r: float, arc := TAU_, ts := 28, rs := 10) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for j in rs + 1:
		var b := float(j) / rs * TAU_
		for i in ts + 1:
			var a := float(i) / ts * arc
			var c := Vector3(cos(a) * R, sin(a) * R, 0)
			var p := Vector3((R + r * cos(b)) * cos(a), (R + r * cos(b)) * sin(a), r * sin(b))
			v.append(p); n.append((p - c).normalized()); uv.append(Vector2(float(i) / ts, float(j) / rs))
	for j in rs:
		for i in ts:
			var a := (ts + 1) * j + i
			var b := (ts + 1) * (j + 1) + i
			ix.append_array([a, b, a + 1, b, b + 1, a + 1])
	return _commit(v, n, uv, ix)


## Box with rounded edges (radius rad), built from a subdivided cube pushed out from an inner box.
static func rbox(w: float, h: float, d: float, rad := 0.008, sub := 3) -> ArrayMesh:
	rad = min(rad, w / 2.01, h / 2.01, d / 2.01)
	var inner := Vector3(w, h, d) * 0.5 - Vector3.ONE * rad
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	var res := sub * 2 + 2
	for f in dirs:
		var fn: Vector3 = f
		var ua := Vector3.UP if absf(fn.y) < 0.5 else Vector3.BACK
		var ub := fn.cross(ua)
		var base := v.size()
		for j in res + 1:
			for i in res + 1:
				var s := float(i) / res * 2.0 - 1.0
				var t := float(j) / res * 2.0 - 1.0
				var cpt: Vector3 = fn + ub * s + ua * t   # point on the unit cube face
				var hx := Vector3(w, h, d) * 0.5
				var p := Vector3(cpt.x * hx.x, cpt.y * hx.y, cpt.z * hx.z)
				var q := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
				var dn := p - q
				if dn.length() < 0.000001:
					dn = fn
				dn = dn.normalized()
				v.append(q + dn * rad); n.append(dn); uv.append(Vector2(float(i) / res, float(j) / res))
		for j in res:
			for i in res:
				var a := base + j * (res + 1) + i
				var b := a + res + 1
				ix.append_array([a, a + 1, b, a + 1, b + 1, b])
	# fix winding: SurfaceTool expects clockwise front faces in Godot
	var m := _commit(v, n, uv, ix)
	return _fix_winding(m)


## Flat polygon extruded along Z (centred), with side walls. poly: PackedVector2Array (counter-clockwise).
static func extrude(poly: PackedVector2Array, depth: float) -> ArrayMesh:
	var tri := Geometry2D.triangulate_polygon(poly)
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bb = bb.expand(p)
	for side in [1.0, -1.0]:
		var base := v.size()
		for p in poly:
			v.append(Vector3(p.x, p.y, side * depth * 0.5)); n.append(Vector3(0, 0, side))
			uv.append(Vector2((p.x - bb.position.x) / bb.size.x, 1.0 - (p.y - bb.position.y) / bb.size.y))
		for k in range(0, tri.size(), 3):
			if side > 0:
				ix.append_array([base + tri[k], base + tri[k + 1], base + tri[k + 2]])
			else:
				ix.append_array([base + tri[k], base + tri[k + 2], base + tri[k + 1]])
	var cnt := poly.size()
	for k in cnt:
		var a := poly[k]; var b := poly[(k + 1) % cnt]
		var e := (b - a).normalized()
		var nn := Vector3(e.y, -e.x, 0)
		var base := v.size()
		v.append(Vector3(a.x, a.y, depth * 0.5)); v.append(Vector3(b.x, b.y, depth * 0.5))
		v.append(Vector3(a.x, a.y, -depth * 0.5)); v.append(Vector3(b.x, b.y, -depth * 0.5))
		for _i in 4:
			n.append(nn); uv.append(Vector2.ZERO)
		ix.append_array([base, base + 2, base + 1, base + 1, base + 2, base + 3])
	return _fix_winding(_commit(v, n, uv, ix))


## A curved cloth panel on a cylinder around the body axis (front = +Z), open-ended.
static func panel(r0: float, r1: float, h: float, arc: float, seg := 16) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for j in 2:
		var y := -h * 0.5 + h * j
		var r := r0 if j == 0 else r1
		for i in seg + 1:
			var a := -arc * 0.5 + arc * float(i) / seg
			v.append(Vector3(sin(a) * r, y, cos(a) * r)); n.append(Vector3(sin(a), 0, cos(a))); uv.append(Vector2(float(i) / seg, 1.0 - j))
	for i in seg:
		ix.append_array([i, i + seg + 1, i + 1, i + 1, i + seg + 1, i + seg + 2])
	return _fix_winding(_commit(v, n, uv, ix))


static func _to_array(m: PrimitiveMesh) -> ArrayMesh:
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.get_mesh_arrays())
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.generate_tangents()
	return st.commit()


## Make every triangle face along its vertex normals (Godot culls counter-clockwise faces).
static func _fix_winding(m: ArrayMesh) -> ArrayMesh:
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array
	if arr[Mesh.ARRAY_INDEX] == null:
		ix = PackedInt32Array(range(v.size()))
	else:
		ix = arr[Mesh.ARRAY_INDEX]
	for k in range(0, ix.size(), 3):
		var a := v[ix[k]]; var b := v[ix[k + 1]]; var c := v[ix[k + 2]]
		var fn := (b - a).cross(c - a)
		var avg := n[ix[k]] + n[ix[k + 1]] + n[ix[k + 2]]
		if fn.dot(avg) > 0.0:   # Godot: front faces are clockwise -> geometric normal points inward
			var t := ix[k + 1]; ix[k + 1] = ix[k + 2]; ix[k + 2] = t
	arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out
