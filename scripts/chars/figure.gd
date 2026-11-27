class_name Figure
extends Node3D
## A code-built toy figure: a joint hierarchy with mesh parts, animated by procedural poses.
## Coordinates match the browser version: Y up, the figure's front is +Z (before facing is applied).
## Game facing angle: atan2(dz, dx) on the ground plane; PI/2 = towards the camera (+Z).

const LEAN := -0.3          # whole figure tilts slightly towards the steep camera
const F_NOOUT := 1
const F_NOSHADOW := 4

# skeleton proportions (same as HUMAN in the browser version)
var K := {"hipY": 0.25, "legX": 0.066, "thigh": 0.12, "waist": 0.05, "shX": 0.168, "shY": 0.19, "shZ": 0.0,
	"upper": 0.105, "fore": 0.1, "neckY": 0.24, "neckZ": 0.0}

var J := {}                 # joint name -> Node3D
var style := {"weapon": "sword", "shield": true}
var height := 1.9
var S := 1.0                # model -> world scale (set by finish())
var facing := PI / 2
var seed_ := 0.0
var cape_mat: ShaderMaterial
var outline_amount := 0.006
var _rest := {}             # joint -> Transform3D
var _shield_up := 0.0
var _cur_anim := "idle"


# ============================================================ building
func grp(name_: String, parent: Node3D, pos := Vector3.ZERO) -> Node3D:
	var g := Node3D.new()
	g.name = name_
	g.rotation_order = EULER_ORDER_XYZ
	g.position = pos
	parent.add_child(g)
	return g


