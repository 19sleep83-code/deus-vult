extends Node3D
## Halvard (uploaded model, auto-rigged) in several poses next to the code-built version.
var figs: Array = []
var t := 0.0
func _ready() -> void:
	var cam := Camera3D.new(); cam.fov = 30; add_child(cam)
	cam.look_at_from_position(Vector3(0, 5.2, 7.4), Vector3(0, 0.8, 0))
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 35, 0); sun.shadow_enabled = true; sun.light_energy = 1.4; add_child(sun)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("4a5266")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("9aa6c4"); e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.ssao_enabled = true
	env.environment = e; add_child(env)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm
	fl.material_override = MatKit.m(Color("6d6760"), {"outline": false, "r": 0.9}); add_child(fl)
	var poses := ["idle", "walk", "attack", "block", "charge"]
	var tunes := [[-0.55, 0.05, -0.2, 0.9, 0.55], [-0.8, 0.1, -0.5, 1.1, 0.4], [-0.4, 0.25, 0.3, 1.3, 0.7], [-0.9, 0.0, 0.0, 0.6, 0.3], [-0.6, -0.1, -0.9, 1.2, 0.6]]
	for i in poses.size():
		var f := TripoKnight.build()
		add_child(f)
		f.position = Vector3(-3.2 + i * 1.6, 0, 0)
		f.set_meta("anim", poses[i])
		figs.append(f)
	var old := KnightBuilder.build(); add_child(old); old.position = Vector3(4.6, 0, 0)
	old.set_meta("anim", "idle"); figs.append(old)
func shot_setup(i: int) -> void:
	for f in figs:
		f.set_meta("fac", [PI / 2, PI * 0.15, PI * 0.85][i])
func _process(dt: float) -> void:
	t += dt
	for f in figs:
		f.set_facing(f.get_meta("fac", PI / 2))
		f.set_pose({"t": t, "anim": f.get_meta("anim"), "anim_t": 0.5, "walk_phase": 0.3, "progress": 0.45})
