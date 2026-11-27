class_name Props
extends RefCounted
## Small gameplay objects: arrows, pots, pickups, NPCs.


## Arrow flying at chest height; parried arrows fly back at their archer.
class Arrow extends Node3D:
	var world: Node
	var vel := Vector3.ZERO
	var dmg := 2
	var owner_enemy: Node
	var life := 2.2
	var reflected := false

	func _ready() -> void:
		var body := MeshInstance3D.new()
		body.mesh = MeshKit.cylinder(0.018, 0.018, 0.75, 6)
		body.material_override = MatKit.m(Color("a8784a"), {"r": 0.6, "c": 0.1})
		body.rotation.z = PI / 2
		add_child(body)
		var head := MeshInstance3D.new()
		head.mesh = MeshKit.cone(0.04, 0.12, 4)
		head.material_override = MatKit.steel()
		head.rotation.z = -PI / 2
		head.position.x = 0.42
		add_child(head)
		for i in 3:
			var fl := MeshInstance3D.new()
			fl.mesh = MeshKit.rbox(0.16, 0.002, 0.06, 0.001)
			fl.material_override = MatKit.m(Color("c8282e") if i == 0 else Color("f2ece0"), {"r": 0.7, "c": 0.0, "ds": true, "outline": false})
			fl.position.x = -0.32
			fl.rotation.x = i * TAU / 3.0
			fl.position += Vector3(0, cos(i * TAU / 3.0), sin(i * TAU / 3.0)) * 0.03
			add_child(fl)

	func _physics_process(dt: float) -> void:
		if world.paused_game():
			return
		life -= dt
		var step := vel * dt
		global_position += step
		rotation.y = -atan2(vel.z, vel.x)
		if life <= 0.0 or world.solid_at(global_position):
			Cast.sfx_at("arrow_hit", global_position, -4.0)
			world.hit_burst(global_position, "wood", false)
			queue_free()
			return
		if reflected:
			for e in world.enemies:
				if is_instance_valid(e) and e.state != "dying" and e.center().distance_to(global_position) < 0.6:
					e.hurt(3.0, global_position - vel, 5.0)
					queue_free()
					return
			return
		var h: Player = world.player
		var c := h.global_position + Vector3(0, 0.8, 0)
		if Vector2(c.x - global_position.x, c.z - global_position.z).length() < 0.45:
			var res: String = h.receive_hit(c - vel, dmg, {"projectile": true})
			if res == "parried":
				reflected = true
				var tgt: Vector3 = owner_enemy.center() if is_instance_valid(owner_enemy) else global_position - vel
				vel = (tgt - global_position).normalized() * vel.length() * 1.3
				vel.y = 0.0
				life = 2.0
			elif res == "blocked" or res == "hit":
				if res == "blocked":
					Cast.sfx_at("arrow_hit", global_position, -4.0)
				queue_free()


## Breakable clay pot that may drop a heart or coins.
class Pot extends StaticBody3D:
	var world: Node
	var drop := ""

	func _ready() -> void:
		var clay := MatKit.m(Color("a0613a"), {"r": 0.75, "c": 0.15})
		var m := MeshInstance3D.new()
		m.mesh = MeshKit.lathe([Vector2(0.14, 0.0), Vector2(0.24, 0.12), Vector2(0.26, 0.26), Vector2(0.18, 0.44), Vector2(0.12, 0.5), Vector2(0.15, 0.56)], 20)
		m.material_override = clay
		add_child(m)
		var band := MeshInstance3D.new()
		band.mesh = MeshKit.torus(0.255, 0.012, TAU, 24)
		band.material_override = MatKit.m(Color("5a3020"), {"r": 0.8, "c": 0.1})
		band.rotation.x = PI / 2; band.position.y = 0.27
		add_child(band)
		var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.26; sh.height = 0.6
		cs.shape = sh; cs.position.y = 0.3; add_child(cs)

	func smash() -> void:
		Cast.sfx_at("pot_break", global_position)
		world.hit_burst(global_position + Vector3(0, 0.3, 0), "clay", true)
		if drop != "":
			world.spawn_pickup(drop, global_position)
		elif randf() < 0.3:
			world.spawn_pickup("heart" if randf() < 0.5 else "coin", global_position)
		queue_free()


## Heart or coin lying on the ground; collected by walking over it.
class Pickup extends Node3D:
	var world: Node
	var kind := "heart"
	var t := 0.0
	var mesh: MeshInstance3D

	func _ready() -> void:
		mesh = MeshInstance3D.new()
		if kind == "heart":
			mesh.mesh = MeshKit.sphere(0.16, 16, 12)
			mesh.material_override = MatKit.m(Color("d8203a"), {"r": 0.25, "c": 0.9, "e": Color("ff3050"), "ei": 0.6})
			mesh.scale = Vector3(1.0, 0.9, 0.5)
		else:
			mesh.mesh = MeshKit.cylinder(0.13, 0.13, 0.035, 20)
			mesh.material_override = MatKit.m(Color("dfe3ea"), {"r": 0.2, "m": 0.9, "c": 0.8})
			mesh.rotation.x = PI / 2
		add_child(mesh)
		var l := OmniLight3D.new()
		l.light_color = Color("ff4060") if kind == "heart" else Color("e8eeff")
		l.light_energy = 0.6; l.omni_range = 1.2; l.position.y = 0.4
		add_child(l)

	func _process(dt: float) -> void:
		t += dt
		mesh.position.y = 0.35 + sin(t * 3.0) * 0.06
		mesh.rotation.y = t * 2.0
		if world.player.global_position.distance_to(global_position) < 0.7 and t > 0.3:
			if kind == "heart":
				GameState.heal(4)
				Cast.sfx("heart")
			else:
				GameState.s.coins = int(GameState.s.coins) + 1
				Cast.sfx("coin")
			world.refresh_hud()
			queue_free()


## A character standing or lying in the world; talk to it with "use".
class Npc extends StaticBody3D:
	var world: Node
	var id := ""
	var who := ""
	var talk := ""
	var fig: Figure
	var face := PI / 2
	var anim := "idle"
	var anim_t := 0.0
	var walk_phase := 0.0
	var _walk_target = null
	var _walk_speed := 1.5
	signal arrived

	func _ready() -> void:
		fig = Cast.figure(who)
		add_child(fig)
		var cs := CollisionShape3D.new(); var sh := CapsuleShape3D.new(); sh.radius = 0.35; sh.height = 1.4
		cs.shape = sh; cs.position.y = 0.7; add_child(cs)

	func walk_to(p: Vector3, speed := 1.6) -> void:
		_walk_target = p
		_walk_speed = speed
		await arrived

	func _process(dt: float) -> void:
		var moving := false
		if _walk_target != null:
			var d: Vector3 = _walk_target - global_position
			d.y = 0
			if d.length() < 0.08:
				_walk_target = null
				arrived.emit()
			else:
				var st := minf(d.length(), _walk_speed * dt)
				global_position += d.normalized() * st
				walk_phase += st
				face = atan2(d.z, d.x)
				moving = true
		var a := anim
		if moving:
			a = "walk"
		elif GameState.flag("lying:" + id):
			a = "lying"
		anim_t = anim_t + dt if a == get_meta("last_anim", "") else 0.0
		set_meta("last_anim", a)
		fig.set_facing(face)
		fig.set_pose({"t": Time.get_ticks_msec() / 1000.0, "anim": a, "anim_t": anim_t, "walk_phase": walk_phase})
