class_name TripoKnight
extends Figure
## Halvard from the uploaded realistic model (assets/models/halvard/halvard_tripo.glb). The model came without a
## skeleton; rig_mesh() builds one with the same joints as the code-built figures and weights the vertices by
## distance to the bones (sword → right hand, shield → left forearm, helmet → head). The result is baked to
## assets/models/halvard/halvard_skinned.res (tools/rig_halvard.gd). All procedural poses of Figure then drive it.

const GLB := "res://assets/models/halvard/halvard_tripo.glb"
const BAKED_MESH := "res://assets/models/halvard/halvard_skinned.res"
const BAKED_SKIN := "res://assets/models/halvard/halvard_skin.tres"
const HEIGHT := 1.85

## Joint positions in model space (the model is 1.0 high, front +Z, its right hand at -X).
const JP := {
	"pelvis": Vector3(0.01, 0.50, -0.02), "spine": Vector3(0.01, 0.58, -0.02), "head": Vector3(0.005, 0.80, -0.005),
	"shR": Vector3(-0.13, 0.765, -0.02), "foreR": Vector3(-0.17, 0.62, 0.0), "handR": Vector3(-0.205, 0.53, 0.02),
	"shL": Vector3(0.14, 0.765, -0.02), "foreL": Vector3(0.185, 0.62, 0.0), "handL": Vector3(0.2, 0.52, 0.03),
	"legR": Vector3(-0.07, 0.48, -0.02), "shinR": Vector3(-0.095, 0.27, 0.0),
	"legL": Vector3(0.08, 0.48, -0.02), "shinL": Vector3(0.12, 0.27, 0.0),
	"shield": Vector3(0.24, 0.57, 0.05),
}
const PARENT := {"pelvis": "", "spine": "pelvis", "head": "spine", "shR": "spine", "armR": "shR", "foreR": "armR",
	"handR": "foreR", "shL": "spine", "armL": "shL", "foreL": "armL", "handL": "foreL", "legR": "pelvis",
	"shinR": "legR", "legL": "pelvis", "shinL": "legL", "shield": "foreL"}
const BONES := ["pelvis", "spine", "head", "shR", "armR", "foreR", "handR", "shL", "armL", "foreL", "handL",
	"legR", "shinR", "legL", "shinL", "shield"]

var skel: Skeleton3D


static func joint_pos(n: String) -> Vector3:
	if n == "armR": return JP.shR
	if n == "armL": return JP.shL
	return JP[n]


static func build() -> Figure:
	var f := TripoKnight.new()
	f.name = "Halvard"
	f.style = {"weapon": "sword", "shield": true, "realistic": true}
	var lean := f.grp("lean", f); lean.rotation.x = -0.12
	var face := f.grp("face", lean)
	var scl := f.grp("scale", face)
	f.J = {"lean": lean, "face": face, "scale": scl}
	for n in BONES:
		var par: Node3D = scl if PARENT[n] == "" else f.J[PARENT[n]]
		var off := joint_pos(n) - (Vector3.ZERO if PARENT[n] == "" else joint_pos(PARENT[n]))
		var g := f.grp(n, par, off)
		if n.begins_with("arm"):
			g.rotation_order = EULER_ORDER_XZY
		if n == "pelvis":
			g.rotation_order = EULER_ORDER_YXZ
		f.J[n] = g
	f.J["tip"] = f.grp("tip", f.J.handR, Vector3(-0.2, -0.33, -0.02))
	scl.scale = Vector3.ONE * HEIGHT
	f.S = HEIGHT
	f.height = HEIGHT
	# skinned mesh
	var data: Array = [load(BAKED_MESH), load(BAKED_SKIN)] if ResourceLoader.exists(BAKED_MESH) and ResourceLoader.exists(BAKED_SKIN) else rig_mesh()
	f.skel = Skeleton3D.new()
	f.skel.name = "Skeleton"
	for n in BONES:
		var i := f.skel.add_bone(n)
		if PARENT[n] != "":
			f.skel.set_bone_parent(i, f.skel.find_bone(PARENT[n]))
		var off := joint_pos(n) - (Vector3.ZERO if PARENT[n] == "" else joint_pos(PARENT[n]))
		f.skel.set_bone_rest(i, Transform3D(Basis(), off))
	scl.add_child(f.skel)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = data[0]
	mi.skin = data[1]
	f.skel.add_child(mi)
	mi.skeleton = NodePath("..")
	for k in f.J:
		if k != "face" and k != "scale":
			f._rest[k] = (f.J[k] as Node3D).transform
	f.seed_ = randf() * 100.0
	f.set_facing(PI / 2)
	f.set_pose({"t": 0.0, "anim": "idle"})
	return f


