class_name Chars
extends RefCounted
## Registry of the code-built figures: Chars.create(kind) -> Figure.
## Each kind is built once (≈100–300 ms) and kept as a template; create() returns cheap clones of it
## (shared meshes, own joints and materials). preload() builds templates up front, clear_cache() frees them.

const KINDS := ["knight", "aldric", "orc", "orc_archer", "karrok"]
## Display names (for UI / debugging).
const NAMES := {"knight": "Ser Halvard", "aldric": "Ser Aldric", "orc": "Orc", "orc_archer": "Orc archer", "karrok": "Karrok Aschenfaust"}

static var _templates := {}


static func create(kind: String) -> Figure:
	if not has_kind(kind):
		push_error("Chars.create: unknown kind '%s'" % kind)
		kind = "knight"
	if not _templates.has(kind):
		_add_template(kind)
	var f: Figure = (_templates[kind] as Figure).clone()
	f.set_facing(PI / 2)
	f.set_pose({"t": 0.0, "anim": "idle"})
	return f


## Build a fresh figure (no template cache).
static func build(kind: String) -> Figure:
	match kind:
		"orc", "orc_archer", "karrok":
			return OrcBuilder.build(kind)
		"aldric":
			return AldricBuilder.build()
	return KnightBuilder.build()


static func has_kind(kind: String) -> bool:
	return kind in KINDS


## Build the templates now (avoids a hitch the first time a kind appears).
static func preload_kinds(kinds: Array = KINDS) -> void:
	for k in kinds:
		if not _templates.has(k):
			_add_template(k)


## Templates are orphan nodes: free them when the scene tree shuts down (no leak warnings at exit).
static func _add_template(kind: String) -> void:
	_templates[kind] = build(kind)
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root and not tree.root.tree_exiting.is_connected(clear_cache):
		tree.root.tree_exiting.connect(clear_cache)


static func clear_cache() -> void:
	for k in _templates:
		if is_instance_valid(_templates[k]):
			(_templates[k] as Figure).free()
	_templates.clear()