func part(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl = null, flags := 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation_order = EULER_ORDER_XYZ
	mi.position = pos
	mi.rotation = rot
	if scl != null:
		mi.scale = scl if scl is Vector3 else Vector3.ONE * float(scl)
	if flags & F_NOOUT and mat is StandardMaterial3D:
		mat = MatKit.no_outline(mat)
	mi.material_override = mat
	if flags & F_NOSHADOW:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("flags", flags)
	parent.add_child(mi)
	return mi


## Capsule from a to b (parent space).
func seg(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, flags := 0) -> MeshInstance3D:
	var mi := part(parent, MeshKit.capsule(r, a.distance_to(b), 10), mat, (a + b) * 0.5, Vector3.ZERO, null, flags)
	mi.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return mi


func skeleton() -> void:
	var lean := grp("lean", self); lean.rotation.x = LEAN
	var face := grp("face", lean)
	var scl := grp("scale", face)
	var pelvis := grp("pelvis", scl, Vector3(0, K.hipY, 0)); pelvis.rotation_order = EULER_ORDER_YXZ
	var spine := grp("spine", pelvis, Vector3(0, K.waist, 0))
	var head := grp("head", spine, Vector3(0, K.neckY, K.neckZ))
	J = {"lean": lean, "face": face, "scale": scl, "pelvis": pelvis, "spine": spine, "head": head}
	for s in ["R", "L"]:
		var sx := -1.0 if s == "R" else 1.0
		var sh := grp("sh" + s, spine, Vector3(sx * K.shX, K.shY, K.shZ))
		var arm := grp("arm" + s, sh); arm.rotation_order = EULER_ORDER_XZY
		var fore := grp("fore" + s, arm, Vector3(0, -K.upper, 0))
		var hand := grp("hand" + s, fore, Vector3(0, -K.fore, 0))
		var leg := grp("leg" + s, pelvis, Vector3(sx * K.legX, 0, 0))
		var shin := grp("shin" + s, leg, Vector3(0, -K.thigh, 0))
		J["sh" + s] = sh; J["arm" + s] = arm; J["fore" + s] = fore; J["hand" + s] = hand
		J["leg" + s] = leg; J["shin" + s] = shin


## Scale the figure so its rest pose is `h` tall, merge parts, remember the rest pose.
func finish(h: float) -> void:
	height = h
	var lean: Node3D = J.lean
	lean.rotation.x = 0.0
	var top := 0.0
	for mi in _meshes(J.scale):
		if _under(mi, ["handR", "handL", "cape"]):
			continue
		var aabb: AABB = mi.mesh.get_aabb()
		var xf: Transform3D = (J.scale as Node3D).global_transform.affine_inverse() * mi.global_transform if is_inside_tree() else _rel(mi, J.scale)
		for i in 8:
			top = maxf(top, (xf * aabb.get_endpoint(i)).y)
	S = h / maxf(top, 0.001)
	(J.scale as Node3D).scale = Vector3.ONE * S
	lean.rotation.x = LEAN
	_merge(J.scale)
	for k in J:
		if k != "face" and k != "scale":   # facing and size are not part of the pose
			_rest[k] = (J[k] as Node3D).transform
	seed_ = randf() * 100.0


func _rel(n: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != ancestor and cur != null:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _under(n: Node, names: Array) -> bool:
	var p := n.get_parent()
	while p != null and p != self:
		if String(p.name) in names:
			return true
		p = p.get_parent()
	return false


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in root.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_meshes(c))
	return out


## Merge static parts per joint and material into one mesh each (far fewer draw calls).
func _merge(root: Node) -> void:
	for node in [root] + _all_nodes(root):
		if not (node is Node3D) or node is MeshInstance3D:
			continue
		var buckets := {}
		for c in node.get_children():
			if c is MeshInstance3D and c.get_child_count() == 0 and not c.has_meta("nomerge"):
				var key := "%d|%d|%d" % [c.material_override.get_instance_id(), int(c.get_meta("flags", 0)), c.cast_shadow]
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(c)
		for key in buckets:
			var list: Array = buckets[key]
			if list.size() < 2:
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for mi in list:
				st.append_from(mi.mesh, 0, mi.transform)
			var merged := MeshInstance3D.new()
			merged.mesh = st.commit()
			merged.material_override = list[0].material_override
			merged.cast_shadow = list[0].cast_shadow
			merged.name = "merged"
			node.add_child(merged)
			for mi in list:
				node.remove_child(mi)
				mi.queue_free()


func _all_nodes(root: Node) -> Array:
	var out := []
	for c in root.get_children():
		out.append(c)
		out.append_array(_all_nodes(c))
	return out


# ============================================================ pose helpers
func set_facing(angle: float) -> void:
	facing = angle
	(J.face as Node3D).rotation.y = PI / 2 - angle


func _reset() -> void:
	for k in _rest:
		(J[k] as Node3D).transform = _rest[k]


## side 0 = right, 1 = left. flex < 0 raises forward; abd > 0 outward; twist > 0 turns the arm's front inward;
## elbow > 0 bends; yaw > 0 swings across the body.
func arm(side: int, flex: float, abd: float, twist: float, elbow: float, yaw := 0.0) -> void:
	var sg := 1.0 if side == 1 else -1.0
	var a: Node3D = J.armL if side == 1 else J.armR
	a.rotation = Vector3(flex, -sg * twist, sg * abd)
	(J.foreL if side == 1 else J.foreR).rotation.x = -elbow
	(J.shL if side == 1 else J.shR).rotation.y = -sg * yaw


## fwd > 0 swings the leg forward, knee > 0 bends, out > 0 spreads.
func leg(side: int, fwd: float, knee: float, out := 0.0) -> void:
	var sg := 1.0 if side == 1 else -1.0
	var l: Node3D = J.legL if side == 1 else J.legR
	l.rotation.x = -fwd
	l.rotation.z = sg * out
	(J.shinL if side == 1 else J.shinR).rotation.x = knee


func wrist(side: int, x: float, y := 0.0, z := 0.0) -> void:
	(J.handL if side == 1 else J.handR).rotation = Vector3(x, y, z)


static func clamp01(v: float) -> float: return clampf(v, 0.0, 1.0)
static func ease_out(k: float) -> float: return 1.0 - pow(1.0 - k, 3.0)
static func ease_in_out(k: float) -> float: return 4.0 * k * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 3.0) / 2.0


