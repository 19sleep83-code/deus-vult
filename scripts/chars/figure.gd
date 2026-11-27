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
var kind := "knight"
## weapon: sword | axe | club | bigclub | greataxe | bow | spear | hands | none | hammer | shoulderaxe | cane
## optional: shield (bool), heavy (0..1), hunch (rad), jaw (bool), npc (bool), female (bool), stride (mult)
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
var _from_anim := "idle"
var _fx: Array[Dictionary] = []   # per-figure material copies driven by flash / tint
var _fx_dirty := true
var _fx_made := false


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
	_make_fx_materials()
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


## Give this figure its own copies of its StandardMaterial3Ds (emission enabled, black) so hit flash and tints
## affect only this figure. Outline passes stay shared.
func _make_fx_materials() -> void:
	_fx.clear()
	_fx_made = true
	var copies := {}
	for mi in _meshes(self):
		if mi.material_override != null:
			var c := _fx_copy(mi.material_override, copies)
			if c:
				mi.material_override = c
		elif mi.mesh != null:   # imported / skinned meshes: per-surface materials
			for i in mi.mesh.get_surface_count():
				var src := mi.get_surface_override_material(i)
				if src == null:
					src = mi.mesh.surface_get_material(i)
				var c := _fx_copy(src, copies)
				if c:
					mi.set_surface_override_material(i, c)


func _fx_copy(src: Material, copies: Dictionary) -> BaseMaterial3D:
	if not (src is BaseMaterial3D):
		return null
	var id := src.get_instance_id()
	if copies.has(id):
		return copies[id]
	var c: BaseMaterial3D = src.duplicate()
	var e: Color = c.emission if c.emission_enabled else Color.BLACK
	var ei: float = c.emission_energy_multiplier if c.emission_enabled else 1.0
	c.emission_enabled = true
	c.emission = e
	c.emission_energy_multiplier = ei
	if src == MatKit.blade() or src == MatKit.no_outline(MatKit.blade()) or src.has_meta("blade"):
		c.set_meta("blade", true)
	copies[id] = c
	var el := e.srgb_to_linear()   # emission is a source_color (sRGB) uniform; the fx maths runs in linear
	_fx.append({"m": c, "e": Vector3(el.r, el.g, el.b) * ei, "blade": c.has_meta("blade")})
	return c


## p.flash: 0..1 white hit flash; p.tint: none | windup (red pulse) | stun (yellow) | charged (gold blade glow).
func _apply_fx(p: Dictionary) -> void:
	var f: float = p.get("flash", 0.0)
	var tint: String = p.get("tint", "none")
	var active := f > 0.001 or tint != "none"
	if not active and not _fx_dirty:
		return
	_fx_dirty = active
	if not _fx_made:   # figures that never ran finish() (e.g. imported models)
		_make_fx_materials()
	var t: float = p.get("t", 0.0)
	var tc := Vector3.ZERO
	var blade := 0.0
	match tint:
		"windup":
			tc = Vector3(0.9, 0.08, 0.04) * (0.35 + 0.3 * sin(t * 18.0))
		"stun":
			tc = Vector3(0.85, 0.75, 0.15) * (0.22 + 0.1 * sin(t * 8.0))
		"charged":
			blade = 1.6 + 0.6 * sin(t * 14.0)
	for fm in _fx:
		var c: Vector3 = fm.e + tc
		if fm.blade and blade > 0.0:
			c += Vector3(1.0, 0.82, 0.45) * blade
		if f > 0.0:
			c = c.lerp(Vector3.ONE * 1.4, f)
		var mx := maxf(1.0, maxf(c.x, maxf(c.y, c.z)))
		var m: BaseMaterial3D = fm.m
		m.emission = Color(c.x / mx, c.y / mx, c.z / mx).linear_to_srgb()
		m.emission_energy_multiplier = mx
	if cape_mat:
		cape_mat.set_shader_parameter("fx_emit", tc.lerp(Vector3.ONE * 1.4, f))


## World position of the weapon tip (sword point, axe edge); falls back to the weapon / right hand.
func blade_tip() -> Vector3:
	for k in ["tip", "weapon", "handR"]:
		if J.has(k) and (J[k] as Node3D).is_inside_tree():
			return (J[k] as Node3D).global_position
	return global_position


