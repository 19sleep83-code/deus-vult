extends Node3D

func _ready() -> void:
	var cam := Camera3D.new(); add_child(cam); cam.look_at_from_position(Vector3(0, 1.6, 3.2), Vector3(0, 0.2, 0))
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.shadow_enabled = true; add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("40485a"); env.environment.ambient_light_color = Color("8090b0"); env.environment.ambient_light_energy = 0.6
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; add_child(env)
	var items := [
		[MeshKit.sphere(0.2), MatKit.plastic("d04040")],
		[MeshKit.lathe([Vector2(0, -0.2), Vector2(0.2, -0.2), Vector2(0.22, 0.1), Vector2(0.15, 0.2), Vector2(0, 0.22)]), MatKit.steel()],
		[MeshKit.capsule(0.08, 0.25), MatKit.leather()],
		[MeshKit.torus(0.16, 0.04, PI * 1.5), MatKit.brass()],
		[MeshKit.rbox(0.3, 0.2, 0.25, 0.04), MatKit.plastic("40a060")],
		[MeshKit.extrude(PackedVector2Array([Vector2(-0.15, 0.1), Vector2(0.15, 0.1), Vector2(0, -0.25)]), 0.04), MatKit.plastic("e0e0e0")],
		[MeshKit.cylinder(0.1, 0.15, 0.3), MatKit.dsteel()],
		[MeshKit.hemi(0.18), MatKit.plastic("4070d0")],
	]
	for i in items.size():
		var mi := MeshInstance3D.new(); mi.mesh = items[i][0]; mi.material_override = items[i][1]
		mi.position = Vector3((i % 4) * 0.6 - 0.9, 0.0 if i < 4 else -0.0, -0.6 if i >= 4 else 0.4)
		add_child(mi)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); fl.mesh = pm; fl.position.y = -0.3
	fl.material_override = MatKit.m(Color("807870"), {"outline": false}); add_child(fl)
