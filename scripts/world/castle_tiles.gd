class_name CastleTiles
extends RefCounted
## The tile set for castle levels (GridMap MeshLibrary). Each tile is 1 × 1 m; walls are 3.4 m high.
## Tiles with a "face" (window, banner, gate) are modelled facing +Z (south) and rotated by the GridMap.
## Bake: godot --headless -s tools/build_levels.gd  → assets/tiles/castle_tiles.res

const WALL_H := 3.4
const PATH := "res://assets/tiles/castle_tiles.res"

enum { FLOOR, CARPET, SCORCH, WALL, WALL_MERLON, WALL_WINDOW, WALL_BANNER, WALL_BROKEN, GATE,
	CRATE, BARREL, HAY, BENCH, RUBBLE, TIMBER, TIMBER_WINDOW, FLOOR_DARK }

const NAMES := ["Boden", "Teppich", "Verbrannt", "Mauer", "Mauer mit Zinne", "Mauer mit Fenster", "Mauer mit Banner",
	"Mauer beschädigt", "Tor (verschüttet)", "Kiste", "Fass", "Heu", "Bank", "Schutt", "Fachwerk", "Fachwerk mit Fenster",
	"Boden dunkel"]

static var ground_mat: ShaderMaterial
static var scorch_mat: ShaderMaterial
static var dark_mat: ShaderMaterial
static var wall_mat: ShaderMaterial
static var _noise: NoiseTexture2D


static func noise() -> NoiseTexture2D:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.width = 256; _noise.height = 256; _noise.seamless = true; _noise.generate_mipmaps = true
		var fn := FastNoiseLite.new(); fn.frequency = 0.012; fn.fractal_octaves = 4
		_noise.noise = fn
	return _noise


static func _materials() -> void:
	if ground_mat:
		return
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = preload("res://shaders/ground.gdshader")
	ground_mat.set_shader_parameter("albedo_tex", WorldTex.get_tex("cobble"))
	ground_mat.set_shader_parameter("normal_tex", WorldTex.get_tex("cobble_n"))
	ground_mat.set_shader_parameter("macro_noise", noise())
	scorch_mat = ground_mat.duplicate()
	scorch_mat.set_shader_parameter("scorch", 1.0)
	dark_mat = ground_mat.duplicate()
	dark_mat.set_shader_parameter("tint", Color(0.75, 0.72, 0.7))
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = preload("res://shaders/wall.gdshader")
	wall_mat.set_shader_parameter("albedo_tex", WorldTex.get_tex("brick"))
	wall_mat.set_shader_parameter("normal_tex", WorldTex.get_tex("brick_n"))
	wall_mat.set_shader_parameter("macro_noise", noise())
	wall_mat.set_shader_parameter("soot", 0.8)