## A new, independent instance of this finished figure (cheap: meshes are shared, joints / materials / cape
## material are its own). Used by Chars.create() to stamp figures out of cached templates.
func clone() -> Figure:
	var f: Figure = duplicate()
	f.K = K.duplicate(); f.kind = kind; f.style = style.duplicate(true)
	f.height = height; f.S = S; f.outline_amount = outline_amount
	f._rest = _rest.duplicate()
	f.J = {}
	for k in J:
		f.J[k] = f.get_node(get_path_to(J[k]))
	for mi in f._meshes(f):
		if mi.material_override is ShaderMaterial and mi.material_override == cape_mat:
			f.cape_mat = cape_mat.duplicate()
			mi.material_override = f.cape_mat
	f._make_fx_materials()
	f.seed_ = randf() * 100.0
	f.facing = facing
	return f


## World position of the belt lantern's flame (knight only).
func lantern_pos() -> Vector3:
	if J.has("lantern") and (J.lantern as Node3D).is_inside_tree():
		return (J.lantern as Node3D).global_transform * Vector3(0, -0.058, 0)
	return global_position + Vector3.UP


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


func _blend_arm(side: int, flex: float, abd: float, twist: float, elbow: float, yaw: float, k: float) -> void:
	var sg := 1.0 if side == 1 else -1.0
	var a: Node3D = J.armL if side == 1 else J.armR
	var fo: Node3D = J.foreL if side == 1 else J.foreR
	var sh: Node3D = J.shL if side == 1 else J.shR
	arm(side, lerpf(a.rotation.x, flex, k), lerpf(sg * a.rotation.z, abd, k), lerpf(-sg * a.rotation.y, twist, k),
		lerpf(-fo.rotation.x, elbow, k), lerpf(-sg * sh.rotation.y, yaw, k))


func _blend_leg(side: int, fwd: float, knee: float, out: float, k: float) -> void:
	var sg := 1.0 if side == 1 else -1.0
	var l: Node3D = J.legL if side == 1 else J.legR
	var sh: Node3D = J.shinL if side == 1 else J.shinR
	leg(side, lerpf(-l.rotation.x, fwd, k), lerpf(sh.rotation.x, knee, k), lerpf(sg * l.rotation.z, out, k))


func _jaw(v: float) -> void:
	if J.has("jaw"):
		J.jaw.rotation.x += v


# ============================================================ poses
## p: {t, anim, anim_t, walk_phase, progress, swing_dir, moving, lantern, flash (0..1), tint (none|windup|stun|charged)}
## anims: idle walk windup attack hurt block charge spin aim shoot slam_windup slam stuck roar raise lying kneel dead hold stun
func set_pose(p: Dictionary) -> void:
	var anim: String = p.get("anim", "idle")
	if anim != _cur_anim:
		_from_anim = _cur_anim
		_cur_anim = anim
	_reset()
	var t: float = p.get("t", 0.0)
	var cape_flow := 0.06 + sin(t * 1.3 + seed_) * 0.03
	var cape_sway := 0.0
	var cape_wave := t * 2.0 + seed_
	if J.has("weapon"):
		(J.weapon as Node3D).visible = true
	if J.has("arrow"):
		(J.arrow as Node3D).visible = false
	if J.has("lantern"):
		(J.lantern as Node3D).visible = p.get("lantern", false)
	var hunch: float = style.get("hunch", 0.0)
	if hunch != 0.0:
		J.spine.rotation.x += hunch; J.head.rotation.x -= hunch * 0.7
	var walking := anim == "walk"
	_stance(p)
	if walking:
		cape_flow = _walk(p)
	else:
		_idle(p)
	match anim:
		"windup":
			_windup(p)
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
		"aim":
			_aim(p, false)
		"shoot":
			_aim(p, true)
		"slam_windup":
			_slam_windup(p)
		"slam":
			_slam(p)
		"stuck":
			_stuck(p)
		"roar":
			_roar(p)
		"raise":
			_raise(p)
		"lying":
			_lie(p, 1.0, true); cape_flow = -0.2
		"kneel":
			_kneel(p)
		"dead":
			# the order's knights sink to one knee first, then fall; everyone else just falls
			var at: float = p.get("anim_t", 0.0)
			var knightly: bool = style.get("shield", false)
			var from_kneel := _from_anim == "kneel"
			if knightly:
				_kneel({"t": t, "anim_t": 10.0 if from_kneel else at})
			var k := ease_in_out(clamp01((at - (0.1 if from_kneel else 0.45)) / 0.6)) if knightly else ease_out(clamp01(at / 0.55))
			_lie(p, k, false); cape_flow = lerpf(cape_flow, -0.2, k)
		"hold":
			_hold(p)
		"stun":
			_stun(p)
	if _shield_up > 0.0:
		_raise_shield(_shield_up)
	_shield_up = 0.0
	if cape_mat:
		cape_mat.set_shader_parameter("flow", cape_flow)
		cape_mat.set_shader_parameter("sway", cape_sway * sin(t * 9.0))
		cape_mat.set_shader_parameter("wave", cape_wave)
	_apply_fx(p)


