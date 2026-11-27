class_name Enemy
extends CharacterBody3D
## Orc warriors and archers (ported from the browser version; 16 px = 1 m).

const CFG := {
	"orc": {"name": "Ork-Krieger", "hp": 6, "speed": 1.6, "chase": 2.9, "sight": 6.3, "range": 1.25, "dmg": 4,
		"windup": 0.5, "active": 0.14, "recover": 0.6, "radius": 0.38, "mass": 1.0, "coins": [0, 3]},
	"orc_archer": {"name": "Ork-Späher", "hp": 4, "speed": 1.75, "chase": 2.5, "sight": 8.1, "range": 6.9, "dmg": 2,
		"windup": 0.85, "active": 0.1, "recover": 0.9, "ranged": true, "radius": 0.38, "mass": 0.8, "coins": [1, 3]},
}

signal died(enemy: Enemy)

var world: Node
var kind := "orc"
var cfg := {}
var tag := ""
var hp := 6.0
var state := "idle"     # idle wander chase windup attack recover hurt stunned dying
var t := 0.0
var face := PI / 2
var fig: Figure
var anim := "idle"
var anim_t := 0.0
var walk_phase := 0.0
var knock := Vector3.ZERO
var hit_flash := 0.0
var stun_time := 1.3
var stun_mult := 1.0
var home := Vector3.ZERO
var target := Vector3.ZERO
var wander_t := 0.0
var strafe := 0.0
var has_los := false
var los_t := 0.0
var attack_hit := false
var passive := false


func setup(w: Node, k: String, pos: Vector3, tg := "") -> void:
	world = w; kind = k; tag = tg
	cfg = CFG.get(k, CFG.orc)
	hp = cfg.hp
	position = pos
	home = pos
	wander_t = randf() * 2.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	fig = Cast.figure(kind)
	add_child(fig)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new(); sh.radius = cfg.radius; sh.height = 1.3
	cs.shape = sh; cs.position.y = 0.65
	add_child(cs)


func center() -> Vector3:
	return global_position + Vector3(0, 0.8, 0)


func _physics_process(dt: float) -> void:
	if world == null or world.paused_game():
		return
	t += dt
	hit_flash = maxf(0.0, hit_flash - dt)
	if state == "dying":
		if t > 0.45:
			queue_free()
		return
	var hero: Player = world.player
	var to := hero.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var to_hero := atan2(to.z, to.x)
	var mv := Vector3.ZERO
	var speed := 0.0
	los_t -= dt
	if los_t <= 0.0:
		los_t = 0.3
		has_los = dist < cfg.sight and world.line_of_sight(center(), hero.global_position + Vector3(0, 0.8, 0))
	var available: bool = hero.state != "dead" and not world.cutscene
	match state:
		"idle", "wander":
			wander_t -= dt
			if wander_t <= 0.0:
				if state == "idle" and not passive:
					state = "wander"
					target = home + Vector3(randf_range(-2, 2), 0, randf_range(-1.5, 1.5))
					wander_t = 1.5 + randf() * 2.0
				else:
					state = "idle"; wander_t = 1.0 + randf() * 2.0
			if state == "wander":
				var d := target - global_position; d.y = 0
				if d.length() > 0.2:
					mv = d.normalized(); speed = cfg.speed * 0.6; face = atan2(d.z, d.x)
			if available and not passive and (has_los or dist < 2.3):
				state = "chase"; t = 0.0
				if randf() < 0.5:
					Cast.sfx_at("orc_grunt", global_position)
		"chase":
			if not available:
				state = "idle"
			else:
				face = to_hero
				if cfg.get("ranged", false):
					var ideal := 4.4
					if dist < ideal - 0.9:
						mv = -to.normalized()
					elif dist > ideal + 1.6 or not has_los:
						mv = to.normalized()
					else:
						strafe += dt
						var sg := 1.0 if sin(strafe * 1.3) > 0.0 else -1.0
						mv = Vector3(-to.z, 0, to.x).normalized() * sg * 0.6
					speed = cfg.chase
					if t > 1.2 and has_los and dist < cfg.range:
						state = "windup"; t = 0.0
				else:
					if dist > cfg.range - 0.25:
						mv = to.normalized(); speed = cfg.chase
					if dist < cfg.range and t > 0.25:
						state = "windup"; t = 0.0
		"windup":
			if cfg.get("ranged", false) or t < cfg.windup * 0.5:
				face = to_hero
			if t >= cfg.windup:
				state = "attack"; t = 0.0; attack_hit = false
				if cfg.get("ranged", false):
					world.spawn_arrow(center() + Vector3(cos(face), 0, sin(face)) * 0.5, face, 9.4, cfg.dmg, self)
					Cast.sfx_at("arrow_shoot", global_position)
				else:
					Cast.sfx_at("swing2", global_position, -3.0)
		"attack":
			if not cfg.get("ranged", false) and not attack_hit and t <= cfg.active:
				var hd := (hero.global_position - global_position)
				hd.y = 0
				if hd.length() < cfg.range + 0.4 and absf(angle_difference(atan2(hd.z, hd.x), face)) < 1.1:
					attack_hit = true
					var res: String = hero.receive_hit(center(), cfg.dmg, {})
					if res == "parried":
						stun(1.3)
					elif res == "blocked":
						state = "recover"; t = -0.15
			if state == "attack" and t >= cfg.active + 0.12:
				state = "recover"; t = 0.0
		"recover":
			if t >= cfg.recover:
				state = "chase"; t = 0.0
		"hurt":
			if t > 0.28:
				state = "chase"; t = 0.0
		"stunned":
			if t > stun_time:
				state = "chase"; t = 0.0; stun_mult = 1.0
	# movement + separation from other enemies
	knock *= pow(0.002, dt)
	var v := mv * speed + knock
	for o in world.enemies:
		if o == self or not is_instance_valid(o) or o.state == "dying":
			continue
		var d: Vector3 = global_position - o.global_position
		d.y = 0
		var min_d: float = cfg.radius + o.cfg.radius
		if d.length() > 0.001 and d.length() < min_d:
			v += d.normalized() * (min_d - d.length()) * 4.0 * 16.0 / 16.0
	velocity = Vector3(v.x, velocity.y - 20.0 * dt if not is_on_floor() else -0.1, v.z)
	move_and_slide()


