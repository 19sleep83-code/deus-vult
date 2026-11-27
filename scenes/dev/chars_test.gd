extends Node3D
## All prologue figures side by side in several poses, plus the dialogue portraits (look checks).
## Screenshots: tools/godot.sh --resolution 1600x900 -s tools/shot.gd -- res://scenes/dev/chars_test.tscn res://screenshots/chars 40 10 12
## Each shot index selects a row of poses (see SHOTS); the last one shows the portraits.

const KINDS := ["knight", "aldric", "orc", "orc_archer", "karrok"]
const GAME_CAM := [Vector3(0, 7.0, 7.6), Vector3(0, 0.6, 0)]
const LOW_CAM := [Vector3(0, 3.0, 10.6), Vector3(0, 1.0, 0)]
# per shot: name, camera, facing, one pose per kind {anim, anim_t, progress, flash, tint, swing_dir, ...}
const SHOTS := [
	{"name": "idle (front, low camera)", "cam": LOW_CAM, "facing": PI / 2, "poses": [{}, {}, {}, {}, {}]},
	{"name": "idle (3/4, game camera)", "cam": GAME_CAM, "facing": PI / 2 - 0.7, "poses": [{}, {}, {}, {}, {}]},
	{"name": "idle (back)", "cam": LOW_CAM, "facing": -PI / 2 + 0.35, "poses": [{}, {}, {}, {}, {}]},
	{"name": "walk", "cam": LOW_CAM, "facing": 0.3, "poses": [{"anim": "walk"}, {"anim": "walk"}, {"anim": "walk"}, {"anim": "walk"}, {"anim": "walk"}]},
	{"name": "windup / aim (tint windup, knight charge: tint charged)", "cam": LOW_CAM, "facing": 0.35, "poses": [
		{"anim": "charge", "anim_t": 0.5, "tint": "charged"}, {"anim": "windup", "anim_t": 0.3}, {"anim": "windup", "anim_t": 0.3, "tint": "windup"},
		{"anim": "aim", "anim_t": 0.5}, {"anim": "windup", "anim_t": 0.3, "tint": "windup"}]},
	{"name": "attack / shoot", "cam": LOW_CAM, "facing": 0.35, "poses": [
		{"anim": "attack", "progress": 0.45}, {"anim": "attack", "progress": 0.5}, {"anim": "attack", "progress": 0.55},
		{"anim": "shoot", "anim_t": 0.02}, {"anim": "attack", "progress": 0.55}]},
	{"name": "hurt (flash) / stun (tint)", "cam": LOW_CAM, "facing": PI / 2 - 0.3, "poses": [
		{"anim": "hurt", "anim_t": 0.05, "flash": 1.0}, {"anim": "hurt", "anim_t": 0.05}, {"anim": "hurt", "anim_t": 0.05, "flash": 0.6},
		{"anim": "stun", "tint": "stun"}, {"anim": "stun", "tint": "stun"}]},
	{"name": "kneel / lying / dead / raise", "cam": GAME_CAM, "facing": PI / 2 - 0.4, "poses": [
		{"anim": "kneel", "anim_t": 1.0}, {"anim": "lying", "anim_t": 1.0}, {"anim": "dead", "anim_t": 1.0},
		{"anim": "dead", "anim_t": 1.0}, {"anim": "raise", "anim_t": 1.0}]},
	{"name": "dead (knight sinks, then falls) / roar", "cam": GAME_CAM, "facing": 0.2, "poses": [
		{"anim": "dead", "anim_t": 0.4}, {"anim": "kneel", "anim_t": 1.0}, {"anim": "roar", "anim_t": 1.0},
		{"anim": "aim", "anim_t": 0.12}, {"anim": "roar", "anim_t": 1.0}]},
	{"name": "dead (knight, fallen) / hold / block / idle / stun", "cam": GAME_CAM, "facing": PI / 2 - 0.4, "poses": [
		{"anim": "dead", "anim_t": 1.5}, {"anim": "hold", "anim_t": 1.0}, {"anim": "block", "anim_t": 1.0},
		{"anim": "idle"}, {"anim": "stun"}]},
	{"name": "close-up (3/4)", "cam": [Vector3(-1.0, 2.0, 4.2), Vector3(-1.0, 1.1, 0)], "facing": PI / 2 - 0.55, "poses": [{}, {}, {}, {}, {}], "tight": true},
	{"name": "close-up (3/4)", "cam": [Vector3(1.6, 2.3, 4.6), Vector3(1.6, 1.25, 0)], "facing": PI / 2 - 0.55, "poses": [{}, {}, {}, {}, {}], "tight": true},
	{"name": "close-up (back)", "cam": [Vector3(0.6, 2.4, 5.6), Vector3(0.6, 1.1, 0)], "facing": -PI / 2 - 0.5, "poses": [{}, {}, {}, {}, {}], "tight": true},
	{"name": "archer: aim (side)", "solo": 3, "cam": [Vector3(0.3, 1.6, 3.2), Vector3(0, 1.0, 0)], "facing": 0.0, "poses": [{}, {}, {}, {"anim": "aim", "anim_t": 0.6}, {}]},
	{"name": "archer: aim (front 3/4)", "solo": 3, "cam": [Vector3(0.3, 1.8, 3.2), Vector3(0, 1.0, 0)], "facing": PI / 2 - 0.9, "poses": [{}, {}, {}, {"anim": "aim", "anim_t": 0.6}, {}]},
	{"name": "karrok: raise", "solo": 4, "cam": [Vector3(0.0, 2.4, 5.2), Vector3(0, 1.6, 0)], "facing": PI / 2 - 0.5, "poses": [{}, {}, {}, {}, {"anim": "raise", "anim_t": 1.0}]},
	{"name": "aldric: lying (game camera)", "solo": 1, "cam": [Vector3(0.0, 4.0, 3.6), Vector3(0, 0.2, 0)], "facing": PI / 2, "poses": [{}, {"anim": "lying", "anim_t": 1.0}, {}, {}, {}]},
	{"name": "portraits", "portraits": true},
]

