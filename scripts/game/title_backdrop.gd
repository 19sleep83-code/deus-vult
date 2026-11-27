extends Node3D
## 3D scene behind the title screen: the burning courtyard with Halvard standing in it, camera slowly drifting.

var rig: Camera3D
var t := 0.0


func _ready() -> void:
	var lt: Node3D = load("res://scenes/look_test.tscn").instantiate()
	add_child(lt)
	await get_tree().process_frame
	var p: Player = lt.get("player")
	if p:
		p.set_meta("demo", true)
		p.position = Vector3(0.0, 0.05, -2.5)
		p.aim = PI / 2
	var r: CameraRig = lt.get("rig")
	if r:
		r.target = null
		r.focus = Vector3(0, 0, -2.6)
		r.distance = 9.0
		r.pitch_deg = 30.0
	rig = r.cam if r else null


func _process(dt: float) -> void:
	t += dt
	var r: CameraRig = get_child(0).get("rig") if get_child_count() > 0 else null
	if r:
		r.focus = Vector3(sin(t * 0.08) * 1.2, 0, -2.6)
