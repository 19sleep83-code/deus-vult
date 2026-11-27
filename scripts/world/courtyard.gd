@tool
class_name Courtyard
extends Node3D
## Look-test set: the chapel courtyard of Hohenwacht at night, burning (first scene of the prologue).
## Built in code for now; the real levels will be painted with a GridMap in the editor.

const BANNER_SHADER := preload("res://shaders/banner.gdshader")

var _stone: StandardMaterial3D
var _floor: Material
var _wood: StandardMaterial3D


func _ready() -> void:
	if get_child_count() > 0:
		return
	_stone = MatKit.m(Color(1, 1, 1), {"r": 0.92, "c": 0.0, "map": WorldTex.get_tex("brick"), "nrm": WorldTex.get_tex("brick_n"), "nrm_s": 1.2, "outline": false})
	_stone.uv1_triplanar = true
	_stone.uv1_world_triplanar = true
	_stone.uv1_scale = Vector3(0.36, 0.36, 0.36)
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/ground.gdshader")
	gm.set_shader_parameter("albedo_tex", WorldTex.get_tex("cobble"))
	gm.set_shader_parameter("normal_tex", WorldTex.get_tex("cobble_n"))
	var nt := NoiseTexture2D.new()
	nt.width = 256; nt.height = 256; nt.seamless = true; nt.generate_mipmaps = true
	var fn := FastNoiseLite.new(); fn.frequency = 0.012; fn.fractal_octaves = 4
	nt.noise = fn
	gm.set_shader_parameter("macro_noise", nt)
	_floor = gm
	_wood = MatKit.m(Color(1, 1, 1), {"r": 0.8, "c": 0.05, "map": WorldTex.get_tex("planks"), "nrm": WorldTex.get_tex("planks_n")})
	build()


func build() -> void:
	# ground
	_static_box(Vector3(0, -0.25, 0), Vector3(44, 0.5, 34), _floor, true)
	for i in 7:
		var d := Decal.new()
		d.texture_albedo = WorldTex.get_tex("dirt")
		d.size = Vector3(3.5 + i % 3, 1.0, 3.0 + (i * 7) % 3)
		d.position = Vector3(-8 + i * 2.7, 0, -3 + (i * 5) % 9 - 2)
		d.rotation.y = i * 1.3
		d.albedo_mix = 0.85
		add_child(d)
	# north wall with the gate to the outer bailey, side walls, corner towers
	_wall(Vector3(-11, 0, -8), Vector3(-1.8, 0, -8), 3.4)
	_wall(Vector3(1.8, 0, -8), Vector3(11, 0, -8), 3.4)
	_wall(Vector3(-11, 0, -8), Vector3(-11, 0, 7), 3.4)
	_wall(Vector3(11, 0, -8), Vector3(11, 0, 7), 3.4)
	_gate(Vector3(0, 0, -8))
	_tower(Vector3(-11, 0, -8))
	_tower(Vector3(11, 0, -8))
	# stairs up to the rampart on the west wall
	for i in 6:
		_static_box(Vector3(-9.6, 0.25 + i * 0.5, -1.0 - i * 0.75), Vector3(1.6, 0.5 + i * 1.0, 0.75), _stone, true, Vector3(0, -i * 0.25, 0))
	# banners and torches on the north wall
	for x in [-7.5, -3.5, 3.5, 7.5]:
		_banner(Vector3(x, 3.05, -7.22))
	for x in [-5.5, 5.5]:
		Fx.torch(self, Vector3(x, 1.9, -7.2))
	Fx.torch(self, Vector3(-2.4, 1.9, -7.2))
	Fx.torch(self, Vector3(2.4, 1.9, -7.2))
	# props: burning hay cart, barrels, crates, well, rubble
	_cart(Vector3(6.5, 0, -2.5), 0.4)
	Fx.fire(self, Vector3(6.4, 0.9, -2.5), 1.6)
	for p in [Vector3(-7.8, 0, -6.4), Vector3(-7.0, 0, -6.6), Vector3(-7.4, 0, -5.7)]:
		_barrel(p)
	_crate(Vector3(8.6, 0, -6.3), 0.9, 0.3)
	_crate(Vector3(9.4, 0, -5.6), 0.7, -0.2)
	_crate(Vector3(8.7, 0.9, -6.2), 0.6, 0.6)
	_well(Vector3(-5.0, 0, 2.5))
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 18:
		var p := Vector3(rng.randf_range(-9, 9), 0.06, rng.randf_range(-7, 5))
		if p.length() < 2.0:
			continue
		var r := MeshInstance3D.new()
		r.mesh = MeshKit.rbox(rng.randf_range(0.15, 0.4), rng.randf_range(0.1, 0.22), rng.randf_range(0.15, 0.35), 0.05)
		r.material_override = _stone
		r.position = p; r.rotation = Vector3(rng.randf() * 0.4, rng.randf() * TAU, rng.randf() * 0.4)
		add_child(r)
	# the gate is blocked by fire (as in the prologue)
	Fx.fire(self, Vector3(-0.7, 0, -7.6), 1.1)
	Fx.fire(self, Vector3(0.8, 0, -7.9), 1.0, false)
	# ash over everything
	Fx.ash(self, Vector3(0, 9, -1), Vector3(14, 1, 10))


