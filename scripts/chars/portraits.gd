class_name Portraits
extends RefCounted
## Dialogue portraits: the head and shoulders of a figure, rendered in a SubViewport (transparent background,
## warm key light, cool rim light, 3/4 front view), 512×512, cached in memory.
##
## get_portrait(kind) returns at once: the baked PNG from res://assets/portraits/<kind>.png when it exists
## (tools/bake_portraits.gd), otherwise an ImageTexture that is filled in once the render finished (1–3 frames).
## render(kind) is the awaitable renderer: `var img: Image = await Portraits.render("orc")`.

const SIZE := 512
const SUPERSAMPLE := 2
const DIR := "res://assets/portraits/"

## Per-kind framing: up = extra headroom (figure units of the head size), zoom (> 1 = closer), turn = head turn.
## pitch: camera height (direction y component, default 0.16);
## arm: [flex, abd, twist, elbow, yaw] for the right (weapon) arm, wrist: [x, y, z]; hide: joints to hide.
const FRAMING := {
	"knight": {"up": 0.0, "zoom": 1.12, "turn": 0.5},
	"aldric": {"up": -0.01, "zoom": 1.15, "turn": 0.45},
	"orc": {"up": 0.0, "zoom": 1.12, "turn": 0.5, "pitch": 0.28, "arm": [-0.4, 0.42, 0.1, 2.0, 0.0], "wrist": [-0.35, -0.75, 0.0]},
	"orc_archer": {"up": 0.0, "zoom": 1.12, "turn": 0.5, "pitch": 0.28, "hide": ["bow"]},
	"karrok": {"up": 0.1, "zoom": 0.92, "turn": 0.45, "pitch": 0.24, "arm": [-0.4, 0.45, 0.1, 2.0, 0.0], "wrist": [-0.35, -0.35, -0.2]},
}

static var _cache := {}


static func get_portrait(kind: String) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var path := DIR + kind + ".png"
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		_cache[kind] = t
		return t
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	_cache[kind] = tex
	_fill(kind, tex)
	return tex


## True once the portrait for `kind` holds real pixels (baked or rendered).
static func is_ready(kind: String) -> bool:
	return _cache.has(kind) and not (_cache[kind] as Texture2D).has_meta("pending")


static func _fill(kind: String, tex: ImageTexture) -> void:
	tex.set_meta("pending", true)
	var img: Image = await render(kind)
	if img:
		tex.update(img)
	tex.remove_meta("pending")


## Render the portrait of `kind` (needs a running SceneTree with a rendering device). Returns RGBA8 SIZE×SIZE.
static func render(kind: String) -> Image:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	await tree.process_frame   # never add to a root that is still setting up its children (e.g. from _ready)
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE) * SUPERSAMPLE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var fr: Dictionary = FRAMING.get(kind, FRAMING.knight)
	tree.root.add_child(vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d94b0")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var fig := Chars.create(kind)
	fig.seed_ = 0.0
	vp.add_child(fig)
	fig.set_facing(PI / 2 - float(fr.turn))
	fig.set_pose({"t": 0.4, "anim": "idle", "anim_t": 0.4, "walk_phase": 0.0})
	(fig.J.lean as Node3D).rotation.x = 0.0    # stand upright for the portrait
	if fr.has("arm"):   # weapon resting on the shoulder instead of in front of the face
		var a: Array = fr.arm
		fig.arm(0, a[0], a[1], a[2], a[3], a[4])
	if fr.has("wrist"):
		var w: Array = fr.wrist
		fig.wrist(0, w[0], w[1], w[2])
	for j in fr.get("hide", []):
		if fig.J.has(j):
			(fig.J[j] as Node3D).visible = false
	if fig.J.has("jaw"):
		(fig.J.jaw as Node3D).rotation.x = 0.04

	# frame the face: a point a bit above the neck joint, sized by the figure scale
	var head: Node3D = fig.J.head
	var s := fig.S
	var face := head.global_transform * Vector3(0, 0.1 + float(fr.up), 0.0)
	var cam := Camera3D.new()
	cam.fov = 24.0
	var dist := 0.62 * s / float(fr.zoom) / tan(deg_to_rad(cam.fov * 0.5)) * 0.5
	var dir := Vector3(0.0, float(fr.get("pitch", 0.16)), 1.0).normalized()
	vp.add_child(cam)
	cam.look_at_from_position(face + dir * dist, face, Vector3.UP)
	cam.current = true

	var key := DirectionalLight3D.new()
	key.light_color = Color("fff1dc"); key.light_energy = 1.55
	key.shadow_enabled = true
	key.shadow_bias = 0.03
	vp.add_child(key)
	key.look_at_from_position(face + Vector3(-1.6, 1.9, 2.2), face, Vector3.UP)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("9fc4ff"); rim.light_energy = 2.4
	rim.light_specular = 1.2
	vp.add_child(rim)
	rim.look_at_from_position(face + Vector3(2.2, 1.2, -2.0), face, Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("ffcf9e"); fill.light_energy = 0.35
	vp.add_child(fill)
	fill.look_at_from_position(face + Vector3(2.0, -0.4, 1.5), face, Vector3.UP)

	for i in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	img.convert(Image.FORMAT_RGBA8)
	if SUPERSAMPLE > 1:
		img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return img

