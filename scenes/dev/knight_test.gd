extends Node3D
## Turntable of Halvard in several poses (for look checks).
var figs: Array[Figure] = []
var t := 0.0

func _ready() -> void:
	var cam := Camera3D.new(); cam.fov = 30; add_child(cam)
	cam.look_at_from_position(Vector3(0, 5.4, 6.8), Vector3(0, 0.6, 0))
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 35, 0); sun.shadow_enabled = true; sun.light_energy = 1.4; add_child(sun)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("4a5266")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("9aa6c4"); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.ssao_enabled = true
	env.environment = e; add_child(env)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm
	fl.material_override = MatKit.m(Color("6d6760"), {"outline": false, "r": 0.9}); add_child(fl)
	var poses := ["idle", "walk", "block", "attack"]
	var facings := [PI / 2, 0.0, PI * 0.25, PI]
	for i in 4:
		var f := KnightBuilder.build()
		add_child(f)
		f.position = Vector3(-2.7 + i * 1.8, 0, 0)
		f.set_meta("anim", poses[i]); f.set_meta("fac", facings[i])
		figs.append(f)

func _process(dt: float) -> void:
	t += dt
	for f in figs:
		f.set_facing(f.get_meta("fac"))
		f.set_pose({"t": t, "anim": f.get_meta("anim"), "anim_t": 0.5, "walk_phase": 0.35, "progress": 0.45})