## Arm / weapon rest posture per weapon type.
func _stance(p: Dictionary) -> void:
	var br := sin(p.get("t", 0.0) * 2.1 + seed_) * 0.03
	match style.get("weapon", "none"):
		"sword":
			if style.get("shield", false):
				arm(0, -0.3 + br, 0.22, 0.1, 1.1); wrist(0, 0.95, -0.65)
				arm(1, -0.25 - br, 0.22, 1.0, 0.75)
			else:
				arm(0, -0.2 + br, 0.15, 0.1, 0.9); wrist(0, 0.8)
				arm(1, -0.05 - br, 0.18, 0.0, 0.35)
		"axe":
			arm(0, -0.25 + br, 0.25, 0.2, 0.9); wrist(0, 0.55, -0.6)
			arm(1, -0.05 - br, 0.25, 0.0, 0.35)
		"club":
			arm(0, -0.4 + br, 0.35, 0.1, 2.0); wrist(0, -0.35, 0.0, -0.2)
			arm(1, -0.05 - br, 0.25, 0.0, 0.35)
		"bigclub":
			arm(0, -0.4 + br, 0.4, 0.1, 2.0); wrist(0, -0.35, -0.35, -0.2)
			arm(1, -0.1 - br, 0.3, 0.0, 0.4)
		"greataxe":
			arm(0, -0.2 + br, 0.3, 0.0, 1.3); wrist(0, 0.05, -0.3)
			arm(1, -0.1 - br, 0.35, 0.3, 0.9)
		"bow":
			arm(0, -0.05 + br, 0.2, 0.0, 0.3)
			arm(1, -0.25 - br, 0.2, 0.0, 0.6); wrist(1, -1.2)
		"spear":
			arm(0, -0.1 + br, 0.15, 0.25, 1.45); wrist(0, -1.45)
			arm(1, -0.03 - br, 0.15, 0.0, 0.25)
		"shoulderaxe":
			arm(0, -0.4 + br, 0.42, 0.1, 2.0); wrist(0, -0.35, -0.75)
			arm(1, -0.03 - br, 0.15, 0.0, 0.25)
		"hammer":
			arm(0, -0.05 + br, 0.2, 0.0, 0.35); wrist(0, 1.1)
			arm(1, -0.03 - br, 0.2, 0.0, 0.3)
		"cane":
			arm(0, -0.35 + br, 0.15, 0.1, 0.7); wrist(0, 1.15)
			arm(1, -0.03 - br, 0.12, 0.0, 0.3)
		"hands":
			if kind == "monk":
				arm(0, -0.35, 0.05, 0.6, 1.25, 0.25); arm(1, -0.35, 0.05, 0.6, 1.25, 0.25)
			elif kind == "ghoul":
				arm(0, -0.55 + br, 0.25, 0.3, 0.5); arm(1, -0.6 - br, 0.25, 0.3, 0.45)
			else:
				arm(0, -0.05 + br, 0.18, 0.0, 0.35); arm(1, -0.05 - br, 0.18, 0.0, 0.35)
		_:
			if style.get("female", false):
				arm(0, -0.1 + br, 0.1, 0.4, 0.5); arm(1, -0.1 - br, 0.1, 0.4, 0.5)
			else:
				arm(0, -0.03 + br, 0.17, 0.0, 0.3); arm(1, -0.03 - br, 0.17, 0.0, 0.3)


