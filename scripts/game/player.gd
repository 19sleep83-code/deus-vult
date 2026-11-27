class_name Player
extends CharacterBody3D
## Ser Halvard: walk, aim with the mouse or right stick, sword combo, hold to charge a spin attack,
## raise the shield (perfect timing parries). Damage, knockback and invulnerability after hits.

const SPEED := 4.6
const SWING_TIME := 0.26
const SWING_ACTIVE := Vector2(0.06, 0.16)
const SPIN_TIME := 0.42
const CHARGE_DELAY := 0.15
const CHARGE_TIME := 0.55
const PARRY_WINDOW := 0.18
const BLOCK_ARC := deg_to_rad(75.0)

var world: Node                 # World (null in the look test)
var fig: Figure
var aim := PI / 2
var state := "normal"           # normal | swing | charging | spin | block | hurt | dead
var t := 0.0
var anim := "idle"
var anim_t := 0.0
var walk_phase := 0.0
var combo := 0
var combo_queued := false
var charged := false
var now := 0.0
var invuln := 0.0
var stunned := 0.0
var block_start := -10.0
var knock := Vector3.ZERO
var hit_set := {}
var demo_anim := ""             # forced pose for screenshots
var _auto_target = null         # scripted walking
var _auto_speed := 2.0
signal arrived


func _ready() -> void:
	Controls.ensure_actions()
	collision_layer = 2
	collision_mask = 1
	fig = Cast.hero_figure()
	add_child(fig)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new(); sh.radius = 0.32; sh.height = 1.4
	cs.shape = sh; cs.position.y = 0.7
	add_child(cs)


func _locked() -> bool:
	return world != null and world.input_locked()


func _paused() -> bool:
	return world != null and world.paused_game()


func release_inputs() -> void:
	if state == "block" or state == "charging":
		state = "normal"


func revive() -> void:
	state = "normal"; t = 0.0; invuln = 1.5
	fig.visible = true


## Scripted walk (cutscenes).
func walk_to(p: Vector3, speed := 2.0) -> void:
	_auto_target = p
	_auto_speed = speed
	await arrived


func _physics_process(dt: float) -> void:
	if _paused():
		return
	now += dt
	t += dt
	invuln = maxf(0.0, invuln - dt)
	stunned = maxf(0.0, stunned - dt)
	var locked := _locked()
	var mv := Vector2.ZERO
	if _auto_target != null:
		var d: Vector3 = _auto_target - global_position
		d.y = 0
		if d.length() < 0.1:
			_auto_target = null
			arrived.emit()
		else:
			mv = Vector2(d.x, d.z).normalized() * minf(1.0, _auto_speed / SPEED)
			aim = atan2(d.z, d.x)
	elif not locked and state != "dead" and stunned <= 0.0:
		_update_aim()
		mv = Controls.move_vector()
	if not locked and state != "dead" and state != "hurt" and stunned <= 0.0:
		_combat()
	_timers()
	var sp := SPEED
	match state:
		"block": sp *= 0.45
		"charging": sp *= 0.6
		"swing": sp *= 0.35
		"spin": sp *= 0.3
		"hurt", "dead": sp = 0.0
	if _auto_target != null:
		sp = SPEED
	var target := Vector3(mv.x, 0, mv.y) * sp
	velocity.x = move_toward(velocity.x, target.x, 40.0 * dt)
	velocity.z = move_toward(velocity.z, target.z, 40.0 * dt)
	if state == "swing" and combo == 2 and t < 0.1:
		velocity += Vector3(cos(aim), 0, sin(aim)) * 4.4 * dt * 10.0
	velocity += knock
	knock *= pow(0.0005, dt)
	if knock.length() < 0.12:
		knock = Vector3.ZERO
	velocity.y = -0.1 if is_on_floor() else velocity.y - 20.0 * dt
	move_and_slide()
	velocity -= knock


func _update_aim() -> void:
	if state == "spin" or demo_anim != "" or has_meta("demo"):
		return
	if Controls.using_pad:
		var a := Controls.pad_aim()
		if a.length() > 0.0:
			aim = atan2(a.y, a.x)
		else:
			var mv := Controls.move_vector()
			if mv.length() > 0.3 and state != "block" and state != "swing":
				aim = atan2(mv.y, mv.x)
	else:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var mp := get_viewport().get_mouse_position()
			var o := cam.project_ray_origin(mp); var d := cam.project_ray_normal(mp)
			var hit = Plane(Vector3.UP, global_position.y + 0.8).intersects_ray(o, d)
			if hit != null:
				var dv: Vector3 = hit - global_position
				if Vector2(dv.x, dv.z).length() > 0.2:
					aim = atan2(dv.z, dv.x)


func _combat() -> void:
	var atk_pressed := Input.is_action_just_pressed("attack")
	match state:
		"normal", "block":
			if atk_pressed:
				_start_swing(0); return
			if Input.is_action_pressed("block"):
				if state != "block":
					state = "block"; block_start = now; t = 0.0
			elif state == "block":
				state = "normal"
		"swing":
			if atk_pressed and t > SWING_TIME * 0.35 and combo < 2:
				combo_queued = true


