class_name CameraRig
extends Node3D
## Steep diorama camera following the hero, with a tilt-shift style depth of field.

@export var target: Node3D
@export var pitch_deg := 54.0
@export var distance := 12.0
@export var fov := 34.0
@export var follow := 6.0

var cam: Camera3D
var focus := Vector3.ZERO
var _shake_amp := 0.0
var _shake_t := 0.0


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = fov
	cam.near = 0.3
	cam.far = 120.0
	var at := CameraAttributesPractical.new()
	at.dof_blur_far_enabled = true
	at.dof_blur_far_distance = distance + 3.0
	at.dof_blur_far_transition = 7.0
	at.dof_blur_near_enabled = true
	at.dof_blur_near_distance = distance - 4.5
	at.dof_blur_near_transition = 3.0
	at.dof_blur_amount = 0.06
	cam.attributes = at
	add_child(cam)
	if target:
		focus = target.global_position
	_place()


func _process(dt: float) -> void:
	if target:
		focus = focus.lerp(target.global_position, 1.0 - exp(-follow * dt))
	_place()
	if _shake_t > 0.0:
		_shake_t -= dt
		cam.global_position += Vector3(randf() - 0.5, 0, randf() - 0.5) * _shake_amp
	else:
		_shake_amp = 0.0


func shake(amount: float, sec: float) -> void:
	_shake_amp = maxf(_shake_amp, amount)
	_shake_t = maxf(_shake_t, sec)


func set_dof(on: bool) -> void:
	var at := cam.attributes as CameraAttributesPractical
	at.dof_blur_far_enabled = on
	at.dof_blur_near_enabled = on


func _place() -> void:
	var p := deg_to_rad(pitch_deg)
	var f := focus + Vector3(0, 0.6, 0)
	cam.global_position = f + Vector3(0, sin(p) * distance, cos(p) * distance)
	cam.look_at(f, Vector3.UP)
