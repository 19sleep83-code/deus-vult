extends SceneTree
## Smoke test of the figures: build every kind, run every anim over its timeline with flash / tints,
## print blade tips. godot --headless -s tools/test_chars.gd
const ANIMS := ["idle", "walk", "windup", "attack", "hurt", "block", "charge", "spin", "aim", "shoot", "slam_windup", "slam",
	"stuck", "roar", "raise", "lying", "kneel", "dead", "hold", "stun"]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for k in Chars.KINDS:
		var f := Chars.create(k)
		root.add_child(f)
		for a in ANIMS:
			for i in 12:
				var at := i * 0.08
				f.set_pose({"t": at, "anim": a, "anim_t": at, "walk_phase": at, "swing_dir": -1.0 if i % 2 else 1.0,
					"flash": 1.0 - at, "tint": ["none", "windup", "stun", "charged"][i % 4], "moving": 0.5})
		f.set_pose({"t": 0.0, "anim": "idle"})
		print("%-11s weapon=%-9s S=%.3f tip=%s" % [k, f.style.weapon, f.S, f.blade_tip().snapped(Vector3.ONE * 0.01)])
		f.queue_free()
	Chars.clear_cache()
	await process_frame
	print("ok")
	quit()