# ------------------------------------------------------------ building blocks
func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat
	mi.position = pos; mi.rotation = rot
	add_child(mi)
	return mi


func _static_box(pos: Vector3, size: Vector3, mat: Material, collide := true, rot := Vector3.ZERO) -> void:
	var bm := BoxMesh.new(); bm.size = size
	_mesh(bm, mat, pos, rot)
	if collide:
		var b := StaticBody3D.new()
		b.position = pos; b.rotation = rot
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size
		cs.shape = sh; b.add_child(cs); add_child(b)


func _wall(a: Vector3, b: Vector3, h: float, thick := 1.3) -> void:
	var d := b - a
	var len := d.length()
	var mid := (a + b) * 0.5
	var ang := atan2(d.x, d.z)
	_static_box(mid + Vector3(0, h * 0.5, 0), Vector3(thick, h, len), _stone, true, Vector3(0, ang, 0))
	# walkway lip + merlons on the outer half
	var dir := d.normalized()
	var out := Vector3(dir.z, 0, -dir.x)   # left of the direction
	var n := int(len / 1.1)
	for i in n:
		var p := a + dir * ((i + 0.5) * len / n) + out * (thick * 0.3) + Vector3(0, h + 0.3, 0)
		if i % 2 == 0:
			_mesh(MeshKit.rbox(thick * 0.4, 0.6, len / n * 0.95, 0.03), _stone, p, Vector3(0, ang, 0))
	# a darker plinth course
	_mesh(MeshKit.rbox(thick + 0.12, 0.35, len, 0.04), _stone, mid + Vector3(0, 0.17, 0), Vector3(0, ang, 0))


func _tower(p: Vector3) -> void:
	_mesh(MeshKit.cylinder(2.0, 2.15, 5.2, 28), _stone, p + Vector3(0, 2.6, 0))
	_mesh(MeshKit.cylinder(2.3, 2.3, 0.4, 28), _stone, p + Vector3(0, 5.3, 0))
	for i in 10:
		var a := TAU * i / 10.0
		_mesh(MeshKit.rbox(0.55, 0.7, 0.4, 0.03), _stone, p + Vector3(sin(a) * 2.1, 5.85, cos(a) * 2.1), Vector3(0, a, 0))
	var b := StaticBody3D.new(); b.position = p + Vector3(0, 2.6, 0)
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 2.1; sh.height = 5.2
	cs.shape = sh; b.add_child(cs); add_child(b)


func _gate(p: Vector3) -> void:
	for sx in [-1.0, 1.0]:
		_static_box(p + Vector3(sx * 1.55, 1.9, 0), Vector3(0.6, 3.8, 1.6), _stone)
	_mesh(MeshKit.torus(1.55, 0.3, PI, 24), _stone, p + Vector3(0, 2.6, 0.5))
	_mesh(MeshKit.torus(1.55, 0.3, PI, 24), _stone, p + Vector3(0, 2.6, -0.5))
	_static_box(p + Vector3(0, 4.0, 0), Vector3(3.8, 0.9, 1.6), _stone)
	# broken gate wings, one hanging open
	_mesh(MeshKit.rbox(1.3, 2.6, 0.14, 0.03), _wood, p + Vector3(-1.75, 1.3, 0.9), Vector3(0, -1.2, 0))
	_mesh(MeshKit.rbox(1.3, 2.4, 0.14, 0.03), _wood, p + Vector3(1.2, 0.35, 1.2), Vector3(-1.45, 0.3, 0.1))
	var block := StaticBody3D.new(); block.position = p + Vector3(0, 1.0, 0)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(2.6, 2, 1.2)
	cs.shape = sh; block.add_child(cs); add_child(block)


func _banner(p: Vector3) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.1, 2.2)
	pm.subdivide_width = 6; pm.subdivide_depth = 14
	pm.orientation = PlaneMesh.FACE_Z
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var sm := ShaderMaterial.new(); sm.shader = BANNER_SHADER
	sm.set_shader_parameter("albedo_tex", WorldTex.get_tex("banner"))
	mi.material_override = sm
	mi.position = p + Vector3(0, -1.1, 0)
	add_child(mi)
	_mesh(MeshKit.cylinder(0.035, 0.035, 1.3, 8), MatKit.dleather(), p + Vector3(0, 0.02, 0.02), Vector3(0, 0, PI / 2))
	for sx in [-0.68, 0.68]:
		_mesh(MeshKit.sphere(0.05, 10, 8), MatKit.brass(), p + Vector3(sx, 0.02, 0.02))


