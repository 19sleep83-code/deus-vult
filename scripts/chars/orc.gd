class_name OrcBuilder
extends RefCounted
## Orcs of Karrok's warband, built in code:
## - "orc": axe warrior (studded leather jerkin, iron cap with crest and nasal, steel pauldron),
## - "orc_archer": hooded archer with recurve bow and quiver,
## - "karrok": Karrok Aschenfaust, the warlord: black iron cuirass, spiked pauldrons, horned crown-helm,
##   ash war paint, fur cloak and a double-bitted greataxe.

## Outline thickness in model units (≈ the same world thickness as Halvard's after the figure scale).
const OUTLINE := {"orc": 0.0053, "orc_archer": 0.0054, "karrok": 0.0044}


static func build(kind := "orc") -> Figure:
	var archer := kind == "orc_archer"
	var boss := kind == "karrok"
	var f := Figure.new()
	f.name = {"orc": "Orc", "orc_archer": "OrcArcher", "karrok": "Karrok"}.get(kind, "Orc")
	f.kind = kind
	f.K = {"hipY": 0.23, "legX": 0.075, "thigh": 0.11, "waist": 0.05, "shX": 0.17 if archer else 0.19, "shY": 0.17, "shZ": 0.0,
		"upper": 0.11, "fore": 0.105, "neckY": 0.2, "neckZ": 0.03}
	f.skeleton()
	var J := f.J
	MatKit.outline_amount = OUTLINE.get(kind, 0.0053)
	var skin := CharKit.orc_skin("4f6d35" if boss else ("6a9440" if archer else "5e8c38"))
	var eyes := MatKit.glow("ff3a22", 3.5) if boss else MatKit.glow("ffb020", 2.6)
	var pants := CharKit.cloth("2a2422" if boss else "4a3626")
	var dleather := CharKit.leather("3f2817")
	var boots := CharKit.leather("4a2f1c", Vector3(1, 1, 1))
	var iron := MatKit.iron()
	var blk := CharKit.forged("3b3f4b", 0.32, 0.55, 0.7, Vector3(3, 1, 1))
	var spike_m := MatKit.metal("8d9099")

	# --- legs: cloth trousers, leather (or iron) greaves with straps, heavy boots
	var leg_o := {"thighR": 0.055, "shinR": 0.05, "mat": pants, "foot": boots, "fw": 0.085, "fd": 0.13, "fh": 0.05, "boot": true}
	if boss:
		leg_o["shin_mat"] = CharKit.forged("4a4d57", 0.4, 0.7, 0.4, Vector3(1, 1, 1))
		leg_o["knee"] = blk
	else:
		leg_o["shin_mat"] = CharKit.leather("6e4426", Vector3(1, 1, 1))
		leg_o["wraps"] = dleather
	CharKit.legs(f, leg_o)
	f.part(J.pelvis, MeshKit.sphere(0.13, 22, 16), pants, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.8, 0.85))
	var skirt := f.grp("skirt", J.pelvis, Vector3(0, 0.05, 0))
	J["skirt"] = skirt

	# --- torso
	if boss:
		f.part(J.spine, MeshKit.lathe([Vector2(0, -0.01), Vector2(0.15, -0.01), Vector2(0.165, 0.06), Vector2(0.185, 0.13), Vector2(0.18, 0.18), Vector2(0.14, 0.21), Vector2(0.07, 0.225), Vector2(0, 0.23)], 40), blk)
		# blood-red sash strip with a bronze plaque, rivets along the cuirass edge
		f.part(J.spine, MeshKit.rbox(0.03, 0.17, 0.02, 0.008), CharKit.cloth("8a1c1a", Vector3(2, 2, 1)), Vector3(0, 0.1, 0.175), Vector3(-0.12, 0, 0))
		f.part(J.spine, MeshKit.rbox(0.042, 0.042, 0.012, 0.006), MatKit.metal("b9a27a"), Vector3(0, 0.13, 0.19), Vector3(-0.12, 0, PI / 4))
		for i in 11:
			var a := -1.3 + i * 0.26
			f.part(J.spine, MeshKit.sphere(0.0085, 8, 6), spike_m, Vector3(sin(a) * 0.167, 0.03, cos(a) * 0.167), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)
		for i in 5:
			var a := -0.8 + i * 0.4
			f.part(skirt, MeshKit.rbox(0.07, 0.13, 0.018, 0.008), blk, Vector3(sin(a) * 0.15, -0.07, cos(a) * 0.15), Vector3(0.12, a, 0))
			f.part(skirt, MeshKit.sphere(0.008, 8, 6), spike_m, Vector3(sin(a) * 0.162, -0.03, cos(a) * 0.162), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)
		f.part(skirt, MeshKit.lathe([Vector2(0.13, 0), Vector2(0.155, -0.08), Vector2(0.165, -0.12), Vector2(0.12, -0.12)], 32), CharKit.cloth("3a2018"))
		f.part(J.spine, MeshKit.torus(0.155, 0.016, TAU, 40, 8), dleather, Vector3(0, 0.0, 0), Vector3(PI / 2, 0, 0))
		_skull(f, J.spine, Vector3(0, 0.0, 0.168))
	else:
		var jerkin := CharKit.leather("5d4630" if archer else "7a5232", Vector3(3, 1, 1))
		f.part(J.spine, MeshKit.lathe([Vector2(0, -0.01), Vector2(0.15, -0.01), Vector2(0.168, 0.07), Vector2(0.165, 0.14) if archer else Vector2(0.182, 0.14), Vector2(0.17, 0.185), Vector2(0.12, 0.21), Vector2(0.06, 0.22), Vector2(0, 0.222)], 40), jerkin)
		var stud := MatKit.steel()
		for row in 2:
			for i in 7:
				var a := -0.9 + i * 0.3
				var y := 0.1 + row * 0.04 + (i % 2) * 0.012
				var rr := 0.176 if not archer else 0.163
				f.part(J.spine, MeshKit.sphere(0.0105, 8, 6), stud, Vector3(sin(a) * rr, y, cos(a) * rr * 0.97), Vector3.ZERO, null, Figure.F_NOOUT)
		f.part(J.spine, MeshKit.torus(0.158, 0.02, TAU, 40, 8), dleather, Vector3(0, 0.01, 0), Vector3(PI / 2, 0, 0))
		f.part(J.spine, MeshKit.rbox(0.045, 0.04, 0.015, 0.006), iron, Vector3(0, 0.01, 0.17))
		f.part(J.spine, MeshKit.rbox(0.006, 0.03, 0.01, 0.002), MatKit.steel(), Vector3(0.006, 0.01, 0.18), Vector3.ZERO, null, Figure.F_NOOUT)
		f.part(skirt, MeshKit.lathe([Vector2(0.135, 0), Vector2(0.155, -0.07), Vector2(0.162, -0.1), Vector2(0.12, -0.1)], 32), CharKit.cloth("3d4a2a" if archer else "4b3524"))
		# strap over the shoulder
		f.part(J.spine, MeshKit.torus(0.16, 0.012, PI, 24, 6), dleather, Vector3(0, 0.11, 0), Vector3(0, PI / 2, 0.75))

	# --- arms
	CharKit.arms(f, {"upR": 0.055, "foreR": 0.054, "mat": skin, "hand": skin, "handR": 0.052, "thumb": true,
		"cuff": CharKit.forged("4a4d57", 0.4, 0.7, 0.4, Vector3(1, 1, 1)) if boss else CharKit.leather("5a3a22", Vector3(1, 1, 1))})
	if boss:
		for s in ["R", "L"]:
			var a: Node3D = J["arm" + s]
			var sx := -1.0 if s == "R" else 1.0
			f.part(a, MeshKit.sphere(0.085, 24, 14), blk, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.85, 1))
			f.part(a, MeshKit.sphere(0.08, 22, 12, 0, TAU, 0, PI * 0.55), blk, Vector3(0, -0.04, 0), Vector3.ZERO, Vector3(1.02, 0.7, 1.02))
			for i in 3:
				var sp := f.part(a, MeshKit.cone(0.016, 0.07, 10), spike_m, Vector3(sx * 0.04, 0.055, -0.03 + i * 0.03))
				sp.rotation.z = -sx * 0.5
			for i in 5:
				var ang := -1.0 + i * 0.5
				f.part(a, MeshKit.sphere(0.007, 8, 6), spike_m, Vector3(sin(ang) * 0.084, -0.012, cos(ang) * 0.084), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)
	elif not archer:
		var ds := CharKit.forged("5d6272", 0.36, 0.75, 0.5, Vector3(1, 1, 1))
		f.part(J.armR, MeshKit.sphere(0.075, 22, 14), ds, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.8, 1))
		f.part(J.armR, MeshKit.torus(0.06, 0.008, TAU, 24, 6), MatKit.brass(), Vector3(0, -0.02, 0), Vector3(PI / 2, 0, 0))
		for i in 5:
			var ang := -PI * 0.75 + i * PI * 0.375
			f.part(J.armR, MeshKit.sphere(0.0065, 8, 6), MatKit.brass(), Vector3(sin(ang) * 0.062, 0.026, cos(ang) * 0.062), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)

	# --- head
	CharKit.orc_head(f, J.head, skin, eyes, 0.155, kind == "orc")
	if kind == "orc":
		# iron cap with a riveted brow band, nasal and red crest
		var capm := CharKit.forged("8c919e", 0.3, 0.6, 0.6, Vector3(2, 1, 1))
		f.part(J.head, MeshKit.hemi(0.16, 1.15, 32), capm, Vector3(0, 0.17, -0.02), Vector3(-0.25, 0, 0))
		f.part(J.head, MeshKit.torus(0.145, 0.011, TAU, 36, 8), iron, Vector3(0, 0.19, -0.005), Vector3(PI / 2 - 0.25, 0, 0))
		for i in 10:
			var a := float(i) / 10.0 * TAU
			var pr := Basis.from_euler(Vector3(-0.25, 0, 0)) * Vector3(sin(a) * 0.153, 0.0, cos(a) * 0.153)
			f.part(J.head, MeshKit.sphere(0.0065, 8, 6), MatKit.steel(), Vector3(0, 0.19, -0.005) + pr, Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)
		f.part(J.head, MeshKit.rbox(0.02, 0.07, 0.012, 0.005), iron, Vector3(0, 0.168, 0.168), Vector3(-0.25, 0, 0))
		f.part(J.head, MeshKit.rbox(0.022, 0.12, 0.13, 0.008), MatKit.m(Color("9b2b20"), {"r": 0.6, "c": 0.3}), Vector3(0, 0.3, -0.05), Vector3(-0.25, 0, 0))
		for i in 4:   # bristles of the crest
			f.part(J.head, MeshKit.rbox(0.016, 0.03, 0.02, 0.006), MatKit.m(Color("7a1d16"), {"r": 0.7, "c": 0.1}), Vector3(0, 0.355 - i * 0.012, 0.0 - i * 0.03), Vector3(-0.25 - i * 0.2, 0, 0), null, Figure.F_NOOUT)
	elif archer:
		# hood: a shell with an oval opening for the face, a rolled brim, a pointed tail and a cowl around the neck
		var hood := MatKit.m(Color("44532e"), {"r": 0.85, "c": 0.0, "nrm": CharTex.get_tex("weave_n"), "nrm_s": 0.5, "uv": Vector3(8, 8, 1)})
		var hg := f.grp("hood", J.head, Vector3(0, 0.14, -0.015))
		hg.rotation.x = 0.08
		hg.scale = Vector3(1.0, 1.06, 1.0)
		f.part(hg, MeshKit.sphere(0.182, 36, 22, 0, TAU, 0.82, PI - 0.82), hood, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		f.part(hg, MeshKit.torus(0.182 * sin(0.82) - 0.004, 0.017, TAU, 40, 10), hood, Vector3(0, 0, 0.182 * cos(0.82)))
		f.part(J.head, MeshKit.cone(0.08, 0.16, 18), hood, Vector3(0, 0.18, -0.17), Vector3(-1.9, 0, 0))
		f.part(J.spine, MeshKit.torus(0.12, 0.04, TAU, 32, 10), hood, Vector3(0, 0.215, 0.0), Vector3(PI / 2, 0, 0))
		# quiver on the back with fletched arrows
		var q := f.grp("quiver", J.spine, Vector3(0.06, 0.12, -0.15)); q.rotation = Vector3(-0.25, 0, -0.45)
		f.part(q, MeshKit.cylinder(0.04, 0.034, 0.24, 18), CharKit.leather("6e4426", Vector3(2, 1, 1)), Vector3.ZERO)
		f.part(q, MeshKit.torus(0.04, 0.007, TAU, 20, 6), dleather, Vector3(0, 0.11, 0), Vector3(PI / 2, 0, 0))
		f.part(q, MeshKit.torus(0.035, 0.006, TAU, 20, 6), dleather, Vector3(0, -0.1, 0), Vector3(PI / 2, 0, 0))
		for i in 5:
			var a := i * 1.37
			var aq := f.grp("qa%d" % i, q, Vector3(sin(a) * 0.02, 0.17 + (i % 2) * 0.012, cos(a) * 0.02))
			aq.rotation = Vector3(sin(a) * 0.12, 0, cos(a) * 0.12)
			f.part(aq, MeshKit.cylinder(0.0045, 0.0045, 0.09, 6), CharKit.wood(), Vector3(0, -0.04, 0), Vector3.ZERO, null, Figure.F_NOOUT)
			var fl := MatKit.plastic("e8e0c8" if i % 2 else "c43a2a")
			for k in 2:
				f.part(aq, MeshKit.rbox(0.0025, 0.045, 0.02, 0.001), fl, Vector3(0, -0.005, 0), Vector3(0, i * 0.8 + k * PI / 2, 0), null, Figure.F_NOOUT)
		f.part(J.spine, MeshKit.torus(0.17, 0.01, PI, 24, 6), dleather, Vector3(0, 0.11, 0), Vector3(0, PI / 2, -0.75))
	else:
		_karrok_head(f, J.head, blk, spike_m)
		CharKit.cape(f, J.spine, {"w0": 0.3, "w1": 0.44, "len": 0.45, "y": 0.2, "z": -0.12, "wrap": 0.08, "rest": 0.25,
			"tex": CharTex.get_tex("fur"), "nrm": CharTex.get_tex("fur_n"), "nrm_s": 1.2, "cut": 0.5, "rough": 0.95,
			"collar": CharKit.fur("8a7d72")})

	# --- weapons
	if kind == "orc":
		CharKit.axe(f, J.handR, 0.36, 1.05, false)
	elif boss:
		CharKit.axe(f, J.handR, 0.6, 1.3, true, CharKit.forged("5c606c", 0.3, 0.6, 0.6, Vector3(1, 1, 1)))
	else:
		CharKit.bow(f, J.handL, 0.44)

	f.style = {"weapon": "axe" if kind == "orc" else ("greataxe" if boss else "bow"), "jaw": true, "heavy": 0.4 if boss else 0.2}
	f.finish(2.6 if boss else (1.8 if archer else 1.9))
	MatKit.outline_amount = 0.012
	f.set_facing(PI / 2)
	f.set_pose({"t": 0.0, "anim": "idle"})
	return f


## Karrok: ash war paint, black iron crown-helm with spikes and great horns, topknot, nose ring.
static func _karrok_head(f: Figure, head: Node3D, blk: Material, spike_m: Material) -> void:
	# ash war paint: three claw stripes down each side of the face (on the head ellipsoid beside the eyes) and a
	# band over the brow
	var ash := MatKit.m(Color("d4d0c8"), {"r": 0.75, "c": 0.0})
	for sx in [-1.0, 1.0]:
		for i in 3:
			var x := 0.086 + i * 0.018
			var q := sqrt(maxf(0.0, 1.0 - pow(x / 0.1705, 2.0)))
			var z := -0.01 + 0.155 * q
			f.part(head, MeshKit.rbox(0.011, 0.06 - i * 0.008, 0.012, 0.004), ash, Vector3(sx * x, 0.136 - i * 0.004, z - 0.002), Vector3(0.05, sx * asin(x / 0.1705) * 1.1, 0), null, Figure.F_NOOUT)
	f.part(head, MeshKit.rbox(0.09, 0.012, 0.014, 0.005), ash, Vector3(0, 0.188, 0.142), Vector3(-0.75, 0, 0), null, Figure.F_NOOUT)
	# crown-helm
	f.part(head, MeshKit.cylinder(0.15, 0.162, 0.05, 36), blk, Vector3(0, 0.215, -0.02), Vector3(-0.12, 0, 0))
	f.part(head, MeshKit.torus(0.161, 0.008, TAU, 40, 6), MatKit.metal("b9a27a"), Vector3(0, 0.193, -0.017), Vector3(PI / 2 - 0.12, 0, 0))
	for i in 7:
		var a := -PI / 2 + float(i) / 6.0 * PI
		var sp := f.part(head, MeshKit.cone(0.017, 0.07 if i != 3 else 0.095, 10), spike_m, Vector3(sin(a) * 0.15, 0.26 + (0.012 if i == 3 else 0.0), cos(a) * 0.14 - 0.02))
		sp.rotation = Vector3(cos(a) * 0.25, 0, -sin(a) * 0.25)
	var horn_m := MatKit.m(Color.WHITE, {"r": 0.42, "c": 0.35, "map": CharTex.get_tex("horn")})
	for sx in [-1.0, 1.0]:
		var pts := [Vector3(sx * 0.13, 0.225, -0.02), Vector3(sx * 0.2, 0.25, -0.03), Vector3(sx * 0.235, 0.3, -0.04), Vector3(sx * 0.24, 0.35, -0.05), Vector3(sx * 0.22, 0.39, -0.05)]
		CharKit.horn(f, head, pts, 0.028, horn_m)
		# iron band where the horn leaves the helm
		var band := f.part(head, MeshKit.torus(0.027, 0.007, TAU, 20, 6), MatKit.iron(), pts[0].lerp(pts[1], 0.35))
		band.quaternion = Quaternion(Vector3.BACK, (pts[1] - pts[0]).normalized())
	# topknot
	f.part(head, MeshKit.cylinder(0.022, 0.03, 0.04, 14), CharKit.leather("3f2817", Vector3(1, 1, 1)), Vector3(0, 0.27, -0.1), Vector3(-0.3, 0, 0))
	f.part(head, MeshKit.cone(0.04, 0.12, 16), CharKit.hair_mat("2a2624", Vector3(2, 1, 1)), Vector3(0, 0.33, -0.13), Vector3(-0.5, 0, 0))
	# nose ring
	f.part(head, MeshKit.torus(0.013, 0.0035, TAU, 18, 6), MatKit.brass(), Vector3(0, 0.094, 0.178), Vector3(0, PI / 2, 0), null, Figure.F_NOOUT)


## A small bone skull as belt boss.
static func _skull(f: Figure, parent: Node3D, pos: Vector3) -> void:
	var bone := MatKit.m(Color("e9e0c6"), {"r": 0.45, "c": 0.35})
	var dark := MatKit.m(Color("1d140f"), {"r": 0.8, "c": 0.0, "outline": false})
	f.part(parent, MeshKit.sphere(0.03, 18, 14), bone, pos + Vector3(0, 0.008, 0), Vector3.ZERO, Vector3(1, 0.95, 0.9))
	f.part(parent, MeshKit.rbox(0.032, 0.018, 0.022, 0.006), bone, pos + Vector3(0, -0.017, 0.006))
	for sx in [-1.0, 1.0]:
		f.part(parent, MeshKit.sphere(0.0085, 8, 6), dark, pos + Vector3(sx * 0.011, 0.006, 0.024), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)
	f.part(parent, MeshKit.sphere(0.004, 6, 5), dark, pos + Vector3(0, -0.006, 0.028), Vector3.ZERO, null, Figure.F_NOOUT | Figure.F_NOSHADOW)