func _process(dt: float) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	walk_phase += hv * dt
	var a := "idle"
	var progress := -1.0
	match state:
		"windup": a = "aim" if cfg.get("ranged", false) else "windup"
		"attack":
			a = "shoot" if cfg.get("ranged", false) else "attack"
			progress = minf(1.0, t / (cfg.active + 0.12))
		"hurt": a = "hurt"
		"stunned": a = "stun"
		"dying": a = "hurt"
		_: a = "walk" if hv > 0.3 else "idle"
	if a != anim:
		anim = a; anim_t = 0.0
	else:
		anim_t += dt
	fig.set_facing(face)
	var p := {"t": Time.get_ticks_msec() / 1000.0, "anim": anim, "anim_t": anim_t, "walk_phase": walk_phase,
		"flash": 1.0 if hit_flash > 0.0 or state == "dying" else 0.0,
		"tint": "windup" if state == "windup" else ("stun" if state == "stunned" else "none")}
	if progress >= 0.0:
		p["progress"] = progress
	fig.set_pose(p)
	if state == "dying":
		fig.scale = Vector3.ONE * maxf(0.01, 1.0 - t * 2.2)


## Returns true when the hit landed.
func hurt(dmg: float, from: Vector3, knock_power: float) -> bool:
	if state == "dying":
		return false
	var d := dmg * stun_mult
	hp -= d
	hit_flash = 0.12
	var dir := global_position - from
	dir.y = 0
	knock = dir.normalized() * knock_power / cfg.mass
	var strong := d >= 4.0
	Controls.rumble(0.35 if strong else 0.12, 0.4, 0.09 if strong else 0.05)
	world.hit_burst(center() - dir.normalized() * 0.25, "flesh", strong)
	if hp <= 0.0:
		kill()
		return true
	Cast.sfx_at("enemy_hurt", global_position)
	if state != "stunned":
		state = "hurt"; t = 0.0
	passive = false
	return true


func stun(sec := 1.3) -> void:
	if state == "dying":
		return
	state = "stunned"; t = 0.0; stun_mult = 2.0; stun_time = sec


func kill() -> void:
	state = "dying"; t = 0.0
	collision_layer = 0
	Cast.sfx_at("enemy_die", global_position)
	world.on_enemy_killed(self)
	died.emit(self)