func _idle(p: Dictionary) -> void:
	var t: float = p.get("t", 0.0) + seed_
	var b := sin(t * 2.1)
	J.spine.rotation.x += b * 0.012
	J.spine.position.y += b * 0.002
	J.head.rotation.x += -b * 0.01
	J.head.rotation.y += sin(t * 0.45) * 0.1
	J.head.rotation.z += sin(t * 0.7) * 0.025
	J.pelvis.rotation.z += sin(t * 0.6) * 0.012
	var heavy: float = style.get("heavy", 0.0)
	if heavy > 0.0:
		J.spine.rotation.x += sin(t * 1.4) * 0.02 * heavy
	if style.get("jaw", false):
		_jaw(maxf(0.0, sin(t * 0.9)) * 0.06)
	leg(0, 0.02, 0.03, 0.04); leg(1, -0.02, 0.03, 0.04)
	if J.has("lantern"):
		J.lantern.rotation.x = sin(t * 1.5) * 0.05


func _walk(p: Dictionary) -> float:
	var cyc := 1.0 / (0.55 * height) * float(style.get("stride", 1.0))
	var w: float = p.get("walk_phase", 0.0) * TAU * cyc
	var s := sin(w); var c := cos(w)
	var heavy: float = style.get("heavy", 0.0)
	var amp := 0.55 - heavy * 0.12
	leg(0, s * amp, maxf(0.0, c) * 0.85 + 0.08, 0.02)
	leg(1, -s * amp, maxf(0.0, -c) * 0.85 + 0.08, 0.02)
	J.pelvis.position.y += -0.028 * s * s + 0.006 * absf(c)
	J.pelvis.rotation.y += -s * 0.1
	J.pelvis.rotation.z += s * 0.03 * (1.0 + heavy * 2.0)
	J.spine.rotation.y += s * 0.14
	J.spine.rotation.x += 0.07
	J.head.rotation.y += -s * 0.08
	J.head.rotation.z += -s * 0.03
	var wt: String = style.get("weapon", "none")
	var wpn := wt != "none" and wt != "hands"
	var free := 0.5 if not wpn else 0.45
	J.armR.rotation.x += s * (0.18 if wpn else free)
	J.armL.rotation.x += -s * (0.15 if style.get("shield", false) or wt == "bow" or wt == "greataxe" else free)
	if wt == "hands" and kind == "monk":
		J.armR.rotation.x -= s * free * 0.8; J.armL.rotation.x += s * free * 0.8
	if J.has("skirt"):
		J.skirt.rotation.z += s * 0.06; J.skirt.rotation.x += -absf(c) * 0.03
	if J.has("lantern"):
		J.lantern.rotation.x = -s * 0.35
	if style.get("jaw", false) and heavy > 0.0:
		_jaw(0.12)
	return 0.42 + sin(w * 2.0) * 0.08


func _act(p: Dictionary, dur: float) -> float:
	if p.has("progress"):
		return clamp01(p.progress)
	return clamp01(p.get("anim_t", 0.0) / dur)


func _windup(p: Dictionary) -> void:
	var w: String = style.get("weapon", "none")
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.18))
	var tr := sin(p.get("t", 0.0) * 40.0) * 0.015
	match w:
		"axe", "club", "greataxe", "bigclub":
			var two := w == "greataxe" or w == "bigclub"
			if two:
				arm(0, lerpf(-0.3, -2.75, k), 0.15, 0.2, lerpf(0.9, 1.3, k), 0.25); wrist(0, lerpf(0.3, 1.6, k), lerpf(-0.4, 0.0, k))
				arm(1, lerpf(-0.3, -2.75, k), 0.05, 0.2, lerpf(0.9, 1.3, k), 0.4)
			else:
				arm(0, lerpf(-0.3, -2.45, k), lerpf(0.25, 0.75, k), 0.2, lerpf(0.9, 1.2, k), -0.25 * k); wrist(0, lerpf(0.55, 1.45, k), lerpf(-0.6, -0.5, k))
			J.spine.rotation.x += -0.2 * k; J.spine.rotation.y += -0.25 * k
			J.head.rotation.x += -0.1 * k
			leg(0, -0.25 * k, 0.2 * k); leg(1, 0.3 * k, 0.25 * k)
			J.pelvis.position.y -= 0.015 * k
			if style.get("jaw", false):
				_jaw(0.3 * k)
		"bow":
			_aim(p, false)
			return
		_:
			var d: float = p.get("swing_dir", 1.0)
			if w == "spear":
				arm(0, lerpf(-0.1, -1.2, k), 0.3, 0.2, lerpf(1.45, 2.1, k), -0.2); wrist(0, 1.5)
			elif w == "hands" and kind == "ghoul":
				arm(0, -2.4, 0.4, 0.0, 0.6); arm(1, -2.4, 0.4, 0.0, 0.6); _jaw(0.4)
			elif d > 0:
				arm(0, lerpf(-0.3, -1.5, k), lerpf(0.2, 0.65, k), 0.2, lerpf(1.1, 0.9, k), lerpf(0.0, -0.8, k)); wrist(0, lerpf(0.95, 1.3, k), lerpf(-0.65, -0.3, k))
			else:
				arm(0, lerpf(-0.3, -1.45, k), 0.0, 0.2, lerpf(1.15, 1.9, k), lerpf(0.0, 1.1, k)); wrist(0, lerpf(0.55, 1.4, k))
			J.spine.rotation.y += -0.45 * k * (0.5 if w == "spear" else d)
			J.pelvis.position.y -= 0.018 * k
			leg(0, -0.25 * k, 0.25 * k); leg(1, 0.3 * k, 0.25 * k)
			if style.get("shield", false):
				arm(1, -0.7, 0.2, 1.2, 1.2, 0.3)
	J.spine.rotation.z += tr


