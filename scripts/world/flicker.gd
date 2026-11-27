extends OmniLight3D
## Fire light flicker (energy + slight position jitter).

var _base := 0.0
var _t := 0.0
var _home := Vector3.ZERO
var _seed := 0.0


func _ready() -> void:
	_base = light_energy
	_home = position
	_seed = randf() * 100.0


func _process(dt: float) -> void:
	_t += dt
	var t := _t + _seed
	var n := sin(t * 11.0) * 0.08 + sin(t * 17.3 + 1.7) * 0.06 + sin(t * 5.1) * 0.1
	light_energy = _base * (1.0 + n)
	position = _home + Vector3(sin(t * 7.0), sin(t * 9.0) * 0.5, cos(t * 6.0)) * 0.03