# ============================================================ poses
## p: {t, anim, anim_t, walk_phase, progress, swing_dir, moving, lantern}
func set_pose(p: Dictionary) -> void:
	_reset()
	var t: float = p.get("t", 0.0)
	var anim: String = p.get("anim", "idle")
	var cape_flow := 0.06 + sin(t * 1.3 + seed_) * 0.03
	var cape_sway := 0.0
	var cape_wave := t * 2.0 + seed_
	if J.has("lantern"):
		(J.lantern as Node3D).visible = p.get("lantern", false)
	var walking := anim == "walk"
	_stance(p)
	if walking:
		cape_flow = _walk(p)
	else:
		_idle(p)
	match anim:
		"attack":
			_attack(p); cape_flow = 0.35
		"hurt":
			_hurt(p); cape_flow = 0.3
		"block":
			_block(p)
		"charge":
			_charge(p)
		"spin":
			cape_flow = _spin(p); cape_sway = 1.0
	if _shield_up > 0.0:
		_raise_shield(_shield_up)
	_shield_up = 0.0
	if cape_mat:
		cape_mat.set_shader_parameter("flow", cape_flow)
		cape_mat.set_shader_parameter("sway", cape_sway * sin(t * 9.0))
		cape_mat.set_shader_parameter("wave", cape_wave)


func _stance(p: Dictionary) -> void:
	var br := sin(p.get("t", 0.0) * 2.1 + seed_) * 0.03
	if style.get("shield", false):
		arm(0, -0.3 + br, 0.22, 0.1, 1.1); wrist(0, 0.95, -0.65)
		arm(1, -0.25 - br, 0.22, 1.0, 0.75)
	else:
		arm(0, -0.2 + br, 0.15, 0.1, 0.9); wrist(0, 0.8)
		arm(1, -0.05 - br, 0.18, 0.0, 0.35)


func _idle(p: Dictionary) -> void:
	var t: float = p.get("t", 0.0) + seed_
	var b := sin(t * 2.1)
	J.spine.rotation.x += b * 0.012
	J.spine.position.y += b * 0.002
	J.head.rotation.x += -b * 0.01
	J.head.rotation.y += sin(t * 0.45) * 0.1
	J.head.rotation.z += sin(t * 0.7) * 0.025
	J.pelvis.rotation.z += sin(t * 0.6) * 0.012
	leg(0, 0.02, 0.03, 0.04); leg(1, -0.02, 0.03, 0.04)
	if J.has("lantern"):
		J.lantern.rotation.x = sin(t * 1.5) * 0.05


func _walk(p: Dictionary) -> float:
	var cyc := 1.0 / (0.55 * height)
	var w: float = p.get("walk_phase", 0.0) * TAU * cyc
	var s := sin(w); var c := cos(w)
	var amp := 0.55
	leg(0, s * amp, maxf(0.0, c) * 0.85 + 0.08, 0.02)
	leg(1, -s * amp, maxf(0.0, -c) * 0.85 + 0.08, 0.02)
	J.pelvis.position.y += -0.028 * s * s + 0.006 * absf(c)
	J.pelvis.rotation.y += -s * 0.1
	J.pelvis.rotation.z += s * 0.03
	J.spine.rotation.y += s * 0.14
	J.spine.rotation.x += 0.07
	J.head.rotation.y += -s * 0.08
	J.head.rotation.z += -s * 0.03
	J.armR.rotation.x += s * 0.18
	J.armL.rotation.x += -s * 0.15
	if J.has("skirt"):
		J.skirt.rotation.z += s * 0.06; J.skirt.rotation.x += -absf(c) * 0.03
	if J.has("lantern"):
		J.lantern.rotation.x = -s * 0.35
	return 0.42 + sin(w * 2.0) * 0.08


func _act(p: Dictionary, dur: float) -> float:
	if p.has("progress"):
		return clamp01(p.progress)
	return clamp01(p.get("anim_t", 0.0) / dur)


func _attack(p: Dictionary) -> void:
	var d: float = p.get("swing_dir", 1.0)
	var k := _act(p, 0.28)
	var e := ease_out(clamp01(k * 1.25))
	var a0 := -1.75 if d > 0 else 1.35
	var a1 := 1.45 if d > 0 else -1.6
	var ang := lerpf(a0, a1, e)
	J.spine.rotation.y += ang * 0.42
	J.pelvis.rotation.y += ang * 0.12
	arm(0, -1.42, 0.25, 0.0, 0.25, ang * 0.6 + 0.25); wrist(0, 1.25)
	if style.get("shield", false):
		arm(1, -0.55, 0.3, 1.25, 1.25, 0.2)
	J.pelvis.position.y -= 0.022
	J.spine.rotation.x += 0.1
	leg(0, 0.35, 0.3); leg(1, -0.3, 0.15)