func set_pose(p: Dictionary) -> void:
	super.set_pose(p)
	if skel == null:
		return
	for i in BONES.size():
		var j: Node3D = J[BONES[i]]
		skel.set_bone_pose_position(i, j.position)
		skel.set_bone_pose_rotation(i, j.quaternion)


## The weapon already sits in the model's hand: soften the stance so the sword keeps its natural angle.
func _stance(p: Dictionary) -> void:
	var br := sin(p.get("t", 0.0) * 2.1 + seed_) * 0.02
	arm(0, -0.12 + br, 0.04, 0.0, 0.25); wrist(0, 0.15)
	arm(1, -0.08 - br, 0.02, 0.0, 0.15)


var tune := []   # dev: override block parameters [flex, abd, twist, elbow, yaw]


## Shield up in front of the body (realistic proportions: the shield is held on the forearm, vertical).
func _block(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.12))
	_shield_up = k
	var b: Array = tune if tune.size() == 5 else [-0.55, 0.05, -0.2, 0.9, 0.55]
	arm(1, lerpf(-0.08, b[0], k), lerpf(0.02, b[1], k), lerpf(0.0, b[2], k), lerpf(0.15, b[3], k), lerpf(0.0, b[4], k))
	arm(0, lerpf(-0.12, -0.5, k), 0.15, 0.0, lerpf(0.25, 0.9, k), -0.1); wrist(0, 0.3)
	J.spine.rotation.y += 0.12 * k
	J.spine.rotation.x += 0.08 * k
	J.pelvis.position.y -= 0.012 * k
	var mv: float = p.get("moving", 0.0)
	if mv > 0.0:
		var w: float = p.get("walk_phase", 0.0) * TAU / (0.5 * height)
		var sn := sin(w); var cs := cos(w)
		leg(0, sn * 0.3 * mv - 0.08, maxf(0.0, cs) * 0.5 + 0.15, 0.03)
		leg(1, -sn * 0.3 * mv + 0.1, maxf(0.0, -cs) * 0.5 + 0.15, 0.03)
	else:
		leg(0, -0.2 * k, 0.22 * k, 0.04); leg(1, 0.25 * k, 0.22 * k, 0.04)


## Turn the shield bone so the shield stands upright in front of the chest, facing forward (a little towards the
## camera so it never shows only its edge).
func _raise_shield(k: float) -> void:
	if not is_inside_tree():
		return
	var sh: Node3D = J.shield
	var face: Node3D = J.face
	var fw := face.global_basis * Vector3(0, 0, 1)
	fw.z += 0.8; fw.y = 0.0
	# the shield's own front in its rest pose points to +X+Z (it hangs on the left side, turned outwards)
	var rest_front := Basis.from_euler(Vector3(0, deg_to_rad(55.0), 0))
	var want := Basis.from_euler(Vector3(-0.12, atan2(fw.x, fw.z), 0.0), EULER_ORDER_YXZ) * rest_front.inverse()
	var par: Node3D = sh.get_parent()
	var pb := par.global_basis
	var local_q := (Basis(pb.x.normalized(), pb.y.normalized(), pb.z.normalized()).inverse() * want).get_rotation_quaternion()
	sh.quaternion = sh.quaternion.slerp(local_q, k)
	var front := face.global_transform * Vector3(0.12, height * 0.6, 0.4)
	sh.position = sh.position.lerp(par.global_transform.affine_inverse() * front, k)