func _attack(p: Dictionary) -> void:
	var w: String = style.get("weapon", "none")
	var d: float = p.get("swing_dir", 1.0)
	var k := _act(p, 0.28)
	var e := ease_out(clamp01(k * 1.25))
	match w:
		"spear":
			var th := ease_out(k / 0.35) if k < 0.35 else 1.0 - (k - 0.35) / 0.65 * 0.4
			arm(0, -1.45, 0.25, 0.2, lerpf(2.1, 0.1, th), 0.1); wrist(0, 1.5)
			J.spine.rotation.x += 0.15 * th; J.spine.rotation.y += 0.25 * th
			leg(0, 0.35 * th, 0.3); leg(1, -0.3 * th, 0.15)
		"hands":
			# claw swipe / two-handed shove
			var ang := lerpf(-1.2 if d > 0 else 1.0, 1.0 if d > 0 else -1.2, e)
			arm(0, -1.4 + e * 0.3, 0.3, 0.0, 0.35, ang * 0.7)
			arm(1, -1.4 + (1.0 - e) * 0.3, 0.3, 0.0, 0.35, -ang * 0.7)
			J.spine.rotation.y += ang * 0.3; J.spine.rotation.x += 0.2
			_jaw(0.45)
			leg(0, 0.3, 0.3); leg(1, -0.25, 0.2)
		"axe", "club", "greataxe", "bigclub":
			# overhead chop (diagonal by swing_dir)
			var two := w == "greataxe" or w == "bigclub"
			var flex := lerpf(-2.75 if two else -2.45, -0.55, e)
			var elb := lerpf(1.3 if two else 1.2, 0.1, e)
			var yaw := lerpf(-0.35 if d > 0 else 0.45, 0.5 if d > 0 else -0.3, e)
			arm(0, flex, 0.15 if two else lerpf(0.75, 0.15, e), 0.2, elb, yaw + (0.35 if two else 0.0))
			wrist(0, lerpf(1.6 if two else 1.45, 0.75, e), 0.0 if two else lerpf(-0.5, 0.0, e))
			if two:
				arm(1, flex, 0.05, 0.2, elb, 0.5 - yaw * 0.5)
			else:
				arm(1, -0.4, 0.4, 0.0, 0.6)
			J.spine.rotation.x += lerpf(-0.2, 0.38, e); J.spine.rotation.y += lerpf(-0.25, 0.25 * d, e)
			J.head.rotation.x += lerpf(-0.1, 0.1, e)
			J.pelvis.position.y -= 0.025 * e
			leg(0, 0.35 * e, 0.35 * e); leg(1, -0.3 * e, 0.2)
			if style.get("jaw", false):
				_jaw(0.4)
		"bow":
			_aim(p, true)
		_:
			# horizontal slash across the front (sword, hammer, cane, none, shoulderaxe)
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
	_jaw(0.35 * k)


