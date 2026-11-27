class_name KnightBuilder
extends RefCounted
## Ser Halvard, last knight of the Order of the White Watch: great helm with brass cross, white surcoat with
## red cross pattée over mail, white cape, longsword and kite shield. Built entirely in code.

const CAPE_SHADER := preload("res://scripts/chars/cape_fx.gdshader")   # cape.gdshader + hit flash / tint


static func build() -> Figure:
	var f := Figure.new()
	f.name = "Halvard"
	f.kind = "knight"
	f.skeleton()
	var J := f.J
	var K := f.K
	MatKit.outline_amount = 0.0052   # ≈ 1.3 cm in world space after the figure scale
	var mail := MatKit.m(Color.WHITE, {"r": 0.42, "m": 0.75, "c": 0.15, "map": CharTex.get_tex("mail"), "nrm": CharTex.get_tex("mail_n"), "nrm_s": 0.8, "uv": Vector3(3, 3, 1)})
	var steel := MatKit.steel()
	var dsteel := MatKit.dsteel()
	var brass := MatKit.brass()
	var leather := MatKit.leather()
	var dleather := MatKit.m(Color.WHITE, {"r": 0.7, "c": 0.12, "map": CharTex.get_tex("dleather")})
	var surcoat := MatKit.m(Color.WHITE, {"r": 0.82, "c": 0.0, "map": CharTex.get_tex("surcoat")})
	var skirt_m := MatKit.m(Color.WHITE, {"r": 0.82, "c": 0.0, "map": CharTex.get_tex("skirt")})
	var slit := MatKit.dark()

	# --- legs (mail chausses, steel knee cops, sabatons)
	var fl: float = K.hipY - K.thigh
	for s in ["R", "L"]:
		var lg: Node3D = J["leg" + s]
		var sh: Node3D = J["shin" + s]
		f.part(lg, MeshKit.capsule(0.046, K.thigh * 0.8), mail, Vector3(0, -K.thigh / 2, 0))
		var fh := 0.045
		var sl := fl - fh
		f.part(sh, MeshKit.capsule(0.042, sl * 0.75), mail, Vector3(0, -sl / 2, 0))
		# sabaton: rounded box + lames
		f.part(sh, MeshKit.rbox(0.075, fh, 0.12, 0.02), dsteel, Vector3(0, -fl + fh / 2, 0.026))
		for i in 2:
			f.part(sh, MeshKit.rbox(0.078, 0.012, 0.05, 0.005), steel, Vector3(0, -fl + fh + 0.002 - i * 0.012, 0.05 + i * 0.012), Vector3(0.5, 0, 0), null, Figure.F_NOOUT)
		# knee cop with a little wing
		f.part(sh, MeshKit.sphere(0.052, 18, 12), steel, Vector3(0, 0, 0.012), Vector3.ZERO, Vector3(1, 1, 0.85))
		f.part(sh, MeshKit.rbox(0.06, 0.04, 0.012, 0.005), steel, Vector3(0.0, 0.0, 0.05), Vector3(0, 0, PI / 4), null, Figure.F_NOOUT)

	# --- hips + surcoat skirt
	f.part(J.pelvis, MeshKit.sphere(0.11, 20, 14), mail, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.8, 0.85))
	var skirt := f.grp("skirt", J.pelvis, Vector3(0, 0.06, 0))
	J["skirt"] = skirt
	f.part(skirt, MeshKit.lathe([Vector2(0.118, 0), Vector2(0.135, -0.06), Vector2(0.158, -0.13), Vector2(0.166, -0.155), Vector2(0.12, -0.152)], 36), skirt_m)

	# --- torso: surcoat over mail
	f.part(J.spine, MeshKit.lathe([Vector2(0, -0.01), Vector2(0.118, -0.01), Vector2(0.13, 0.05), Vector2(0.148, 0.13), Vector2(0.148, 0.18), Vector2(0.12, 0.225), Vector2(0.07, 0.25), Vector2(0, 0.255)], 36), surcoat)
	f.part(J.spine, MeshKit.cylinder(0.085, 0.11, 0.05, 24), mail, Vector3(0, 0.235, 0))
	# belts with buckles and a hanging strap
	f.part(J.spine, MeshKit.torus(0.128, 0.013, TAU, 36), leather, Vector3(0, 0.012, 0), Vector3(PI / 2, 0, 0))
	f.part(J.spine, MeshKit.rbox(0.035, 0.03, 0.012, 0.004), brass, Vector3(0, 0.012, 0.13))
	f.part(J.pelvis, MeshKit.torus(0.135, 0.011, TAU, 36), dleather, Vector3(0, 0.04, 0.0), Vector3(PI / 2 + 0.18, 0.2, 0))
	f.part(J.pelvis, MeshKit.rbox(0.03, 0.026, 0.01, 0.004), brass, Vector3(-0.03, 0.025, 0.135), Vector3(0, 0, 0.2))
	# scabbard at the left hip (the sword is drawn)
	f.part(J.pelvis, MeshKit.rbox(0.034, 0.3, 0.02, 0.008), dleather, Vector3(0.15, -0.06, -0.03), Vector3(0.35, 0, 0.12))
	f.part(J.pelvis, MeshKit.rbox(0.04, 0.03, 0.026, 0.006), brass, Vector3(0.163, -0.19, -0.075), Vector3(0.35, 0, 0.12))

	# --- arms (mail, steel couters and gauntlets)
	for s in ["R", "L"]:
		var a: Node3D = J["arm" + s]
		var fo: Node3D = J["fore" + s]
		var hd: Node3D = J["hand" + s]
		f.part(a, MeshKit.capsule(0.042, K.upper * 0.75), mail, Vector3(0, -K.upper / 2, 0))
		f.part(fo, MeshKit.capsule(0.04, K.fore * 0.7), mail, Vector3(0, -K.fore / 2, 0))
		f.part(hd, MeshKit.sphere(0.044, 16, 12), dsteel, Vector3(0, -0.044 * 0.45, 0), Vector3.ZERO, Vector3(1, 1.05, 0.95))
		f.part(a, MeshKit.sphere(0.056, 16, 12), mail, Vector3(0, -0.005, 0))
		f.part(fo, MeshKit.cylinder(0.05, 0.052, 0.035, 16), dsteel, Vector3(0, -K.fore + 0.025, 0))
		f.part(fo, MeshKit.sphere(0.034, 12, 10), steel, Vector3(0, 0.0, -0.018), Vector3.ZERO, Vector3(1, 1, 0.8))  # couter

	# --- great helm: flat top, eye slits, brass brow band + vertical strip, breathing holes, rivets
	var head: Node3D = J.head
	f.part(head, MeshKit.lathe([Vector2(0, -0.03), Vector2(0.15, -0.03), Vector2(0.162, 0.0), Vector2(0.168, 0.12), Vector2(0.166, 0.255), Vector2(0.158, 0.285), Vector2(0.12, 0.297), Vector2(0, 0.3)], 48), steel)
	f.part(head, MeshKit.cylinder(0.124, 0.124, 0.012, 36), MatKit.metal("dde1ea"), Vector3(0, 0.298, 0))
	for sx in [-1.0, 1.0]:
		var a: float = sx * 0.4
		f.part(head, MeshKit.rbox(0.115, 0.032, 0.05, 0.01), slit, Vector3(sin(a) * 0.152, 0.168, cos(a) * 0.152), Vector3(0, a, 0), null, Figure.F_NOOUT)
	f.part(head, MeshKit.torus(0.169, 0.012, PI * 0.75, 30), brass, Vector3(0, 0.205, 0), Vector3(PI / 2, 0, PI * 0.125))
	f.part(head, MeshKit.rbox(0.034, 0.25, 0.02, 0.008), brass, Vector3(0, 0.12, 0.165))
	f.part(head, MeshKit.rbox(0.03, 0.02, 0.05, 0.006), brass, Vector3(0, 0.285, 0.14), Vector3(0.6, 0, 0))
	f.part(head, MeshKit.rbox(0.03, 0.012, 0.25, 0.005), brass, Vector3(0, 0.302, 0.0))
	for i in 10:
		var sx := 1.0 if i < 5 else -1.0
		var ii := i % 5
		var col := float(ii) if ii < 3 else ii - 2.5
		var row := 0 if ii < 3 else 1
		var a := sx * (0.3 + col * 0.17)
		f.part(head, MeshKit.sphere(0.0065, 8, 6), slit, Vector3(sin(a) * 0.167, 0.085 - row * 0.032, cos(a) * 0.167), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)
	for i in 12:
		var a := float(i) / 12.0 * TAU
		f.part(head, MeshKit.sphere(0.008, 8, 6), brass, Vector3(sin(a) * 0.163, 0.01, cos(a) * 0.163), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)

	# --- cape (shader driven) + brass clasps
	var cg := f.grp("cape", J.spine, Vector3(0, 0.225, -0.105))
	var cm := ShaderMaterial.new()
	cm.shader = CAPE_SHADER
	cm.set_shader_parameter("albedo_tex", CharTex.get_tex("cape"))
	cm.set_shader_parameter("w0", 0.24); cm.set_shader_parameter("w1", 0.38); cm.set_shader_parameter("len", 0.5)
	cm.set_shader_parameter("wrap", 0.07); cm.set_shader_parameter("rest", 0.22)
	var cape := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.subdivide_width = 14; pm.subdivide_depth = 12
	cape.mesh = pm
	cape.material_override = cm
	cape.custom_aabb = AABB(Vector3(-0.4, -0.7, -0.6), Vector3(0.8, 0.8, 0.9))
	cape.set_meta("nomerge", true)
	cg.add_child(cape)
	f.cape_mat = cm
	J["cape"] = cg
	for sx in [-1.0, 1.0]:
		f.part(J.spine, MeshKit.sphere(0.02, 12, 10), brass, Vector3(sx * 0.1, 0.225, 0.06))

	# --- sword (built along +Y, then turned to point along hand-local +Z)
	var wpn := f.grp("weapon", J.handR); wpn.rotation.x = PI / 2
	J["weapon"] = wpn
	var len := 0.4
	var blade := MatKit.blade()
	f.part(wpn, MeshKit.rbox(0.034, len, 0.012, 0.005), blade, Vector3(0, 0.055 + len / 2, 0))
	f.part(wpn, MeshKit.rbox(0.012, len * 0.9, 0.016, 0.004), MatKit.metal("9aa0ae"), Vector3(0, 0.055 + len * 0.45, 0), Vector3.ZERO, null, Figure.F_NOOUT)
	f.part(wpn, MeshKit.cone(0.0245, 0.05, 4), blade, Vector3(0, 0.055 + len + 0.02, 0), Vector3(0, PI / 4, 0), Vector3(1, 1, 0.35))
	f.part(wpn, MeshKit.rbox(0.13, 0.024, 0.03, 0.01), brass, Vector3(0, 0.045, 0))
	f.part(wpn, MeshKit.cylinder(0.016, 0.016, 0.07, 10), dleather, Vector3(0, 0.0, 0))
	f.part(wpn, MeshKit.sphere(0.026, 12, 10), brass, Vector3(0, -0.045, 0))
	J["tip"] = f.grp("tip", wpn, Vector3(0, 0.055 + len + 0.04, 0))

	# --- kite shield on the left forearm
	var mount := f.grp("shieldMount", J.foreL, Vector3(0.05, -0.04, 0.0))
	mount.rotation.y = PI / 2
	J["shield"] = _kite_shield(f, mount, steel)

	# --- belt lantern (hidden unless lit)
	var lan := f.grp("lantern", J.spine, Vector3(-0.125, 0.0, 0.12)); lan.scale = Vector3.ONE * 1.45
	J["lantern"] = lan
	var iron := MatKit.iron()
	f.part(lan, MeshKit.torus(0.012, 0.003, TAU, 12), iron, Vector3(0, -0.01, 0))
	f.part(lan, MeshKit.cylinder(0.022, 0.026, 0.012, 10), iron, Vector3(0, -0.025, 0))
	f.part(lan, MeshKit.cylinder(0.028, 0.028, 0.012, 10), iron, Vector3(0, -0.09, 0))
	f.part(lan, MeshKit.cylinder(0.021, 0.021, 0.05, 10), MatKit.glow("ffb347", 3.0), Vector3(0, -0.058, 0), Vector3.ZERO, null, Figure.F_NOOUT)
	lan.visible = false

	f.style = {"weapon": "sword", "shield": true}
	f.finish(1.9)
	MatKit.outline_amount = 0.012
	f.set_facing(PI / 2)
	f.set_pose({"t": 0.0, "anim": "idle"})
	return f