## Collects mesh parts and merges them per material into one ArrayMesh.
class Builder:
	var parts := {}   # material -> Array[[mesh, Transform3D]]

	func add(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
		if not parts.has(mat):
			parts[mat] = []
		var b := Basis.from_euler(rot).scaled(scl)
		parts[mat].append([mesh, Transform3D(b, pos)])

	func box(size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO, round_r := 0.0) -> void:
		if round_r > 0.0:
			add(MeshKit.rbox(size.x, size.y, size.z, round_r), mat, pos, rot)
		else:
			var bm := BoxMesh.new(); bm.size = size
			add(bm, mat, pos, rot)

	func build() -> ArrayMesh:
		var out := ArrayMesh.new()
		for mat in parts:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for e in parts[mat]:
				var m: Mesh = e[0]
				for s in m.get_surface_count():
					st.append_from(m, s, e[1])
			st.commit(out)
			out.surface_set_material(out.get_surface_count() - 1, mat)
		return out


static func build_library() -> MeshLibrary:
	_materials()
	var lib := MeshLibrary.new()
	var wood := MatKit.m(Color.WHITE, {"r": 0.8, "c": 0.05, "map": WorldTex.get_tex("planks"), "nrm": WorldTex.get_tex("planks_n")})
	var iron := MatKit.iron()
	var stone := MatKit.m(Color("8f877c"), {"r": 0.9, "c": 0.0, "map": WorldTex.get_tex("brick"), "nrm": WorldTex.get_tex("brick_n"), "uv": Vector3(0.5, 0.5, 0.5)})
	var cloth_red := MatKit.m(Color("8e1820"), {"r": 0.95, "c": 0.0, "outline": false})
	var gold := MatKit.brass()
	var plaster := MatKit.m(Color("d9cdb4"), {"r": 0.95, "c": 0.0, "outline": false})
	var beam := MatKit.m(Color("4a2e1a"), {"r": 0.8, "c": 0.05, "map": CharTex.get_tex("wood")})
	var glow := MatKit.m(Color("ffb050"), {"e": Color("ff9a3a"), "ei": 2.2, "r": 0.5, "c": 0.0, "outline": false})
	var hay := MatKit.m(Color("b08a3e"), {"r": 1.0, "c": 0.0, "outline": false})
	var banner := ShaderMaterial.new()
	banner.shader = preload("res://shaders/banner.gdshader")
	banner.set_shader_parameter("albedo_tex", WorldTex.get_tex("banner"))
	banner.set_shader_parameter("strength", 0.05)

	for id in NAMES.size():
		var b := Builder.new()
		var shapes := []
		var solid_h := 0.0
		match id:
			FLOOR, CARPET, SCORCH, FLOOR_DARK, GATE, CRATE, BARREL, HAY, BENCH, RUBBLE:
				var gm: Material = ground_mat
				if id == SCORCH: gm = scorch_mat
				if id == FLOOR_DARK: gm = dark_mat
				b.box(Vector3(1, 0.3, 1), gm, Vector3(0, -0.15, 0))
		match id:
			CARPET:
				b.box(Vector3(1.0, 0.03, 1.0), cloth_red, Vector3(0, 0.015, 0))
				for sx in [-0.42, 0.42]:
					b.box(Vector3(0.06, 0.032, 1.0), gold, Vector3(sx, 0.016, 0))
			WALL, WALL_MERLON, WALL_WINDOW, WALL_BANNER, WALL_BROKEN:
				var h := WALL_H if id != WALL_BROKEN else WALL_H - 0.9
				b.box(Vector3(1, h, 1), wall_mat, Vector3(0, h / 2, 0))
				solid_h = WALL_H
				if id == WALL_MERLON:
					b.box(Vector3(0.62, 0.55, 0.62), wall_mat, Vector3(0, WALL_H + 0.27, 0), Vector3.ZERO)
				if id == WALL_BROKEN:
					var rng := RandomNumberGenerator.new(); rng.seed = 7
					for i in 5:
						b.box(Vector3(0.3, 0.2, 0.25) * (0.8 + rng.randf() * 0.6), stone, Vector3(rng.randf_range(-0.35, 0.35), h + 0.08, rng.randf_range(-0.35, 0.35)), Vector3(0, rng.randf() * 3, rng.randf() * 0.4), 0.04)
				if id == WALL_WINDOW:
					# arched, glowing window (fire inside) with a stone frame
					b.box(Vector3(0.46, 0.8, 0.06), glow, Vector3(0, 1.95, 0.49))
					b.add(MeshKit.cylinder(0.23, 0.23, 0.06, 16), glow, Vector3(0, 2.35, 0.49), Vector3(PI / 2, 0, 0))
					b.box(Vector3(0.62, 0.1, 0.12), stone, Vector3(0, 1.52, 0.52), Vector3.ZERO, 0.02)
					b.box(Vector3(0.06, 0.9, 0.08), iron, Vector3(0, 2.0, 0.53))
					b.box(Vector3(0.48, 0.05, 0.08), iron, Vector3(0, 2.05, 0.53))
				if id == WALL_BANNER:
					var pm := PlaneMesh.new()
					pm.size = Vector2(0.8, 1.7); pm.subdivide_width = 4; pm.subdivide_depth = 10
					pm.orientation = PlaneMesh.FACE_Z
					b.add(pm, banner, Vector3(0, 2.15, 0.54))
					b.add(MeshKit.cylinder(0.03, 0.03, 0.96, 8), beam, Vector3(0, 3.0, 0.55), Vector3(0, 0, PI / 2))
			TIMBER, TIMBER_WINDOW:
				b.box(Vector3(1, 3.0, 1), plaster, Vector3(0, 1.5, 0))
				solid_h = 3.0
				for f in [Vector3(0, 0, 0.5), Vector3(0, 0, -0.5)]:
					b.box(Vector3(1.02, 0.12, 0.06), beam, Vector3(0, 0.06, 0) + f)
					b.box(Vector3(1.02, 0.12, 0.06), beam, Vector3(0, 1.5, 0) + f)
					b.box(Vector3(1.02, 0.12, 0.06), beam, Vector3(0, 2.94, 0) + f)
					b.box(Vector3(0.1, 3.0, 0.06), beam, Vector3(-0.46, 1.5, 0) + f)
					b.box(Vector3(0.08, 1.6, 0.06), beam, Vector3(0, 0.75, 0) + f, Vector3(0, 0, 0.55))
				# thatched / tiled roof slab (dark, burnt)
				b.box(Vector3(1.0, 0.2, 1.1), MatKit.m(Color("3d2a22"), {"r": 0.95, "c": 0.0, "outline": false}), Vector3(0, 3.1, 0))
				if id == TIMBER_WINDOW:
					b.box(Vector3(0.44, 0.5, 0.06), glow, Vector3(0, 2.1, 0.5))
					b.box(Vector3(0.56, 0.08, 0.1), beam, Vector3(0, 1.82, 0.52))
			GATE:
				var rng := RandomNumberGenerator.new(); rng.seed = 11
				for i in 7:
					b.box(Vector3(0.35, 0.22, 0.3) * (0.8 + rng.randf() * 0.7), stone, Vector3(rng.randf_range(-0.4, 0.4), 0.1 + rng.randf() * 0.35, rng.randf_range(-0.4, 0.4)), Vector3(rng.randf(), rng.randf() * 3, 0.3), 0.04)
				b.box(Vector3(1.2, 0.12, 0.12), beam, Vector3(0, 0.45, 0), Vector3(0.2, 0.6, 0.3))
				solid_h = 1.2
			CRATE:
				b.box(Vector3(0.8, 0.8, 0.8), wood, Vector3(0, 0.4, 0), Vector3.ZERO, 0.03)
				for k in 4:
					var a := PI / 4 + k * PI / 2
					b.box(Vector3(0.06, 0.82, 0.06), iron, Vector3(cos(a) * 0.55, 0.4, sin(a) * 0.55))
				solid_h = 0.8
			BARREL:
				b.add(MeshKit.lathe([Vector2(0.3, 0.0), Vector2(0.36, 0.25), Vector2(0.38, 0.45), Vector2(0.36, 0.65), Vector2(0.3, 0.9)], 20), wood)
				b.add(MeshKit.cylinder(0.3, 0.3, 0.02, 20), wood, Vector3(0, 0.9, 0))
				for y in [0.15, 0.75]:
					b.add(MeshKit.torus(0.352, 0.018, TAU, 24), iron, Vector3(0, y, 0), Vector3(PI / 2, 0, 0))
				solid_h = 0.9
			HAY:
				b.add(MeshKit.sphere(0.5, 16, 10), hay, Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1.0, 0.6, 0.9))
				solid_h = 0.6
			BENCH:
				b.box(Vector3(0.9, 0.08, 0.35), wood, Vector3(0, 0.45, 0), Vector3.ZERO, 0.02)
				for sx in [-0.35, 0.35]:
					b.box(Vector3(0.08, 0.45, 0.3), wood, Vector3(sx, 0.22, 0), Vector3.ZERO, 0.02)
				solid_h = 0.5
			RUBBLE:
				var rng := RandomNumberGenerator.new(); rng.seed = 23
				for i in 6:
					b.box(Vector3(0.28, 0.18, 0.24) * (0.7 + rng.randf() * 0.7), stone, Vector3(rng.randf_range(-0.35, 0.35), 0.08 + rng.randf() * 0.12, rng.randf_range(-0.35, 0.35)), Vector3(rng.randf() * 0.5, rng.randf() * 3, rng.randf() * 0.5), 0.04)
				b.box(Vector3(0.9, 0.1, 0.1), beam, Vector3(0.05, 0.25, 0.1), Vector3(0.1, 0.8, 0.25))
				solid_h = 0.5
		lib.create_item(id)
		lib.set_item_name(id, NAMES[id])
		lib.set_item_mesh(id, b.build())
		if solid_h > 0.0:
			var sh := BoxShape3D.new()
			var w := 1.0 if id in [WALL, WALL_MERLON, WALL_WINDOW, WALL_BANNER, WALL_BROKEN, TIMBER, TIMBER_WINDOW, GATE] else 0.8
			sh.size = Vector3(w, maxf(solid_h, 1.6), w)
			lib.set_item_shapes(id, [sh, Transform3D(Basis(), Vector3(0, maxf(solid_h, 1.6) / 2, 0))])
	return lib


static func load_library() -> MeshLibrary:
	if ResourceLoader.exists(PATH):
		return load(PATH)
	return build_library()