func _block(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.12))
	if style.get("shield", false):
		_shield_up = k
		arm(1, lerpf(-0.25, -1.05, k), 0.05, lerpf(1.0, 1.45, k), lerpf(0.75, 1.25, k), lerpf(0.0, 0.55, k))
		arm(0, lerpf(-0.3, -0.75, k), 0.3, 0.1, lerpf(1.15, 1.55, k), -0.15); wrist(0, 0.2)
	else:
		var w: String = style.get("weapon", "none")
		if w in ["sword", "axe", "club", "spear", "greataxe", "bigclub"]:
			arm(0, -1.2 * k - 0.2, 0.2, 0.3, 1.2, 0.6 * k); wrist(0, -0.6 * k)
			arm(1, -1.0 * k - 0.2, 0.2, 0.6, 1.4, 0.4 * k)
		else:
			arm(0, -1.3 * k, 0.1, 0.6, 1.9, 0.5); arm(1, -1.3 * k, 0.1, 0.6, 1.9, 0.5)
	J.spine.rotation.x += 0.1 * k; J.head.rotation.x += 0.05 * k
	J.pelvis.position.y -= 0.02 * k
	var mv: float = p.get("moving", 0.0)
	if mv > 0.0:
		# short, guarded steps while the shield stays up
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
	if style.get("weapon", "") != "sword":
		_windup(p)
		return
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.25))
	var tr := sin(p.get("t", 0.0) * 33.0) * 0.01 * (1.0 if p.get("tint", "") == "charged" else 0.4)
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


## Bow: draw (aim) and release (shoot). Other weapons fall back to windup / attack.
func _aim(p: Dictionary, shoot: bool) -> void:
	if style.get("weapon", "") != "bow":
		if shoot:
			_attack(p)
		else:
			_windup(p)
		return
	var at: float = p.get("anim_t", 0.0)
	var k := ease_out(clamp01(at / 0.25))
	# bow arm extended forward, string hand drawn to the cheek
	arm(1, lerpf(-0.25, -1.5, k), -0.05, 0.0, 0.08, lerpf(0.0, 0.18, k)); wrist(1, lerpf(-1.2, 0.0, k), lerpf(0.0, 0.75, k), 0.0)
	var draw := 0.11 * k
	if shoot:
		var rel := clamp01(at / 0.12)
		var back := pow(1.0 - clamp01((at - 0.12) / 0.35), 2.0)
		draw = 0.11 * (1.0 - clamp01(at / 0.05))   # the string snaps forward
		arm(1, -1.5, -0.05, 0.0, 0.08, 0.18); wrist(1, 0.0, 0.75, 0.0)
		arm(0, -1.35, 0.55, 0.2, lerpf(2.2, 1.6, rel) * back + 0.5 * (1.0 - back), -0.3 * rel)
		if J.has("arrow"):
			(J.arrow as Node3D).visible = at < 0.03
		k = 1.0
	else:
		arm(0, lerpf(-0.05, -1.4, k), lerpf(0.2, 0.15, k), 0.2, lerpf(0.3, 2.35, k), lerpf(0.0, 0.5, k))
		if J.has("arrow"):
			(J.arrow as Node3D).visible = k > 0.4
	J.spine.rotation.y += -0.35 * k; J.head.rotation.y += 0.3 * k
	leg(0, -0.2 * k, 0.12 * k, 0.06); leg(1, 0.25 * k, 0.12 * k, 0.06)
	if J.has("arrow"):
		J.arrow.position.y = 0.01 + draw
	if J.has("strT") and J.has("strB"):
		var half: float = J.strT.get_meta("half", 0.22)
		var len := sqrt(half * half + draw * draw)
		J.strT.rotation.x = atan2(-half, draw); J.strT.scale.y = len
		J.strB.rotation.x = atan2(half, draw); J.strB.scale.y = len


func _is_big() -> bool:
	return style.get("weapon", "") in ["bigclub", "club"]


func _slam_windup(p: Dictionary) -> void:
	if not _is_big():
		_windup(p)
		return
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.35))
	var tr := sin(p.get("t", 0.0) * 30.0) * 0.02 * k
	arm(0, lerpf(-0.4, -2.95, k), 0.0, 0.2, lerpf(2.0, 1.0, k), 0.45); wrist(0, lerpf(-0.35, 1.5, k))
	arm(1, lerpf(-0.1, -2.95, k), 0.0, 0.2, lerpf(0.4, 1.0, k), 0.45)
	J.spine.rotation.x += -0.28 * k + tr; J.head.rotation.x += -0.2 * k
	J.pelvis.position.y -= 0.01 * k
	leg(0, 0.1 * k, 0.2 * k, 0.1 * k); leg(1, -0.1 * k, 0.2 * k, 0.1 * k)
	_jaw(0.35 * k)


