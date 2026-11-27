class_name World
extends Node3D
## Gameplay controller: loads a level, owns the player, camera, HUD, enemies and runs story scripts.

signal tag_cleared(tag: String)
signal enemy_killed(enemy: Enemy)

const HUD_SCENE := "res://scenes/ui/hud.tscn"
static var force_stub_hud := false   # automated tests: dialogs continue by themselves

var level: Node3D
var player: Player
var rig: CameraRig
var hud: Node
var env: WorldEnvironment
var moon: DirectionalLight3D
var enemies: Array = []
var cutscene := false
var dialog_open := false
var menu_open := false
var script_running := false
var _blockers := {}          # name -> StaticBody3D (script-controlled obstacles)
var _fired := {}
var _pan_saved := false


func _ready() -> void:
	Controls.ensure_actions()
	_environment()
	if ResourceLoader.exists(HUD_SCENE) and not force_stub_hud:
		hud = load(HUD_SCENE).instantiate()
	else:
		hud = HudStub.new()
	add_child(hud)
	player = Player.new()
	player.name = "Player"
	player.world = self
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)


func paused_game() -> bool:
	return menu_open


func input_locked() -> bool:
	return cutscene or dialog_open or menu_open


# ================================================================ levels
func load_level(map_id: String, spawn := "start") -> void:
	if level:
		level.queue_free()
		for e in enemies:
			if is_instance_valid(e):
				e.queue_free()
		enemies.clear()
		_blockers.clear()
	level = load("res://scenes/levels/%s.tscn" % map_id).instantiate()
	add_child(level)
	GameState.s.map = map_id
	GameState.s.place = level.map_name
	level.build_runtime(self)
	var sp: Node3D = level.spawn_point(spawn)
	player.global_position = sp.global_position + Vector3(0, 0.05, 0)
	player.aim = deg_to_rad(sp.face_deg) if "face_deg" in sp else PI / 2
	rig.focus = player.global_position
	refresh_hud()
	Cast.music(level.music)
	Cast.ambient(level.ambient)
	if map_id == "prologue":
		Story.resume_prologue(self)


func _process(dt: float) -> void:
	if not menu_open and not cutscene:
		GameState.s.playtime = float(GameState.s.get("playtime", 0.0)) + dt
	# walls between the camera and the hero become see-through
	if CastleTiles.wall_mat:
		CastleTiles.wall_mat.set_shader_parameter("see_pos", player.global_position)
	if level and not input_locked():
		_check_triggers()
		if Input.is_action_just_pressed("use"):
			_try_interact()


func _check_triggers() -> void:
	for t in level.triggers:
		var m: EntityMarker = t
		var key := "trig:" + m.id
		if GameState.flag(key):
			continue
		var p := player.global_position - m.global_position
		if absf(p.x) <= m.size.x / 2.0 and absf(p.z) <= m.size.y / 2.0:
			GameState.set_flag(key)
			run_script(m.script_id)
			return


func _try_interact() -> void:
	for n in level.npcs:
		if is_instance_valid(n) and n.talk != "" and n.global_position.distance_to(player.global_position) < 1.6:
			run_script(n.talk)
			return


func run_script(id: String) -> void:
	if id == "" or not Story.has(id):
		return
	script_running = true
	await Story.run(id, self)
	script_running = false
	autosave()


func autosave() -> void:
	if not cutscene and player.state != "dead":
		SaveSystem.save()


# ================================================================ script API
func say(speaker: String, name_text: String, text: String) -> void:
	dialog_open = true
	player.release_inputs()
	await hud.say(Cast.portrait(speaker), name_text, text)
	dialog_open = false


func wait(ms: float) -> void:
	await get_tree().create_timer(ms / 1000.0).timeout


func set_cutscene(on: bool) -> void:
	cutscene = on
	if on:
		player.release_inputs()


func tile(x: float, y: float) -> Vector3:
	return Vector3(x + 0.5, 0.0, y + 0.5)


