@tool
class_name EntityMarker
extends Marker3D
## A placeable thing in a level (edit it in the Godot editor). The level script turns markers into the real
## objects when the level starts.
##   spawn   – player start (id = spawn name, face_deg = facing)
##   npc     – character (who = model kind, id = npc id, talk = script run on "use")
##   enemy   – enemy (who = kind, tag = wave tag)
##   fire    – fire (big = larger fire)
##   torch   – wall torch (face_deg = direction it points to)
##   pot     – breakable pot (drop = "heart" / "coin" / "")
##   trigger – area that runs a script once (id, script_id, size)
##   warp    – area that leads to another map (to_map, to_spawn, cond = flag that must be set)

@export_enum("spawn", "npc", "enemy", "fire", "torch", "pot", "trigger", "warp") var kind := "fire":
	set(v):
		kind = v
		_refresh()
@export var id := ""
@export var who := ""
@export var talk := ""
@export var tag := ""
@export var big := false
@export var drop := ""
@export var face_deg := 90.0
@export var script_id := ""
@export var to_map := ""
@export var to_spawn := ""
@export var cond := ""
@export var size := Vector2(1, 1):
	set(v):
		size = v
		_refresh()

const COLORS := {"spawn": Color(0.3, 0.9, 0.3), "npc": Color(0.3, 0.6, 1.0), "enemy": Color(1.0, 0.3, 0.3),
	"fire": Color(1.0, 0.6, 0.1), "torch": Color(1.0, 0.8, 0.3), "pot": Color(0.7, 0.5, 0.3),
	"trigger": Color(0.9, 0.3, 0.9), "warp": Color(0.3, 0.9, 0.9)}

var _gizmo: MeshInstance3D


func _ready() -> void:
	_refresh()


## Editor-only helper box so markers and trigger areas are visible while editing.
func _refresh() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _gizmo == null:
		_gizmo = MeshInstance3D.new()
		add_child(_gizmo)
	var bm := BoxMesh.new()
	var area := kind == "trigger" or kind == "warp"
	bm.size = Vector3(size.x, 0.1, size.y) if area else Vector3(0.4, 0.4, 0.4)
	_gizmo.mesh = bm
	_gizmo.position.y = 0.05 if area else 0.2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(COLORS.get(kind, Color.WHITE), 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gizmo.material_override = m
