extends Node3D
## Look test: Halvard in the burning chapel courtyard of Hohenwacht at night.

var player: Player
var rig: CameraRig


func _ready() -> void:
	_environment()
	add_child(Courtyard.new())
	player = Player.new()
	player.name = "Player"
	player.position = Vector3(0.5, 0.05, -2.0)
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)


func _environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("070a14")
	sm.sky_horizon_color = Color("3a1c12")
	sm.ground_bottom_color = Color("050507")
	sm.ground_horizon_color = Color("2a140c")
	sm.sky_energy_multiplier = 0.6
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("56628a")
	e.ambient_light_energy = 0.85
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.15
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.2
	e.ssil_enabled = true
	e.ssil_intensity = 1.2
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 1.4
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.fog_enabled = true
	e.fog_light_color = Color("1a1f30")
	e.fog_density = 0.006
	e.fog_sky_affect = 0.3
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.018
	e.volumetric_fog_albedo = Color("bfb3a6")
	e.volumetric_fog_anisotropy = 0.35
	e.volumetric_fog_length = 40.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.06
	we.environment = e
	add_child(we)
	# cold moonlight from behind the north wall (shadows fall towards the camera)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("9fb4e6")
	moon.light_energy = 1.0
	moon.rotation_degrees = Vector3(-52, 150, 0)
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.light_volumetric_fog_energy = 0.4
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)


## Screenshot presets (tools/shot.gd).
func shot_setup(i: int) -> void:
	player.set_meta("demo", true)
	match i:
		0:
			player.demo_anim = ""
			player.position = Vector3(-1.2, 0.05, -4.3); player.aim = PI * 0.6
			rig.focus = player.position + Vector3(0, 0, -0.8)
		1:
			player.demo_anim = "block"; player.aim = PI * 0.35
			player.position = Vector3(3.0, 0.05, -1.5)
		2:
			player.demo_anim = "attack"; player.aim = PI * 0.1
			rig.distance = 8.0; rig.pitch_deg = 50.0


## Scripted demo run (for recording a video: godot --write-movie demo.avi --fixed-fps 30 -- --demo).
func _enter_tree() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		_demo.call_deferred()


func _hold(action: String, sec: float, strength := 1.0) -> void:
	Input.action_press(action, strength)
	await get_tree().create_timer(sec).timeout
	Input.action_release(action)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _demo() -> void:
	Controls.using_pad = true
	await _wait(0.1)
	player.position = Vector3(-2.5, 0.05, -1.0)
	player.aim = PI / 2
	rig.focus = player.position
	await _wait(1.2)
	# walk towards the burning cart
	Input.action_press("move_right"); Input.action_press("move_down", 0.25)
	await _wait(1.8)
	Input.action_release("move_right"); Input.action_release("move_down")
	await _wait(0.3)
	# three-hit combo towards the cart
	Input.action_press("aim_right")
	for i in 3:
		await _hold("attack", 0.08)
		await _wait(0.16)
	await _wait(0.5)
	# hit, hold to charge, release for the spin attack
	Input.action_press("attack")
	await _wait(1.1)
	Input.action_release("attack")
	await _wait(0.8)
	Input.action_release("aim_right")
	# raise the shield and back off
	Input.action_press("aim_down")
	Input.action_press("block")
	await _wait(0.5)
	Input.action_press("move_left", 0.8)
	await _wait(1.4)
	Input.action_release("move_left")
	await _wait(0.5)
	Input.action_release("block"); Input.action_release("aim_down")
	# walk up to the burning gate, then turn to the camera
	Input.action_press("move_up"); Input.action_press("move_left", 0.3)
	await _wait(1.6)
	Input.action_release("move_up"); Input.action_release("move_left")
	await _wait(0.4)
	Input.action_press("aim_down")
	await _wait(1.6)
	Input.action_release("aim_down")
	get_tree().quit()