func _timers() -> void:
	var atk_held := Input.is_action_pressed("attack") and not _locked()
	match state:
		"swing":
			if world and t >= SWING_ACTIVE.x and t <= SWING_ACTIVE.y:
				var dmg := 3.0 if combo == 2 else 2.0
				world.hero_strike(aim, 1.15, 1.6 if combo == 2 else 1.4, dmg, 10.0 if combo == 2 else 7.5, hit_set)
			if t >= SWING_TIME:
				if combo_queued and combo < 2:
					_start_swing(combo + 1)
				elif atk_held:
					state = "charging"; t = 0.0; charged = false
				else:
					state = "normal"; t = 0.0
		"charging":
			if not charged and t > CHARGE_DELAY + CHARGE_TIME:
				charged = true
				Cast.sfx("charge_ready")
			if not atk_held:
				if charged:
					state = "spin"; t = 0.0; hit_set.clear()
					Cast.sfx("spin")
				else:
					state = "normal"; t = 0.0
		"spin":
			var p := t / SPIN_TIME
			if world and p > 0.08 and p < 0.9:
				world.hero_strike(aim, PI, 1.75, 5.0, 12.5, hit_set)
			if t >= SPIN_TIME:
				state = "normal"; t = 0.0
		"hurt":
			if t > 0.22:
				state = "normal"; t = 0.0


func _start_swing(c: int) -> void:
	state = "swing"; combo = c; t = 0.0; combo_queued = false
	hit_set.clear()
	Cast.sfx(["swing1", "swing2", "swing3"][c])


## Called by enemies and projectiles. Returns "hit", "blocked", "parried" or "ignored".
func receive_hit(src: Vector3, base_dmg: int, opts := {}) -> String:
	if state == "dead" or invuln > 0.0 or (world and world.cutscene):
		return "ignored"
	var d := src - (global_position + Vector3(0, 0.8, 0))
	var ang := atan2(d.z, d.x)
	if state == "block" and absf(angle_difference(ang, aim)) < BLOCK_ARC:
		var parry := now - block_start <= PARRY_WINDOW
		var front := global_position + Vector3(cos(aim), 0, sin(aim)) * 0.5 + Vector3(0, 0.9, 0)
		if parry and not opts.get("breaker", false):
			Cast.sfx("parry")
			Controls.rumble(0.2, 0.9, 0.11)
			if world:
				world.hit_burst(front, "metal", true)
				world.hud.flash(Color("fff6c8"), 0.4, 110)
				world.hitstop(0.07)
				world.shake(0.08, 0.08)
			return "parried"
		Cast.sfx("block")
		Controls.rumble(0.6 if opts.get("heavy", false) else 0.25, 0.3, 0.12)
		knock = -Vector3(cos(ang), 0, sin(ang)) * (6.0 if opts.get("heavy", false) else 3.0)
		if world:
			world.hit_burst(front, "metal", opts.get("heavy", false))
		return "blocked"
	take_damage(base_dmg, ang)
	return "hit"


func take_damage(base_dmg: int, from_angle: float) -> void:
	var dmg := GameState.damage_taken(base_dmg)
	GameState.s.hp = maxi(0, int(GameState.s.hp) - dmg)
	Cast.sfx("player_hurt")
	Controls.rumble(0.8, 0.5, 0.22)
	invuln = 1.0
	knock = -Vector3(cos(from_angle), 0, sin(from_angle)) * 9.0
	state = "hurt"; t = 0.0
	if world:
		world.shake(0.12, 0.14)
		world.hud.flash(Color("96181e"), 0.35, 160)
		world.hit_burst(global_position + Vector3(0, 0.9, 0), "flesh", false)
		world.hitstop(0.05)
		world.refresh_hud()
	if int(GameState.s.hp) <= 0:
		state = "dead"; t = 0.0
		Cast.sfx("player_die")
		if world:
			world.on_hero_died()


func _process(dt: float) -> void:
	var hv := Vector2(velocity.x, velocity.z)
	var speed := hv.length()
	walk_phase += speed * dt
	var a := "idle"
	var progress := -1.0
	match state:
		"swing":
			a = "attack"; progress = minf(1.0, t / SWING_TIME)
		"spin":
			a = "spin"; progress = minf(1.0, t / SPIN_TIME)
		"charging":
			a = "charge"
		"block":
			a = "block"
		"hurt":
			a = "hurt"
		"dead":
			a = "kneel" if t < 0.6 else "dead"
		_:
			a = "walk" if speed > 0.4 else "idle"
	if demo_anim != "":
		a = demo_anim
	if a != anim:
		anim = a; anim_t = 0.0
	else:
		anim_t += dt
	fig.set_facing(aim)
	var p := {"t": now, "anim": anim, "anim_t": anim_t, "walk_phase": walk_phase, "swing_dir": -1.0 if combo == 1 else 1.0,
		"moving": minf(1.0, speed / 1.2), "tint": "charged" if state == "charging" and charged else "none",
		"flash": maxf(0.0, 1.0 - t * 5.0) if state == "hurt" else 0.0}
	if progress >= 0.0:
		p["progress"] = progress
	if demo_anim == "attack":
		p["progress"] = 0.45
	fig.set_pose(p)
	fig.visible = not (invuln > 0.0 and state != "dead" and int(invuln * 14.0) % 2 == 0)