func _slam_pose(e: float) -> void:
	arm(0, lerpf(-2.95, -0.75, e), 0.0, 0.2, lerpf(1.0, 0.05, e), 0.45); wrist(0, lerpf(1.5, 0.95, e))
	arm(1, lerpf(-2.95, -0.75, e), 0.0, 0.2, lerpf(1.0, 0.05, e), 0.45)
	J.spine.rotation.x += lerpf(-0.28, 0.55, e); J.head.rotation.x += lerpf(-0.2, -0.25, e)
	J.pelvis.position.y -= 0.035 * e
	leg(0, 0.35 * e, 0.45 * e, 0.12); leg(1, -0.25 * e, 0.3 * e, 0.12)


func _slam(p: Dictionary) -> void:
	if not _is_big():
		_attack(p)
		return
	var k := _act(p, 0.5)
	_slam_pose(ease_out(clamp01(k / 0.3)))
	if k > 0.3:
		J.spine.rotation.x += sin((k - 0.3) * 30.0) * maxf(0.0, 1.0 - (k - 0.3) * 3.0) * 0.04
	_jaw(0.4)


func _stuck(p: Dictionary) -> void:
	if not _is_big():
		_stun(p)
		return
	var t: float = p.get("t", 0.0)
	_slam_pose(1.0)
	var jerk := maxf(0.0, sin(t * 9.0)) * 0.08 + sin(t * 31.0) * 0.012
	J.spine.rotation.x -= 0.35 + jerk
	J.armR.rotation.x -= jerk * 0.6 + 0.12; J.armL.rotation.x -= jerk * 0.6 + 0.12
	J.head.rotation.x -= 0.25 + jerk; J.head.rotation.z += sin(t * 5.0) * 0.05
	J.pelvis.position.z -= 0.04 + jerk * 0.15
	leg(0, 0.45, 0.55, 0.12); leg(1, -0.15, 0.25, 0.12)
	_jaw(0.25 + jerk * 2.0)


func _roar(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.3))
	var sh := sin(p.get("t", 0.0) * 32.0) * 0.035 * k
	J.head.rotation.x += -0.5 * k; J.head.rotation.y += sh
	J.spine.rotation.x += -0.25 * k
	_jaw(0.6 * k)
	arm(0, lerpf(J.armR.rotation.x, -0.7, k), lerpf(0.2, 0.95, k), 0.4, lerpf(0.6, 0.9, k))
	arm(1, lerpf(J.armL.rotation.x, -0.7, k), lerpf(0.2, 0.95, k), 0.4, lerpf(0.6, 0.9, k))
	J.pelvis.position.y -= 0.015 * k
	leg(0, 0.1 * k, 0.25 * k, 0.1 * k); leg(1, -0.1 * k, 0.25 * k, 0.1 * k)


## Karrok raises his axe to the sky.
func _raise(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.3))
	var sh := sin(p.get("t", 0.0) * 26.0) * 0.03 * k
	# (the browser version left the wrist straight, which pointed the haft backwards; here the axe points at the sky)
	arm(0, lerpf(-0.45, -2.95, k), 0.25, 0.2, lerpf(1.2, 0.15, k)); wrist(0, lerpf(-0.1, 1.35, k), lerpf(0.0, -0.3, k))
	arm(1, -0.45, 0.55, 0.3, 1.7, 0.1)
	J.head.rotation.x += -0.4 * k; J.head.rotation.y += sh
	J.spine.rotation.x += -0.18 * k
	_jaw(0.55 * k)
	leg(0, 0.12 * k, 0.15, 0.08); leg(1, -0.12 * k, 0.15, 0.08)


