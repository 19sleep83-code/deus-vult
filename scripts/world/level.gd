@tool
class_name Level
extends Node3D
## Root of a level scene: a GridMap ("Tiles") plus EntityMarkers under "Entities".
## In the game, build_runtime() turns the markers into fires, torches, pots, NPCs and trigger areas.

@export var map_id := ""
@export var map_name := ""
@export var music := ""
@export var ambient := ""

var triggers: Array = []
var npcs: Array = []
var pots: Array = []
var spawns := {}


func _ready() -> void:
	# the tile materials are shared statics; make sure they exist (also in the editor)
	CastleTiles._materials()


func build_runtime(world: Node) -> void:
	var ents := get_node_or_null("Entities")
	if ents == null:
		return
	for m in ents.get_children():
		if not (m is EntityMarker):
			continue
		match m.kind:
			"spawn":
				spawns[m.id] = m
			"fire":
				world.add_fire(m.position.x - 0.5, m.position.z - 0.5, m.big)
			"torch":
				Fx.torch(self, m.position, 1.0)
			"pot":
				var p := Props.Pot.new()
				p.world = world; p.drop = m.drop
				p.position = m.position
				add_child(p)
				pots.append(p)
			"npc":
				var n := Props.Npc.new()
				n.world = world; n.id = m.id; n.who = m.who; n.talk = m.talk
				n.face = deg_to_rad(m.face_deg)
				n.position = m.position
				add_child(n)
				npcs.append(n)
			"enemy":
				world.add_enemy(m.who, m.position.x - 0.5, m.position.z - 0.5, m.tag)
			"trigger", "warp":
				triggers.append(m)
	# walkable ground (floor tiles have no collision of their own)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var gcs := CollisionShape3D.new()
	gcs.shape = WorldBoundaryShape3D.new()
	ground.add_child(gcs)
	add_child(ground)
	# falling ash over the whole map
	var used: Array[Vector3i] = ($Tiles as GridMap).get_used_cells()
	var mx := 0; var mz := 0
	for c in used:
		mx = maxi(mx, c.x); mz = maxi(mz, c.z)
	Fx.ash(self, Vector3(mx / 2.0, 10, mz / 2.0), Vector3(mx / 2.0 + 4, 1, mz / 2.0 + 4))


func spawn_point(id: String) -> Node3D:
	if spawns.has(id):
		return spawns[id]
	if spawns.size() > 0:
		return spawns.values()[0]
	return self