## Distance-based skinning of the static model. Returns [ArrayMesh, Skin].
static func rig_mesh() -> Array:
	var src: Node = (load(GLB) as PackedScene).instantiate()
	var mi: MeshInstance3D = _find_mesh(src)
	var mesh: Mesh = mi.mesh
	var arr := mesh.surface_get_arrays(0)
	var mat := mesh.surface_get_material(0)
	if mi.get_surface_override_material(0):
		mat = mi.get_surface_override_material(0)
	var xf := mi.global_transform if mi.is_inside_tree() else _accum(mi)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in v.size():
		v[i] = xf * v[i]
		nrm[i] = (xf.basis * nrm[i]).normalized()
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	# bone segments (start, end, bone index)
	var segs := []
	var bi := {}
	for i in BONES.size():
		bi[BONES[i]] = i
	segs.append([JP.pelvis, JP.spine, bi.pelvis])
	segs.append([JP.spine, Vector3(0.005, 0.79, -0.01), bi.spine])
	segs.append([JP.head, Vector3(0.005, 1.0, 0.0), bi.head])
	for s in ["R", "L"]:
		var sg := -1.0 if s == "R" else 1.0
		segs.append([JP["sh" + s] + Vector3(-sg * 0.03, 0, 0), JP["sh" + s], bi["sh" + s]])
		segs.append([JP["sh" + s], JP["fore" + s], bi["arm" + s]])
		segs.append([JP["fore" + s], JP["hand" + s], bi["fore" + s]])
		segs.append([JP["hand" + s], JP["hand" + s] + Vector3(sg * 0.01, -0.07, 0.01), bi["hand" + s]])
		segs.append([JP["leg" + s], JP["shin" + s], bi["leg" + s]])
		segs.append([JP["shin" + s], Vector3(JP["shin" + s].x, 0.0, 0.04), bi["shin" + s]])
	var bones := PackedInt32Array(); bones.resize(v.size() * 4)
	var weights := PackedFloat32Array(); weights.resize(v.size() * 4)
	# connected pieces (UV islands): a piece that lies mostly inside the shield / sword region moves rigidly
	var island := _islands(v.size(), arr[Mesh.ARRAY_INDEX])
	var cnt := {}; var in_shield := {}; var in_sword := {}
	for i in v.size():
		var id: int = island[i]
		cnt[id] = cnt.get(id, 0) + 1
		if _shield_zone(v[i]): in_shield[id] = in_shield.get(id, 0) + 1
		if _sword_zone(v[i]): in_sword[id] = in_sword.get(id, 0) + 1
	for i in v.size():
		var p := v[i]
		var id: int = island[i]
		var forced := -1
		if float(in_sword.get(id, 0)) / cnt[id] > 0.7:
			forced = bi.handR                                   # sword (blade, guard, grip)
		elif float(in_shield.get(id, 0)) / cnt[id] > 0.7:
			forced = bi.shield                                  # kite shield (own bone, see _raise_shield)
		elif p.x < -0.19 and p.y < 0.56 and p.y > 0.42:
			forced = bi.handR                                   # gauntlet
		elif p.x > 0.17 and p.y < 0.45 and float(in_shield.get(id, 0)) / cnt[id] < 0.2:
			forced = bi.pelvis                                  # scabbard hanging from the belt
		elif p.y > 0.805 and absf(p.x) < 0.09:
			forced = bi.head                                    # great helm
		if forced >= 0:
			bones[i * 4] = forced; weights[i * 4] = 1.0
			continue
		var b0 := -1; var b1 := -1; var b2 := -1
		var d0 := INF; var d1 := INF; var d2 := INF
		for s in segs:
			var d := _seg_dist(p, s[0], s[1])
			var b: int = s[2]
			# the surcoat skirt follows the hips more than the legs
			if (b == bi.legR or b == bi.legL) and p.y > 0.3 and absf(p.x) < 0.2:
				d *= 1.35
			if b == b0 or b == b1 or b == b2:
				# same bone with two segments (none currently) – keep the closer one
				continue
			if d < d0:
				d2 = d1; b2 = b1; d1 = d0; b1 = b0; d0 = d; b0 = b
			elif d < d1:
				d2 = d1; b2 = b1; d1 = d; b1 = b
			elif d < d2:
				d2 = d; b2 = b
		var w0 := 1.0 / pow(maxf(d0, 0.004), 4.0)
		var w1 := 1.0 / pow(maxf(d1, 0.004), 4.0)
		var w2 := 1.0 / pow(maxf(d2, 0.004), 4.0)
		var tot := w0 + w1 + w2
		bones[i * 4] = b0; weights[i * 4] = w0 / tot
		bones[i * 4 + 1] = b1; weights[i * 4 + 1] = w1 / tot
		bones[i * 4 + 2] = b2; weights[i * 4 + 2] = w2 / tot
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, mat)
	var skin := Skin.new()
	for n in BONES:
		skin.add_named_bind(n, Transform3D(Basis(), joint_pos(n)).affine_inverse())
	src.free()
	return [out, skin]


static func _shield_zone(p: Vector3) -> bool:
	return p.y > 0.36 and p.y < 0.8 and (p.x > 0.235 or (p.x > 0.1 and p.z > 0.06))


static func _sword_zone(p: Vector3) -> bool:
	return p.x < -0.19 and p.y < 0.56


## Connected components of the triangle mesh (union-find over the index buffer).
static func _islands(n: int, idx: PackedInt32Array) -> PackedInt32Array:
	var par := PackedInt32Array(); par.resize(n)
	for i in n:
		par[i] = i
	for k in range(0, idx.size(), 3):
		var a := _find(par, idx[k]); var b := _find(par, idx[k + 1]); var c := _find(par, idx[k + 2])
		par[b] = a; par[c] = a
	var out := PackedInt32Array(); out.resize(n)
	for i in n:
		out[i] = _find(par, i)
	return out


static func _find(par: PackedInt32Array, i: int) -> int:
	var r := i
	while par[r] != r:
		r = par[r]
	return r


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null


static func _accum(n: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