func add_enemy(kind: String, tx: float, ty: float, tag := "") -> Enemy:
	var e := Enemy.new()
	e.setup(self, kind, tile(tx, ty) + Vector3(0, 0.05, 0), tag)
	add_child(e)
	enemies.append(e)
	return e


func on_enemy_killed(e: Enemy) -> void:
	enemies.erase(e)
	enemy_killed.emit(e)
	if randf() < 0.35:
		spawn_pickup("coin" if randf() < 0.6 else "heart", e.global_position)
	if e.tag != "":
		for o in enemies:
			if is_instance_valid(o) and o.tag == e.tag:
				return
		GameState.set_flag("killedtag:" + e.tag)
		tag_cleared.emit(e.tag)


func wait_tag_cleared(tag: String) -> void:
	while true:
		var t: String = await tag_cleared
		if t == tag:
			return


func npc(id: String) -> Props.Npc:
	for n in level.npcs:
		if is_instance_valid(n) and n.id == id:
			return n
	return null


func add_npc(id: String, who: String, tx: float, ty: float, face := -PI / 2) -> Props.Npc:
	var n := Props.Npc.new()
	n.world = self; n.id = id; n.who = who; n.face = face
	n.position = tile(tx, ty)
	level.add_child(n)
	level.npcs.append(n)
	return n


func add_fire(tx: float, ty: float, big := false, block := true) -> Node3D:
	var f := Fx.fire(level, tile(tx, ty), 1.3 if big else 0.9)
	if block:
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.55; sh.height = 2.0
		cs.shape = sh; cs.position.y = 1.0; b.add_child(cs); f.add_child(b)
	return f


## Invisible wall controlled by scripts (e.g. the closed postern).
func set_blocker(name_: String, pos: Vector3, size: Vector3, on: bool) -> void:
	if on and not _blockers.has(name_):
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size
		cs.shape = sh; b.add_child(cs); b.position = pos + Vector3(0, size.y / 2.0, 0)
		add_child(b)
		_blockers[name_] = b
	elif not on and _blockers.has(name_):
		_blockers[name_].queue_free()
		_blockers.erase(name_)


func pan_to(pos: Vector3, ms: float) -> void:
	rig.target = null
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(rig, "focus", pos, ms / 1000.0)
	await tw.finished


func pan_back(ms: float) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(rig, "focus", player.global_position, ms / 1000.0)
	await tw.finished
	rig.target = player


func shake(strength: float, ms: float) -> void:
	rig.shake(strength, ms / 1000.0)


func show_hint(text: String, sec := 8.0) -> void:
	hud.show_hint(text, sec)


func refresh_hud() -> void:
	if hud.has_method("set_hearts"):
		hud.set_hearts(int(GameState.s.hp), int(GameState.s.max_hp))
		hud.set_coins(int(GameState.s.coins))
		hud.set_keys(int(GameState.s.keys))


# ================================================================ combat helpers
func spawn_arrow(from: Vector3, ang: float, speed: float, dmg: int, owner_enemy: Node) -> void:
	var a := Props.Arrow.new()
	a.world = self; a.dmg = dmg; a.owner_enemy = owner_enemy
	a.vel = Vector3(cos(ang), 0, sin(ang)) * speed
	add_child(a)
	a.global_position = from


func spawn_pickup(kind: String, pos: Vector3) -> void:
	var p := Props.Pickup.new()
	p.world = self; p.kind = kind
	add_child(p)
	p.global_position = Vector3(pos.x, 0.0, pos.z)


## Strike everything in an arc in front of the hero.
func hero_strike(aim: float, half: float, reach: float, dmg: float, knock: float, hit_set: Dictionary) -> void:
	var c := player.global_position
	for e in enemies:
		if not is_instance_valid(e) or e.state == "dying" or hit_set.has(e):
			continue
		var d: Vector3 = e.global_position - c
		d.y = 0
		var dist: float = d.length() - e.cfg.radius
		if dist < reach and (dist < 0.4 or absf(angle_difference(atan2(d.z, d.x), aim)) < half):
			hit_set[e] = true
			if e.hurt(dmg, c, knock):
				hitstop(0.045)
				shake(0.06, 0.08)
	for p in level.pots:
		if not is_instance_valid(p) or hit_set.has(p):
			continue
		var d: Vector3 = p.global_position - c
		d.y = 0
		if d.length() < reach + 0.3 and (d.length() < 0.5 or absf(angle_difference(atan2(d.z, d.x), aim)) < half):
			hit_set[p] = true
			p.smash()