var figs: Array[Figure] = []
var t := 0.0
var shot := 0
var cam: Camera3D
var label: Label
var ui: CanvasLayer


func _ready() -> void:
	cam = Camera3D.new(); cam.fov = 30; add_child(cam)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 35, 0); sun.shadow_enabled = true; sun.light_energy = 1.4; add_child(sun)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color("4a5266")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("9aa6c4"); e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.ssao_enabled = true
	env.environment = e; add_child(env)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm
	fl.material_override = MatKit.m(Color("6d6760"), {"outline": false, "r": 0.9}); add_child(fl)
	var t0 := Time.get_ticks_msec()
	for k in KINDS:
		var t1 := Time.get_ticks_msec()
		var f := Chars.create(k)
		print("built %s in %d ms, S=%.3f, H=%.2f" % [k, Time.get_ticks_msec() - t1, f.S, f.height])
		add_child(f)
		figs.append(f)
	print("all built in ", Time.get_ticks_msec() - t0, " ms")
	var t2 := Time.get_ticks_msec()
	for k in KINDS:
		Chars.create(k).free()
	print("5 more (cloned from templates) in ", Time.get_ticks_msec() - t2, " ms")
	var cl := CanvasLayer.new(); add_child(cl)
	label = Label.new(); label.position = Vector2(20, 12)
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color.BLACK); label.add_theme_constant_override("outline_size", 6)
	cl.add_child(label)
	shot_setup(0)


func shot_setup(i: int) -> void:
	var a := OS.get_cmdline_user_args()
	var offset := int(a[5]) if a.size() > 5 else 0
	shot = clampi(i + offset if i < SHOTS.size() else i, 0, SHOTS.size() - 1)
	var sd: Dictionary = SHOTS[shot]
	label.text = "%d  %s" % [shot, sd.name]
	if sd.get("portraits", false):
		_show_portraits()
		return
	var c: Array = sd.cam
	cam.look_at_from_position(c[0], c[1])
	var gap := 1.5 if not sd.get("tight", false) else 1.1
	for k in figs.size():
		figs[k].position = Vector3((k - 2) * gap * (1.15 if k == 4 else 1.0) + (0.2 if k == 4 else 0.0) - (0.35 if not sd.get("tight", false) else 0.0), 0, 0)
		figs[k].visible = not sd.has("solo") or sd.solo == k
		if sd.has("solo") and sd.solo == k:
			figs[k].position = Vector3.ZERO
	_pose()


func _exit_tree() -> void:
	Chars.clear_cache()


func _process(dt: float) -> void:
	t += dt
	_pose()


func _pose() -> void:
	var sd: Dictionary = SHOTS[shot]
	if sd.get("portraits", false):
		return
	for k in figs.size():
		var f := figs[k]
		var p: Dictionary = sd.poses[k].duplicate()
		f.set_facing(sd.facing)
		var q := {"t": 0.6, "anim": "idle", "anim_t": 0.5, "walk_phase": 0.35}
		q.merge(p, true)
		f.set_pose(q)


func _show_portraits() -> void:
	for f in figs:
		f.visible = false
	ui = CanvasLayer.new(); add_child(ui)
	var bg := ColorRect.new(); bg.color = Color("1a1712"); ui.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in KINDS.size():
		var x := 70.0 + k * 360.0
		var frame := ColorRect.new(); frame.color = Color("6b5232"); frame.position = Vector2(x - 8, 252); frame.size = Vector2(336, 336); ui.add_child(frame)
		var back := ColorRect.new(); back.color = Color("2c3448"); back.position = Vector2(x, 260); back.size = Vector2(320, 320); ui.add_child(back)
		var tr := TextureRect.new()
		tr.texture = Portraits.get_portrait(KINDS[k])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(x, 260); tr.size = Vector2(320, 320)
		ui.add_child(tr)
		var l := Label.new(); l.text = Chars.NAMES[KINDS[k]]; l.position = Vector2(x, 600)
		l.add_theme_font_size_override("font_size", 22)
		ui.add_child(l)
