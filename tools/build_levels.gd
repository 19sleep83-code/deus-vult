extends SceneTree
## Builds the tile library and the level scenes from the original map layouts.
## godot --headless -s tools/build_levels.gd
## After this, the levels are normal scenes: edit them in the Godot editor (GridMap painting, move markers).

var W := 0
var H := 0
var g: PackedStringArray


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/tiles"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/levels"))
	var lib := CastleTiles.build_library()
	ResourceSaver.save(lib, CastleTiles.PATH)
	print("saved ", CastleTiles.PATH)
	_prologue()
	quit()


# ------------------------------------------------------------------ tiny grid DSL (as in the browser version)
func grid(w: int, h: int, fill: String) -> void:
	W = w; H = h
	g = PackedStringArray()
	for i in w * h:
		g.append(fill)


func gget(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= W or y >= H:
		return "OOB"
	return g[y * W + x]


func gset(x: int, y: int, c: String) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		g[y * W + x] = c


func rect(x: int, y: int, w: int, h: int, c: String) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			gset(xx, yy, c)


func blob(cx: float, cy: float, rx: float, ry: float, c: String, seed: int, only := "") -> void:
	var r := RandomNumberGenerator.new(); r.seed = seed
	for y in range(int(floor(cy - ry - 1)), int(cy + ry + 1) + 1):
		for x in range(int(floor(cx - rx - 1)), int(cx + rx + 1) + 1):
			var d := pow((x - cx) / rx, 2) + pow((y - cy) / ry, 2)
			if d < 1.0 - r.randf() * 0.35 and (only == "" or gget(x, y) in only):
				gset(x, y, c)


# ------------------------------------------------------------------ prologue: the burning fortress Hohenwacht
func _prologue() -> void:
	grid(40, 30, "c")
	rect(0, 0, 40, 2, "#"); rect(0, 28, 40, 2, "#"); rect(0, 0, 2, 30, "#"); rect(38, 0, 2, 30, "#")
	for x in [6, 14, 25, 33]: gset(x, 1, "W")
	for x in [17, 22]: gset(x, 1, "B")
	rect(19, 2, 2, 8, "K")
	rect(2, 10, 36, 2, "#"); rect(19, 10, 2, 2, "c")
	gset(9, 11, "W"); gset(30, 11, "W"); gset(17, 11, "B"); gset(22, 11, "B")
	rect(2, 12, 36, 16, "c")
	rect(4, 14, 9, 3, "T"); gset(6, 16, "V"); gset(10, 16, "V")
	rect(27, 14, 9, 3, "T"); gset(29, 16, "V"); gset(33, 16, "V")
	blob(7, 6, 3, 2, "*", 3, "c"); blob(32, 7, 3, 2, "*", 4, "c"); blob(9, 20, 4, 2, "*", 5, "c"); blob(30, 22, 4, 2, "*", 6, "c")
	blob(20, 25, 5, 2, "*", 7, "c")
	for e in [[4, 3, "x"], [5, 3, "u"], [34, 3, "u"], [35, 3, "x"], [11, 4, "e"], [28, 4, "e"], [4, 8, "z"], [35, 8, "z"],
			[3, 18, "h"], [4, 19, "h"], [14, 18, "x"], [24, 18, "u"], [25, 18, "x"], [36, 19, "u"], [3, 25, "z"], [36, 26, "z"],
			[13, 24, "x"], [27, 25, "z"]]:
		gset(e[0], e[1], e[2])
	rect(19, 28, 2, 2, "G"); gset(18, 27, "z"); gset(21, 27, "z")
	rect(0, 22, 2, 2, "c")
	gset(0, 21, "#")

	var root := Node3D.new()
	root.name = "Prologue"
	root.set_script(load("res://scripts/world/level.gd"))
	root.set("map_id", "prologue")
	root.set("map_name", "Hohenwacht")
	root.set("music", "prologue")
	root.set("ambient", "fire")
	var gm := _gridmap(root)
	var ents := Node3D.new(); ents.name = "Entities"; root.add_child(ents); ents.owner = root
	var defs := [
		{"kind": "spawn", "id": "start", "x": 18, "y": 5, "face_deg": 0.0},
		{"kind": "npc", "id": "aldric", "who": "aldric", "x": 20, "y": 5, "face_deg": 180.0, "talk": "aldric_dead"},
		{"kind": "spawn", "id": "postern", "x": 3, "y": 22.5, "face_deg": 0.0},
	]
	for f in [[6, 6, true], [8, 7, false], [32, 6, true], [34, 8, false], [5, 17, true], [9, 17, false], [12, 17, true],
			[28, 17, false], [31, 17, true], [35, 17, false], [18, 26, true], [21, 26, true], [15, 27, false], [24, 27, false]]:
		defs.append({"kind": "fire", "x": f[0], "y": f[1], "big": f[2]})
	for t in [[16, 2], [23, 2], [8, 12], [31, 12]]:
		defs.append({"kind": "torch", "x": t[0], "y": t[1], "face_deg": 90.0})
	for p in [[3, 4, ""], [36, 4, ""], [15, 13, "heart"], [24, 13, ""], [22, 20, "coin"]]:
		defs.append({"kind": "pot", "x": p[0], "y": p[1], "drop": p[2]})
	defs.append({"kind": "trigger", "id": "pro_bailey", "x": 17, "y": 12, "w": 6, "h": 2, "script_id": "prologue_bailey"})
	defs.append({"kind": "trigger", "id": "pro_karrok", "x": 2, "y": 19, "w": 36, "h": 2, "script_id": "prologue_karrok"})
	defs.append({"kind": "trigger", "id": "pro_postern", "x": 1, "y": 22, "w": 2, "h": 2, "script_id": "prologue_escape"})
	for d in defs:
		var m := EntityMarker.new()
		m.kind = d.kind
		m.name = "%s_%s" % [d.kind, d.get("id", str(ents.get_child_count()))]
		var w: float = d.get("w", 1.0); var h: float = d.get("h", 1.0)
		var px: float = d.x; var py: float = d.y
		if d.kind == "trigger" or d.kind == "warp":
			m.position = Vector3(px + w / 2.0, 0, py + h / 2.0)
			m.size = Vector2(w, h)
		elif d.kind == "torch":
			m.position = Vector3(px + 0.5, 1.9, py + 0.08)   # on the wall face north of the tile
		else:
			m.position = Vector3(px + 0.5, 0, py + 0.5)
		for k in ["id", "who", "talk", "tag", "big", "drop", "face_deg", "script_id"]:
			if d.has(k):
				m.set(k, d[k])
		ents.add_child(m)
		m.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://scenes/levels/prologue.tscn")
	print("saved prologue ", gm.get_used_cells().size(), " cells")


func _gridmap(root: Node3D) -> GridMap:
	var gm := GridMap.new()
	gm.name = "Tiles"
	gm.mesh_library = load(CastleTiles.PATH)
	gm.cell_size = Vector3(1, 1, 1)
	gm.cell_center_y = false
	root.add_child(gm)
	gm.owner = root
	var rng := RandomNumberGenerator.new(); rng.seed = 99
	for y in H:
		for x in W:
			var c := gget(x, y)
			var item := -1
			var face := -99.0
			match c:
				"c": item = CastleTiles.FLOOR
				"*": item = CastleTiles.SCORCH
				"K": item = CastleTiles.CARPET
				"G": item = CastleTiles.GATE
				"x": item = CastleTiles.CRATE
				"u": item = CastleTiles.BARREL
				"h": item = CastleTiles.HAY
				"e": item = CastleTiles.BENCH
				"z": item = CastleTiles.RUBBLE
				"#":
					var ring := x == 0 or y == 0 or x == W - 1 or y == H - 1
					item = CastleTiles.WALL_MERLON if ring and (x + y) % 2 == 0 else CastleTiles.WALL
					if not ring and rng.randf() < 0.1 and _open_dir(x, y) > -50.0:
						item = CastleTiles.WALL_BROKEN
				"W":
					item = CastleTiles.WALL_WINDOW; face = _open_dir(x, y)
				"B":
					item = CastleTiles.WALL_BANNER; face = _open_dir(x, y)
				"T": item = CastleTiles.TIMBER
				"V":
					item = CastleTiles.TIMBER_WINDOW; face = _open_dir(x, y)
			if item < 0:
				continue
			var rot := 0.0
			if face > -50.0:
				rot = face
			elif item in [CastleTiles.CRATE, CastleTiles.BARREL, CastleTiles.HAY, CastleTiles.BENCH, CastleTiles.RUBBLE, CastleTiles.GATE]:
				rot = rng.randi_range(0, 3) * PI / 2
			gm.set_cell_item(Vector3i(x, 0, y), item, gm.get_orthogonal_index_from_basis(Basis(Vector3.UP, rot)))
	return gm


## Direction (rotation about Y) a wall decoration must face: towards the neighbouring open floor.
func _open_dir(x: int, y: int) -> float:
	var open := "c*KxuhezG"
	if gget(x, y + 1) in open: return 0.0          # south
	if gget(x + 1, y) in open: return PI / 2       # east
	if gget(x - 1, y) in open: return -PI / 2      # west
	if gget(x, y - 1) in open: return PI           # north
	return -99.0