func hitstop(sec: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(sec, true, false, true).timeout
	Engine.time_scale = 1.0


## Small burst of particles (sparks for metal, blood-dark for flesh, splinters for wood/clay).
func hit_burst(pos: Vector3, mat: String, strong := false) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 18 if strong else 10
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0; p.initial_velocity_max = 4.5 if strong else 3.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.0
	var q := QuadMesh.new(); q.size = Vector2(0.06, 0.06)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = WorldTex.get_tex("spark")
	match mat:
		"metal":
			p.color = Color(3.0, 2.4, 1.2)
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		"flesh":
			p.color = Color(0.45, 0.05, 0.05)
		"clay":
			p.color = Color(0.6, 0.35, 0.2)
			q.size = Vector2(0.1, 0.1)
		_:
			p.color = Color(0.5, 0.35, 0.2)
	p.material_override = m
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func solid_at(pos: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = pos
	q.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()


func line_of_sight(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func on_hero_died() -> void:
	cutscene = true
	Cast.music("", 0.5)
	await wait(1600)
	Cast.jingle("game_over")
	if hud.has_method("card"):
		await hud.card(PackedStringArray([tr("GAME_OVER_1"), "", tr("GAME_OVER_2")]))
	# back to the last save
	SaveSystem.load_slot(GameState.slot)
	GameState.s.hp = GameState.s.max_hp
	cutscene = false
	player.revive()
	load_level(GameState.s.map, GameState.s.spawn)


# ================================================================ environment
func _environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("070a14"); sm.sky_horizon_color = Color("3a1c12")
	sm.ground_bottom_color = Color("050507"); sm.ground_horizon_color = Color("2a140c")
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
	e.ssao_enabled = true; e.ssao_radius = 1.2; e.ssao_intensity = 2.2
	e.ssil_enabled = true; e.ssil_intensity = 1.2
	e.glow_enabled = true; e.glow_intensity = 0.9; e.glow_bloom = 0.08; e.glow_hdr_threshold = 1.4
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.fog_enabled = true; e.fog_light_color = Color("1a1f30"); e.fog_density = 0.006; e.fog_sky_affect = 0.3
	e.volumetric_fog_enabled = true; e.volumetric_fog_density = 0.018
	e.volumetric_fog_albedo = Color("bfb3a6"); e.volumetric_fog_anisotropy = 0.35; e.volumetric_fog_length = 40.0
	e.adjustment_enabled = true; e.adjustment_saturation = 1.12; e.adjustment_contrast = 1.06
	env.environment = e
	add_child(env)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("9fb4e6"); moon.light_energy = 1.0
	moon.rotation_degrees = Vector3(-52, 150, 0)
	moon.shadow_enabled = true; moon.shadow_blur = 1.5
	moon.light_volumetric_fog_energy = 0.4
	moon.directional_shadow_max_distance = 40.0
	add_child(moon)


## Graphics quality preset: "low", "medium", "high", "ultra".
func apply_quality(q: String) -> void:
	var e := env.environment
	var hi := q == "high" or q == "ultra"
	e.ssao_enabled = q != "low"
	e.ssil_enabled = hi
	e.volumetric_fog_enabled = hi
	e.glow_enabled = q != "low"
	moon.shadow_enabled = true
	get_viewport().msaa_3d = Viewport.MSAA_4X if q == "ultra" else (Viewport.MSAA_2X if hi else Viewport.MSAA_DISABLED)
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q != "ultra" else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(4096 if hi else 2048, true)
	rig.set_dof(q != "low")