func _barrel(p: Vector3) -> void:
	var prof := [Vector2(0.3, 0.0), Vector2(0.36, 0.25), Vector2(0.38, 0.45), Vector2(0.36, 0.65), Vector2(0.3, 0.9)]
	var m := _mesh(MeshKit.lathe(prof, 20), _wood, p)
	m.material_override = _wood
	_mesh(MeshKit.cylinder(0.3, 0.3, 0.02, 20), _wood, p + Vector3(0, 0.9, 0))
	for y in [0.15, 0.75]:
		_mesh(MeshKit.torus(0.355 if y < 0.5 else 0.345, 0.018, TAU, 24), MatKit.iron(), p + Vector3(0, y, 0), Vector3(PI / 2, 0, 0))
	var b := StaticBody3D.new(); b.position = p + Vector3(0, 0.45, 0)
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.38; sh.height = 0.9
	cs.shape = sh; b.add_child(cs); add_child(b)


func _crate(p: Vector3, s: float, rot: float) -> void:
	_mesh(MeshKit.rbox(s, s, s, 0.03), _wood, p + Vector3(0, s / 2, 0), Vector3(0, rot, 0))
	for k in 4:
		var a := rot + k * PI / 2
		_mesh(MeshKit.rbox(0.06, s * 1.02, 0.06, 0.01), MatKit.iron(), p + Vector3(0, s / 2, 0) + Vector3(cos(a) - sin(a), 0, -sin(a) - cos(a)) * s * 0.49 * Vector3(1, 0, 1), Vector3(0, rot, 0))
	var b := StaticBody3D.new(); b.position = p + Vector3(0, s / 2, 0); b.rotation.y = rot
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(s, s, s)
	cs.shape = sh; b.add_child(cs); add_child(b)


func _cart(p: Vector3, rot: float) -> void:
	var root := Node3D.new(); root.position = p; root.rotation.y = rot; add_child(root)
	var bed := MeshInstance3D.new(); bed.mesh = MeshKit.rbox(2.4, 0.15, 1.3, 0.03); bed.material_override = _wood
	bed.position = Vector3(0, 0.7, 0); root.add_child(bed)
	for sz in [-1.0, 1.0]:
		var side := MeshInstance3D.new(); side.mesh = MeshKit.rbox(2.4, 0.4, 0.08, 0.02); side.material_override = _wood
		side.position = Vector3(0, 0.95, sz * 0.62); root.add_child(side)
		var wheel := MeshInstance3D.new(); wheel.mesh = MeshKit.torus(0.45, 0.06, TAU, 24); wheel.material_override = _wood
		wheel.position = Vector3(-0.3, 0.45, sz * 0.75); root.add_child(wheel)
		for k in 4:
			var sp := MeshInstance3D.new(); sp.mesh = MeshKit.cylinder(0.03, 0.03, 0.9, 6); sp.material_override = _wood
			sp.position = wheel.position; sp.rotation.z = k * PI / 4; root.add_child(sp)
	var hay := MeshInstance3D.new(); hay.mesh = MeshKit.sphere(0.9, 18, 10)
	hay.material_override = MatKit.m(Color("6b5228"), {"r": 1.0, "c": 0.0, "outline": false})
	hay.scale = Vector3(1.3, 0.45, 0.65); hay.position = Vector3(0.1, 1.0, 0); root.add_child(hay)
	var shaft := MeshInstance3D.new(); shaft.mesh = MeshKit.rbox(1.6, 0.08, 0.08, 0.02); shaft.material_override = _wood
	shaft.position = Vector3(1.9, 0.35, 0.3); shaft.rotation.z = 0.35; root.add_child(shaft)
	var b := StaticBody3D.new(); b.position = p + Vector3(0, 0.7, 0); b.rotation.y = rot
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(2.6, 1.4, 1.6)
	cs.shape = sh; b.add_child(cs); add_child(b)


func _well(p: Vector3) -> void:
	var ring := [Vector2(1.0, 0.0), Vector2(1.0, 0.8), Vector2(0.98, 0.9), Vector2(0.75, 0.9), Vector2(0.75, 0.2)]
	_mesh(MeshKit.lathe(ring, 32), _stone, p)
	var water := _mesh(MeshKit.cylinder(0.74, 0.74, 0.02, 24), MatKit.m(Color("0c1418"), {"r": 0.05, "c": 1.0, "outline": false}), p + Vector3(0, 0.35, 0))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx in [-0.85, 0.85]:
		_mesh(MeshKit.rbox(0.14, 2.0, 0.14, 0.03), _wood, p + Vector3(sx, 1.0, 0))
	_mesh(MeshKit.cylinder(0.08, 0.08, 1.9, 10), _wood, p + Vector3(0, 1.75, 0), Vector3(0, 0, PI / 2))
	_mesh(MeshKit.rbox(2.3, 0.08, 1.5, 0.03), _wood, p + Vector3(0, 2.15, 0.35), Vector3(0.5, 0, 0))
	_mesh(MeshKit.rbox(2.3, 0.08, 1.5, 0.03), _wood, p + Vector3(0, 2.15, -0.35), Vector3(-0.5, 0, 0))
	var b := StaticBody3D.new(); b.position = p + Vector3(0, 0.45, 0)
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 1.0; sh.height = 0.9
	cs.shape = sh; b.add_child(cs); add_child(b)
