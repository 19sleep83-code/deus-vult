class_name Player
extends CharacterBody3D
## Ser Halvard (look-test version): walk, aim with the mouse or right stick, sword combo, hold to charge a spin,
## raise the shield.

const SPEED := 4.6
const SWING_TIME := 0.26
const SPIN_TIME := 0.42
const CHARGE_TIME := 0.55

var fig: Figure
var aim := PI / 2
var state := "normal"          # normal | swing | charging | spin | block
var t := 0.0                   # state timer
var anim := "idle"
var anim_t := 0.0
var walk_phase := 0.0
var combo := 0
var combo_queued := false
var charged := false
var now := 0.0
var demo_anim := ""            # forced pose for screenshots


func _ready() -> void:
	Controls.ensure_actions()
	fig = KnightBuilder.build()
	add_child(fig)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new(); sh.radius = 0.32; sh.height = 1.4
	cs.shape = sh; cs.position.y = 0.7
	add_child(cs)


func _physics_process(dt: float) -> void:
	now += dt
	t += dt
	_update_aim()
	_combat()
	var mv := Controls.move_vector()
	var sp := SPEED
	match state:
		"block": sp *= 0.45
		"charging": sp *= 0.6
		"swing": sp *= 0.35
		"spin": sp *= 0.3
	var target := Vector3(mv.x, 0, mv.y) * sp
	velocity.x = move_toward(velocity.x, target.x, 40.0 * dt)
	velocity.z = move_toward(velocity.z, target.z, 40.0 * dt)
	if not is_on_floor():
		velocity.y -= 20.0 * dt
	else:
		velocity.y = -0.1
	if state == "swing" and combo == 2 and t < 0.1:
		velocity += Vector3(cos(aim), 0, sin(aim)) * 5.0
	move_and_slide()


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
	var atk_held := Input.is_action_pressed("attack")
	match state:
		"normal", "block":
			if atk_pressed:
				_start_swing(0); return
			if Input.is_action_pressed("block"):
				if state != "block":
					state = "block"; t = 0.0
			elif state == "block":
				state = "normal"
		"swing":
			if atk_pressed and t > SWING_TIME * 0.35 and combo < 2:
				combo_queued = true
			if t >= SWING_TIME:
				if combo_queued and combo < 2:
					_start_swing(combo + 1)
				elif atk_held:
					state = "charging"; t = 0.0; charged = false
				else:
					state = "normal"; t = 0.0
		"charging":
			if not charged and t > 0.15 + CHARGE_TIME:
				charged = true
			if not atk_held:
				if charged:
					state = "spin"; t = 0.0
				else:
					state = "normal"; t = 0.0
		"spin":
			if t >= SPIN_TIME:
				state = "normal"; t = 0.0


func _start_swing(c: int) -> void:
	state = "swing"; combo = c; t = 0.0; combo_queued = false


func _process(dt: float) -> void:
	var hv := Vector2(velocity.x, velocity.z)
	var speed := hv.length()
	walk_phase += speed * dt
	var a := "idle"
	var progress := -1.0
	var facing := aim
	match state:
		"swing":
			a = "attack"; progress = minf(1.0, t / SWING_TIME)
		"spin":
			a = "spin"; progress = minf(1.0, t / SPIN_TIME)
		"charging":
			a = "charge"
		"block":
			a = "block"
		_:
			a = "walk" if speed > 0.4 else "idle"
	if demo_anim != "":
		a = demo_anim
	if a != anim:
		anim = a; anim_t = 0.0
	else:
		anim_t += dt
	fig.set_facing(facing)
	var p := {"t": now, "anim": anim, "anim_t": anim_t, "walk_phase": walk_phase, "swing_dir": -1.0 if combo == 1 else 1.0,
		"moving": minf(1.0, speed / 1.2)}
	if progress >= 0.0:
		p["progress"] = progress
	if demo_anim == "attack":
		p["progress"] = 0.45
	fig.set_pose(p)
