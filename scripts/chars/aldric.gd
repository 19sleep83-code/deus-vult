class_name AldricBuilder
extends RefCounted
## Ser Aldric, the old commander of the Order of the White Watch: no helm, white receding hair and a long flowing
## beard, the order's surcoat over mail, white cape, sword sheathed at the hip. Lies dying in the prologue.

const OUTLINE := 0.0056


static func build() -> Figure:
	var f := Figure.new()
	f.name = "Aldric"
	f.kind = "aldric"
	f.skeleton()
	var J := f.J
	var K := f.K
	MatKit.outline_amount = OUTLINE
	var mail := MatKit.m(Color.WHITE, {"r": 0.42, "m": 0.75, "c": 0.15, "map": CharTex.get_tex("mail"), "nrm": CharTex.get_tex("mail_n"), "nrm_s": 0.8, "uv": Vector3(3, 3, 1)})
	var steel := MatKit.steel()
	var dsteel := MatKit.dsteel()
	var brass := MatKit.brass()
	var leather := CharKit.leather("6e4426", Vector3(3, 1, 1))
	var dleather := CharKit.leather("3f2817", Vector3(1, 2, 1))
	var surcoat := MatKit.m(Color.WHITE, {"r": 0.82, "c": 0.0, "map": CharTex.get_tex("surcoat")})
	var skirt_m := MatKit.m(Color.WHITE, {"r": 0.82, "c": 0.0, "map": CharTex.get_tex("skirt")})
	var skin := CharKit.human_skin("e8b896")

	# --- legs: mail chausses, steel knee cops, plain steel shoes
	CharKit.legs(f, {"thighR": 0.046, "shinR": 0.042, "mat": mail, "foot": dsteel, "knee": steel})

	# --- hips, skirt, torso (as Halvard: surcoat over mail)
	f.part(J.pelvis, MeshKit.sphere(0.11, 22, 16), mail, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.8, 0.85))
	var skirt := f.grp("skirt", J.pelvis, Vector3(0, 0.06, 0))
	J["skirt"] = skirt
	f.part(skirt, MeshKit.lathe([Vector2(0.118, 0), Vector2(0.135, -0.06), Vector2(0.158, -0.13), Vector2(0.166, -0.155), Vector2(0.12, -0.152)], 40), skirt_m)
	f.part(J.spine, MeshKit.lathe([Vector2(0, -0.01), Vector2(0.118, -0.01), Vector2(0.13, 0.05), Vector2(0.148, 0.13), Vector2(0.148, 0.18), Vector2(0.12, 0.225), Vector2(0.07, 0.25), Vector2(0, 0.255)], 40), surcoat)
	f.part(J.spine, MeshKit.cylinder(0.085, 0.11, 0.05, 28), mail, Vector3(0, 0.235, 0))
	f.part(J.spine, MeshKit.torus(0.128, 0.013, TAU, 40, 8), leather, Vector3(0, 0.012, 0), Vector3(PI / 2, 0, 0))
	f.part(J.spine, MeshKit.rbox(0.035, 0.03, 0.012, 0.004), brass, Vector3(0, 0.012, 0.13))
	f.part(J.pelvis, MeshKit.torus(0.135, 0.011, TAU, 40, 8), dleather, Vector3(0, 0.04, 0.0), Vector3(PI / 2 + 0.18, 0.2, 0))
	f.part(J.pelvis, MeshKit.rbox(0.03, 0.026, 0.01, 0.004), brass, Vector3(-0.03, 0.025, 0.135), Vector3(0, 0, 0.2))
	# sheathed sword at the left hip: scabbard with locket and chape, guard, wired grip, pommel
	var sc_rot := Vector3(0.35, 0, 0.12)
	var sc_b := Basis.from_euler(sc_rot)
	var sc_c := Vector3(0.15, -0.06, -0.02)
	f.part(J.pelvis, MeshKit.rbox(0.034, 0.3, 0.02, 0.008), dleather, sc_c, sc_rot)
	f.part(J.pelvis, MeshKit.rbox(0.04, 0.035, 0.026, 0.006), brass, sc_c + sc_b * Vector3(0, 0.12, 0), sc_rot)
	f.part(J.pelvis, MeshKit.rbox(0.038, 0.04, 0.024, 0.008), brass, sc_c + sc_b * Vector3(0, -0.135, 0), sc_rot)
	f.part(J.pelvis, MeshKit.rbox(0.11, 0.02, 0.026, 0.008), brass, sc_c + sc_b * Vector3(0, 0.16, 0), sc_rot)
	f.seg(J.pelvis, sc_c + sc_b * Vector3(0, 0.17, 0), sc_c + sc_b * Vector3(0, 0.215, 0), 0.012, dleather)
	f.part(J.pelvis, MeshKit.sphere(0.022, 14, 12), brass, sc_c + sc_b * Vector3(0, 0.232, 0))

	# --- arms: mail sleeves, bare old hands, leather cuffs
	CharKit.arms(f, {"upR": 0.042, "foreR": 0.04, "mat": mail, "hand": skin, "handR": 0.044, "shoulder": mail, "shoulderR": 0.056,
		"cuff": CharKit.leather("6e4426", Vector3(1, 1, 1)), "thumb": true})

	# --- head: old face, white receding hair, long beard
	var cy := 0.15
	var r := 0.15
	CharKit.human_head(f, J.head, {"skin": skin, "cy": cy, "r": r, "brow": CharKit.hair_mat("f2f0ea", Vector3(1, 1, 1)), "old": true, "cheeks": true})
	CharKit.hair(f, J.head, "receding", CharKit.hair_mat("eeeae2", Vector3(4, 1, 1)), cy, r)
	CharKit.beard(f, J.head, CharKit.hair_mat("f3f1ec", Vector3(2, 1, 1)), cy, r, true)

	# --- cape + clasps (with a short chain between them)
	CharKit.cape(f, J.spine, {"w0": 0.24, "w1": 0.38, "len": 0.47, "y": 0.225, "z": -0.105, "wrap": 0.07, "rest": 0.22,
		"tex": CharTex.get_tex("cape"), "nrm": CharTex.get_tex("weave_n"), "nrm_s": 0.35, "uv": Vector2.ONE, "rough": 0.85})
	for sx in [-1.0, 1.0]:
		f.part(J.spine, MeshKit.sphere(0.02, 14, 12), brass, Vector3(sx * 0.1, 0.225, 0.06))
		f.part(J.spine, MeshKit.cylinder(0.012, 0.012, 0.006, 14), MatKit.m(Color("b81f2b"), {"r": 0.3, "c": 0.8}), Vector3(sx * 0.1, 0.225, 0.079), Vector3(PI / 2, 0, 0), null, Figure.F_NOOUT)

	f.style = {"weapon": "hands", "shield": false, "npc": true}
	f.finish(1.85)
	MatKit.outline_amount = 0.012
	f.set_facing(PI / 2)
	f.set_pose({"t": 0.0, "anim": "idle"})
	return f