func _hurt(p: Dictionary) -> void:
	var k := pow(1.0 - clamp01(p.get("anim_t", 0.0) / 0.4), 2.0)
	J.spine.rotation.x -= 0.4 * k
	J.head.rotation.x -= 0.35 * k
	J.pelvis.position.z -= 0.035 * k
	J.armR.rotation.z -= 0.35 * k; J.armL.rotation.z += 0.35 * k
	J.armR.rotation.x += 0.2 * k; J.armL.rotation.x += 0.2 * k
	leg(0, -0.15 * k, 0.2 * k); leg(1, 0.2 * k, 0.15 * k)


func _block(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.12))
	if style.get("shield", false):
		_shield_up = k
		arm(1, lerpf(-0.25, -1.05, k), 0.05, lerpf(1.0, 1.45, k), lerpf(0.75, 1.25, k), lerpf(0.0, 0.55, k))
		arm(0, lerpf(-0.3, -0.75, k), 0.3, 0.1, lerpf(1.15, 1.55, k), -0.15); wrist(0, 0.2)
	J.spine.rotation.x += 0.1 * k; J.head.rotation.x += 0.05 * k
	J.pelvis.position.y -= 0.02 * k
	var mv: float = p.get("moving", 0.0)
	if mv > 0.0:
		var w: float = p.get("walk_phase", 0.0) * TAU / (0.5 * height)
		var sn := sin(w); var cs := cos(w)
		leg(0, sn * 0.38 * mv - 0.1, maxf(0.0, cs) * 0.6 + 0.22, 0.05)
		leg(1, -sn * 0.38 * mv + 0.12, maxf(0.0, -cs) * 0.6 + 0.22, 0.05)
		J.pelvis.position.y += -0.02 * sn * sn * mv
	else:
		leg(0, -0.25 * k, 0.28 * k, 0.05); leg(1, 0.3 * k, 0.28 * k, 0.05)


## Hold the shield upright in front of the chest, facing the facing direction, turned a little towards the camera.
func _raise_shield(k: float) -> void:
	if not J.has("shield") or not is_inside_tree():
		return
	var sh: Node3D = J.shield
	var face: Node3D = J.face
	var fw := face.global_basis * Vector3(0, 0, 1)
	fw.z += 1.1; fw.y = 0.0
	var want := Basis.from_euler(Vector3(-0.18, atan2(fw.x, fw.z), 0.0), EULER_ORDER_YXZ)
	var par: Node3D = sh.get_parent()
	var local_q := (par.global_basis.orthonormalized().inverse() * want).get_rotation_quaternion()
	sh.quaternion = sh.quaternion.slerp(local_q, k)
	var front := face.global_transform * Vector3(0.03, height * 0.27, 0.42)
	sh.position = sh.position.lerp(par.global_transform.affine_inverse() * front, k)


func _charge(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.25))
	var tr := sin(p.get("t", 0.0) * 33.0) * 0.01
	arm(0, lerpf(-0.3, 0.45, k), lerpf(0.22, 0.6, k), 0.0, lerpf(1.1, 0.3, k), lerpf(0.0, -0.2, k)); wrist(0, lerpf(0.95, 2.45, k), lerpf(-0.65, -0.3, k))
	if style.get("shield", false):
		arm(1, -0.55, 0.25, 1.2, 1.1, 0.25)
	J.spine.rotation.y += -0.5 * k + tr; J.spine.rotation.x += 0.15 * k
	J.pelvis.position.y -= 0.03 * k
	leg(0, -0.3 * k, 0.35 * k, 0.08); leg(1, 0.4 * k, 0.4 * k, 0.08)


func _spin(p: Dictionary) -> float:
	var k := _act(p, 0.5)
	var d: float = p.get("swing_dir", 1.0)
	J.pelvis.rotation.y += d * ease_in_out(k) * TAU
	arm(0, -0.2, 1.45, 0.0, 0.1, -0.15); wrist(0, 1.5)
	if style.get("shield", false):
		arm(1, -0.6, 0.3, 1.2, 1.2, 0.3)
	J.spine.rotation.x += 0.12; J.spine.rotation.z += 0.08 * d
	J.pelvis.position.y -= 0.03
	leg(0, 0.15, 0.35, 0.12); leg(1, -0.1, 0.3, 0.12)
	return 0.9