## Lie on the back (k = blend 0..1). The body settles across the screen (world X) so it reads from the steep camera.
func _lie(p: Dictionary, k: float, alive: bool) -> void:
	var b := sin(p.get("t", 0.0) * 1.6 + seed_) if alive else 0.0
	J.lean.rotation.x = LEAN * (1.0 - k)
	var a := facing
	var head_ang := 0.0 if cos(a) < -0.01 else PI
	var d := wrapf(a + PI - head_ang, -PI, PI)
	J.pelvis.rotation.x += -PI / 2.0 * k
	J.pelvis.rotation.y += d * k
	J.pelvis.position.y = lerpf(J.pelvis.position.y, 0.085, k)
	J.pelvis.position.x += 0.2 * k * sin(d * k)
	J.pelvis.position.z += 0.2 * k * cos(d * k)
	J.spine.rotation.x = lerpf(J.spine.rotation.x, b * 0.015, k)
	J.head.rotation.x = lerpf(J.head.rotation.x, 0.45 if alive else 0.15, k)
	J.head.rotation.y = lerpf(J.head.rotation.y, 0.25 if alive else 0.55, k)
	if alive:
		arm(0, -0.25, 0.1, 0.5, 1.9, 0.5)
		arm(1, 0.05, 0.4, 0.0, 0.3)
		leg(0, 0.35, 0.65, 0.05); leg(1, 0.0, 0.08, 0.1)
		J.spine.position.y += b * 0.003   # laboured breathing
	else:
		_blend_arm(0, -0.4, 0.9, 0.0, 0.4, 0.0, k); J.handR.rotation.x = lerpf(J.handR.rotation.x, 1.4, k)
		_blend_arm(1, 0.0, 0.7, 0.4, 0.5, 0.0, k)
		_blend_leg(0, 0.12, 0.15, 0.08, k); _blend_leg(1, 0.0, 0.08, 0.12, k)
	_jaw((0.1 if alive else 0.3) * k)


func _kneel(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.4))
	var b := sin(p.get("t", 0.0) * 1.7 + seed_) * 0.012
	J.pelvis.position.y -= 0.105 * k
	leg(0, lerpf(0.02, 1.45, k), lerpf(0.03, 1.5, k), 0.05)
	leg(1, lerpf(-0.02, -0.15, k), lerpf(0.03, 1.72, k), 0.05)
	J.spine.rotation.x += 0.12 * k + b; J.head.rotation.x += 0.4 * k
	if style.get("weapon", "") == "sword":
		# sword planted point-down in front, both hands on the pommel
		arm(0, lerpf(-0.3, -0.85, k), 0.05, 0.4, lerpf(1.15, 0.55, k), lerpf(0.0, 0.45, k)); wrist(0, lerpf(0.95, 2.1, k), lerpf(-0.65, 0.0, k), 0.0)
		if style.get("shield", false):
			arm(1, lerpf(-0.25, -0.35, k), 0.4, 1.3, 0.6, 0.0)
		else:
			arm(1, -0.85, 0.05, 0.4, 0.55, 0.45)
	elif style.get("weapon", "") == "hands":
		# hands resting on the raised knee
		arm(0, lerpf(-0.05, -0.75, k), 0.1, 0.3, lerpf(0.35, 0.9, k), lerpf(0.0, 0.25, k))
		arm(1, lerpf(-0.05, -0.3, k), 0.2, 0.2, lerpf(0.35, 0.6, k))


func _hold(p: Dictionary) -> void:
	var k := ease_out(clamp01(p.get("anim_t", 0.0) / 0.3))
	if J.has("weapon") and style.get("weapon", "") == "sword":
		(J.weapon as Node3D).visible = false
	arm(0, lerpf(-0.3, -2.95, k), lerpf(0.18, 0.4, k), 0.0, lerpf(1.0, 0.25, k), 0.0); wrist(0, 0.0)
	arm(1, lerpf(-0.3, -2.95, k), lerpf(0.18, 0.4, k), 0.0, lerpf(1.0, 0.25, k), 0.0); wrist(1, 0.0)
	J.head.rotation.x += -0.15 * k; J.spine.rotation.x += -0.08 * k
	J.pelvis.position.y += 0.01 * sin(p.get("t", 0.0) * 3.0)


func _stun(p: Dictionary) -> void:
	var ph: float = p.get("t", 0.0) * 6.5
	J.pelvis.rotation.z += sin(ph) * 0.09
	J.spine.rotation.z += sin(ph + 0.6) * 0.12
	J.spine.rotation.x += cos(ph) * 0.08 + 0.12
	J.head.rotation.z += sin(ph + 1.4) * 0.28
	J.head.rotation.x += 0.2 + cos(ph + 1.0) * 0.1
	J.armR.rotation.x = -0.1 + sin(ph + 2.0) * 0.15; J.armL.rotation.x = -0.1 + sin(ph + 2.5) * 0.15
	J.foreR.rotation.x = -0.3; J.foreL.rotation.x = -0.3
	leg(0, 0.05, 0.25, 0.08); leg(1, -0.05, 0.25, 0.08)
	J.pelvis.position.y -= 0.015
	_jaw(0.3)
