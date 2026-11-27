extends SceneTree
## Headless smoke test for scripts/audio/sound.gd:
##   tools/godot.sh --headless --import
##   tools/godot.sh --headless -s tools/audio/test_sound.gd
## Instantiates the Sound hub, triggers every sfx / music / ambient / jingle once and quits.
## Exit code 1 if any expected file fails to load.

const MUSIC := ["title", "prologue", "sad", "battle", "karrok", "overworld"]
const JINGLES := ["item_get", "secret", "game_over", "quest_done", "save", "victory"]
const AMBIENT := ["fire", "wind_night", "castle_battle_distant"]
const SFX := ["swing1", "swing2", "swing3", "charge_ready", "spin", "hit", "hit_heavy", "enemy_hurt",
	"enemy_die", "player_hurt", "block", "parry", "guard_break", "arrow_shoot", "arrow_hit", "coin", "heart",
	"pickup", "chest_open", "door_unlock", "door_shut", "door_open", "text_blip", "menu_move", "menu_select",
	"menu_back", "cut_bush", "pot_break", "torch_light", "lantern_on", "lantern_off", "troll_roar", "slam",
	"orc_grunt", "skeleton_rattle", "ghoul_moan", "low_health", "stairs", "boss_hurt", "boss_die", "player_die",
	"step", "heal", "error", "fire_whoosh", "beam_fall", "gate_crash"]

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var hub: Node = load("res://scripts/audio/sound.gd").new()
	root.add_child(hub)
	await _frames(2)
	var S: GDScript = hub.get_script()
	_check(S.hub == hub, "static hub registered")
	for b in ["Music", "SFX", "Ambient"]:
		_check(AudioServer.get_bus_index(b) >= 0, "bus " + b)

	var listener := Camera3D.new()
	root.add_child(listener)
	listener.position = Vector3(0, 12, 6)
	listener.look_at(Vector3.ZERO)

	var variants := 0
	for id in SFX:
		var paths: Array = hub._sfx_paths(id)
		_check(not paths.is_empty(), "sfx files for " + id)
		variants += paths.size()
		for p in paths:
			_check(hub._load(p) != null, "load " + p)
		var pl = S.sfx(id)
		_check(pl != null, "sfx play " + id)
		_check(S.sfx(id) == null, "rate limit " + id)  # same id within 30 ms is dropped
		await process_frame
	print("sfx ids: %d, files: %d" % [SFX.size(), variants])

	# overlap: more sounds than voices must not error
	for i in 40:
		S.sfx_at(SFX[i % SFX.size()], Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)), -6.0)
	await _frames(3)

	for id in MUSIC:
		S.music(id, 0.05)
		await _frames(3)
		_check(S.current_music() == id, "music current " + id)
		var st: AudioStream = hub._load("res://assets/audio/music/%s.ogg" % id)
		_check(st != null and st.get("loop") == true, "music loops " + id)
	for id in JINGLES:
		S.jingle(id)
		_check(hub._load("res://assets/audio/music/%s.ogg" % id) != null, "jingle " + id)
		await _frames(2)
	for id in AMBIENT:
		S.ambient(id, 0.05)
		await _frames(3)
		var st2: AudioStream = hub._load("res://assets/audio/ambient/%s.ogg" % id)
		_check(st2 != null and st2.get("loop") == true, "ambient loops " + id)
	S.music("", 0.1)
	S.ambient("", 0.1)

	# missing ids warn once and return null
	_check(S.sfx("does_not_exist") == null, "missing sfx returns null")
	await _frames(2)
	_check(S.sfx("does_not_exist") == null, "missing sfx again")
	S.music("does_not_exist")
	S.set_volume("Music", 0.5)
	_check(absf(S.get_volume("Music") - 0.5) < 0.01, "set_volume")
	S.set_volume("Music", 1.0)
	S.set_sfx_reverb(0.1)
	await _frames(30)

	# tear down cleanly so the engine reports no leaks at exit
	S.music("", 0.0)
	S.ambient("", 0.0)
	await _frames(2)
	hub.queue_free()
	listener.queue_free()
	await _frames(2)
	# the audio thread releases stopped playbacks asynchronously; give it a moment before quitting
	await create_timer(0.5).timeout
	if failures == 0:
		print("test_sound: OK")
	else:
		printerr("test_sound: %d failures" % failures)
	quit(1 if failures else 0)