static func _kite_shield(f: Figure, parent: Node3D, rim_mat: Material, w := 0.3, h := 0.46) -> Node3D:
	var top := h * 0.36; var bot := -h * 0.64
	# outline of the kite (counter-clockwise), sampled from the same curves as the browser version
	var pts := PackedVector2Array()
	var curves := [
		[Vector2(0, top), Vector2(w * 0.52, top + 0.005), Vector2(w * 0.5, top - h * 0.18)],
		[Vector2(w * 0.5, top - h * 0.18), Vector2(w * 0.42, bot + h * 0.3), Vector2(0, bot)],
		[Vector2(0, bot), Vector2(-w * 0.42, bot + h * 0.3), Vector2(-w * 0.5, top - h * 0.18)],
		[Vector2(-w * 0.5, top - h * 0.18), Vector2(-w * 0.52, top + 0.005), Vector2(0, top)]]
	for c in curves:
		for i in 12:
			var t := i / 12.0
			pts.append(c[0] * (1 - t) * (1 - t) + c[1] * 2 * t * (1 - t) + c[2] * t * t)
	var cw := PackedVector2Array(pts)
	cw.reverse()   # make it counter-clockwise for triangulation
	var mesh := MeshKit.extrude(cw, 0.02)
	# bend (curved face) + UVs over the bounding box
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i in v.size():
		var p := v[i]
		uv[i] = Vector2(p.x / w + 0.5, 1.0 - (p.y - bot) / (top - bot))
		v[i] = Vector3(p.x, p.y, p.z - p.x * p.x * 1.6)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_NORMAL] = null; arr[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	var tmp := ArrayMesh.new(); tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.create_from(tmp, 0); st.generate_normals(); st.generate_tangents()
	var g := f.grp("shield", parent)
	var face_m := MatKit.m(Color.WHITE, {"r": 0.5, "c": 0.45, "map": CharTex.get_tex("shield")})
	f.part(g, st.commit(), face_m)
	# steel rim (tube along the outline) and boss
	var rim := PackedVector3Array()
	for p in pts:
		rim.append(Vector3(p.x, p.y, 0.012 - p.x * p.x * 1.6))
	var path := Curve3D.new()
	for p in rim:
		path.add_point(p)
	path.add_point(rim[0])
	var tube := _tube(path, 0.012, 6)
	f.part(g, tube, rim_mat)
	f.part(g, MeshKit.sphere(0.032, 14, 10), rim_mat, Vector3(0, top - h * 0.27, 0.016), Vector3.ZERO, Vector3(1, 1, 0.6))
	return g


## Simple tube along a polyline curve.
static func _tube(c: Curve3D, r: float, sides: int) -> ArrayMesh:
	var pts := c.get_baked_points()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in n - 1:
		var a := pts[i]; var b := pts[i + 1]
		var d := (b - a).normalized()
		var side := d.cross(Vector3.BACK).normalized()
		if side.length() < 0.1:
			side = d.cross(Vector3.UP).normalized()
		var up := side.cross(d)
		for k in sides:
			var a0 := TAU * k / sides; var a1 := TAU * (k + 1) / sides
			var o0 := side * cos(a0) + up * sin(a0); var o1 := side * cos(a1) + up * sin(a1)
			var q := [a + o0 * r, a + o1 * r, b + o1 * r, b + o0 * r]
			var nn := [o0, o1, o1, o0]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_normal(nn[idx]); st.set_uv(Vector2.ZERO); st.add_vertex(q[idx])
	st.generate_tangents()
	return MeshKit._fix_winding(st.commit())
