extends OmniLight3D

@export var base_energy: float = 1.9
@export var min_energy: float = 0.05
@export var flicker_speed: float = 16.0

var _time: float = 0.0
var _blackout_timer: float = 0.0

func _process(delta: float) -> void:
	_time += delta * flicker_speed
	if _blackout_timer > 0.0:
		_blackout_timer -= delta
		light_energy = min_energy
		return

	if randf() < 0.014:
		_blackout_timer = randf_range(0.05, 0.28)
		light_energy = min_energy
		return

	var wave := sin(_time) * 0.18 + sin(_time * 2.9) * 0.12
	light_energy = clamp(base_energy + wave, min_energy, base_energy + 0.35)