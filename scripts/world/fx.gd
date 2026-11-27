class_name Fx
extends RefCounted
## Particle effects and lights: fires, torches, embers, ash, smoke.


static func _billboard_mat(tex: Texture2D, additive: bool, emission := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.albedo_color = Color(emission, emission, emission, 1.0)
	m.disable_receive_shadows = true
	m.no_depth_test = false
	return m


static func _ramp(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s): return s[0]))
	g.colors = PackedColorArray(stops.map(func(s): return s[1]))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _curve(points: Array) -> CurveTexture:
	var c := Curve.new()
	for p in points:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


static func _quad(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	return q


## A fire with flames, smoke, embers and a flickering light. size ~ 1 for a campfire, 2 for a burning cart.
static func fire(parent: Node3D, pos: Vector3, size := 1.0, light := true) -> Node3D:
	var root := Node3D.new()
	root.name = "Fire"
	root.position = pos
	parent.add_child(root)
	# flames
	var fl := GPUParticles3D.new()
	fl.amount = int(45 * size)
	fl.lifetime = 0.9
	fl.preprocess = 1.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35 * size
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.8 * size; pm.initial_velocity_max = 1.6 * size
	pm.gravity = Vector3(0, 1.2, 0)
	pm.damping_min = 0.5; pm.damping_max = 1.0
	pm.scale_min = 0.6; pm.scale_max = 1.2
	pm.scale_curve = _curve([Vector2(0, 0.6), Vector2(0.25, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([[0.0, Color(1.0, 0.95, 0.7, 1)], [0.25, Color(1.0, 0.6, 0.18, 1)], [0.6, Color(0.9, 0.2, 0.05, 0.8)], [1.0, Color(0.3, 0.05, 0.02, 0)]])
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.0
	fl.process_material = pm
	var fq := QuadMesh.new(); fq.size = Vector2(0.55, 1.1) * size
	fl.draw_pass_1 = fq
	fl.material_override = _billboard_mat(WorldTex.get_tex("flame"), true, 1.0)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.visibility_aabb = AABB(Vector3(-2, -1, -2) * size, Vector3(4, 6, 4) * size)
	root.add_child(fl)
	# smoke
	var sm := GPUParticles3D.new()
	sm.amount = int(26 * size)
	sm.lifetime = 4.0
	sm.preprocess = 4.0
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 0.3 * size
	sp.direction = Vector3(0.2, 1, 0)
	sp.spread = 18.0
	sp.initial_velocity_min = 0.8; sp.initial_velocity_max = 1.4
	sp.gravity = Vector3(0.25, 0.3, 0)
	sp.scale_min = 1.0; sp.scale_max = 1.8
	sp.scale_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.0)])
	sp.angle_min = -180; sp.angle_max = 180
	sp.angular_velocity_min = -20; sp.angular_velocity_max = 20
	sp.color_ramp = _ramp([[0.0, Color(0.15, 0.12, 0.1, 0)], [0.15, Color(0.16, 0.13, 0.11, 0.55)], [1.0, Color(0.1, 0.1, 0.11, 0)]])
	sm.process_material = sp
	sm.draw_pass_1 = _quad(1.6 * size)
	var smm := _billboard_mat(WorldTex.get_tex("smoke"), false)
	smm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL   # lit by the fire below
	sm.material_override = smm
	sm.position.y = 0.8 * size
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sm.visibility_aabb = AABB(Vector3(-4, -1, -4) * size, Vector3(8, 12, 8) * size)
	root.add_child(sm)
	embers(root, Vector3(0, 0.3, 0), size)
	if light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.light_energy = 2.6 * size
		l.omni_range = 7.0 * size
		l.omni_attenuation = 1.4
		l.shadow_enabled = true
		l.light_volumetric_fog_energy = 1.6
		l.position = Vector3(0, 0.8 * size, 0)
		l.set_script(load("res://scripts/world/flicker.gd"))
		root.add_child(l)
	return root


## Rising sparks.
static func embers(parent: Node3D, pos: Vector3, size := 1.0) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	e.amount = int(40 * size)
	e.lifetime = 2.2
	e.preprocess = 2.0
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4 * size
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.0; p.initial_velocity_max = 3.0
	p.gravity = Vector3(0.3, 0.4, 0)
	p.turbulence_enabled = true
	p.turbulence_noise_strength = 1.5
	p.turbulence_noise_scale = 2.0
	p.scale_min = 0.5; p.scale_max = 1.0
	p.color_ramp = _ramp([[0.0, Color(1, 0.85, 0.4, 1)], [0.6, Color(1, 0.4, 0.1, 1)], [1.0, Color(0.6, 0.1, 0.0, 0)]])
	e.process_material = p
	e.draw_pass_1 = _quad(0.06)
	e.material_override = _billboard_mat(WorldTex.get_tex("spark"), true, 4.0)
	e.position = pos
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 12, 8))
	parent.add_child(e)
	return e


