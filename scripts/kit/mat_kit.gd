class_name MatKit
extends RefCounted
## Shared, cached materials for the code-built models (toy-diorama look: soft plastic, clear-coated metal,
## matte cloth) plus the dark ink outline that is added as a second pass.

static var _cache := {}
static var _outlines := {}
static var _no_out := {}
## Outline thickness (model space) used by materials created from now on (figures set it while building).
static var outline_amount := 0.012


## color, roughness, metallic, clearcoat, albedo texture, emission colour/energy, double sided, normal map.
static func m(color: Color, o := {}) -> StandardMaterial3D:
	var key := "%s|%s|%.4f" % [color.to_html(), str(o), outline_amount]
	if _cache.has(key):
		return _cache[key]
	var mt := StandardMaterial3D.new()
	mt.albedo_color = color
	mt.roughness = o.get("r", 0.5)
	mt.metallic = o.get("m", 0.0)
	mt.metallic_specular = 0.5
	var cc: float = o.get("c", 0.3)
	if cc > 0.0:
		mt.clearcoat_enabled = true
		mt.clearcoat = cc
		mt.clearcoat_roughness = 0.35
	if o.has("map"):
		mt.albedo_texture = o["map"]
	if o.has("nrm"):
		mt.normal_enabled = true
		mt.normal_texture = o["nrm"]
		mt.normal_scale = o.get("nrm_s", 1.0)
	if o.has("rough_map"):
		mt.roughness_texture = o["rough_map"]
	if o.has("uv"):
		mt.uv1_scale = o["uv"]
	if o.has("e"):
		mt.emission_enabled = true
		mt.emission = o["e"]
		mt.emission_energy_multiplier = o.get("ei", 1.0)
	if o.get("ds", false):
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	if o.get("rim", 0.0) > 0.0:
		mt.rim_enabled = true
		mt.rim = o["rim"]
		mt.rim_tint = 0.4
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if o.get("outline", true):
		mt.next_pass = outline(outline_amount)
	_cache[key] = mt
	return mt


## Inverted-hull outline pass (one material per thickness).
static func outline(amount := 0.012) -> StandardMaterial3D:
	var key := "%.4f" % amount
	if not _outlines.has(key):
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = Color("1b1520")
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = amount
		o.disable_receive_shadows = true
		_outlines[key] = o
	return _outlines[key]


## The same material without the outline pass.
static func no_outline(mt: StandardMaterial3D) -> StandardMaterial3D:
	if mt.next_pass == null:
		return mt
	var id := mt.get_instance_id()
	if not _no_out.has(id):
		var c: StandardMaterial3D = mt.duplicate()
		c.next_pass = null
		_no_out[id] = c
	return _no_out[id]


# --- presets (same palette as the browser version)
static func plastic(c: String) -> StandardMaterial3D: return m(Color(c), {"r": 0.45, "c": 0.35})
static func cloth(c: String, tex: Texture2D = null) -> StandardMaterial3D:
	return m(Color(c), {"r": 0.85, "c": 0.0, "map": tex}) if tex else m(Color(c), {"r": 0.85, "c": 0.0})
static func skin(c: String) -> StandardMaterial3D: return m(Color(c), {"r": 0.5, "c": 0.25, "rim": 0.15})
static func metal(c: String) -> StandardMaterial3D: return m(Color(c), {"r": 0.3, "m": 0.75, "c": 0.6})
static func glow(c: String, ei := 2.0) -> StandardMaterial3D: return m(Color(c), {"e": Color(c), "ei": ei, "r": 0.3, "c": 0.0, "outline": false})
static func steel() -> StandardMaterial3D: return m(Color("c3c8d4"), {"r": 0.26, "m": 0.6, "c": 0.7})
static func dsteel() -> StandardMaterial3D: return m(Color("5d6272"), {"r": 0.38, "m": 0.8, "c": 0.5})
static func iron() -> StandardMaterial3D: return m(Color("4a4d57"), {"r": 0.45, "m": 0.7, "c": 0.3})
static func brass() -> StandardMaterial3D: return m(Color("e0ad3e"), {"r": 0.3, "m": 0.85, "c": 0.6})
static func leather() -> StandardMaterial3D: return m(Color("6e4426"), {"r": 0.65, "c": 0.15})
static func dleather() -> StandardMaterial3D: return m(Color("3f2817"), {"r": 0.7, "c": 0.15})
static func blade() -> StandardMaterial3D: return m(Color("e8ecf4"), {"r": 0.15, "m": 0.9, "c": 1.0})
static func dark() -> StandardMaterial3D: return m(Color("08070c"), {"r": 0.9, "c": 0.0, "outline": false})