## Ash falling from the burning sky over an area (centred at pos, extents in metres).
static func ash(parent: Node3D, pos: Vector3, extents: Vector3) -> GPUParticles3D:
	var a := GPUParticles3D.new()
	a.amount = 500
	a.lifetime = 9.0
	a.preprocess = 9.0
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.3, -1, 0.1)
	p.spread = 20.0
	p.initial_velocity_min = 0.3; p.initial_velocity_max = 0.7
	p.gravity = Vector3(0.15, -0.25, 0.05)
	p.turbulence_enabled = true
	p.turbulence_noise_strength = 0.8
	p.turbulence_noise_scale = 4.0
	p.angle_min = -180; p.angle_max = 180
	p.angular_velocity_min = -90; p.angular_velocity_max = 90
	p.scale_min = 0.5; p.scale_max = 1.2
	p.color_ramp = _ramp([[0.0, Color(0.55, 0.52, 0.5, 0)], [0.1, Color(0.55, 0.52, 0.5, 0.85)], [0.85, Color(0.4, 0.38, 0.36, 0.85)], [1.0, Color(0.4, 0.38, 0.36, 0)]])
	a.process_material = p
	a.draw_pass_1 = _quad(0.07)
	var m := _billboard_mat(WorldTex.get_tex("glow"), false, 1.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	a.material_override = m
	a.position = pos
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.visibility_aabb = AABB(-extents * 1.5 - Vector3(0, 10, 0), extents * 3.0 + Vector3(0, 20, 0))
	parent.add_child(a)
	return a


## Wall torch: iron bracket, wooden shaft, small flame and light.
static func torch(parent: Node3D, pos: Vector3, facing_z := 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Torch"
	root.position = pos
	parent.add_child(root)
	var iron := MatKit.iron()
	var wood := MatKit.m(Color.WHITE, {"r": 0.75, "c": 0.0, "map": CharTex.get_tex("wood")})
	var br := MeshInstance3D.new(); br.mesh = MeshKit.rbox(0.08, 0.08, 0.3, 0.02); br.material_override = iron
	br.position = Vector3(0, 0, -0.12 * facing_z); root.add_child(br)
	var sh := MeshInstance3D.new(); sh.mesh = MeshKit.cylinder(0.04, 0.03, 0.5, 10); sh.material_override = wood
	sh.rotation.x = -0.35 * facing_z; sh.position = Vector3(0, 0.15, 0.04 * facing_z); root.add_child(sh)
	var cup := MeshInstance3D.new(); cup.mesh = MeshKit.cylinder(0.08, 0.05, 0.1, 10); cup.material_override = iron
	cup.position = Vector3(0, 0.4, 0.12 * facing_z); root.add_child(cup)
	var f := GPUParticles3D.new()
	f.amount = 24; f.lifetime = 0.6; f.preprocess = 1.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.06
	pm.direction = Vector3.UP; pm.spread = 10.0
	pm.initial_velocity_min = 0.5; pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_curve = _curve([Vector2(0, 0.7), Vector2(0.3, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([[0.0, Color(1, 0.95, 0.7, 1)], [0.3, Color(1, 0.6, 0.2, 1)], [1.0, Color(0.5, 0.1, 0.02, 0)]])
	f.process_material = pm
	var tq := QuadMesh.new(); tq.size = Vector2(0.2, 0.4)
	f.draw_pass_1 = tq
	f.material_override = _billboard_mat(WorldTex.get_tex("flame"), true, 1.1)
	f.position = Vector3(0, 0.48, 0.12 * facing_z)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 1.6
	l.omni_range = 5.5
	l.omni_attenuation = 1.3
	l.shadow_enabled = true
	l.position = Vector3(0, 0.6, 0.35 * facing_z)
	l.set_script(load("res://scripts/world/flicker.gd"))
	root.add_child(l)
	return root
