extends OmniLight3D

@export var base_energy: float = 1.9
@export var min_energy: float = 0.05
@export var flicker_speed: float = 16.0

@onready var lamp_bar: CSGBox3D = get_node_or_null("LampBar")

var is_blown: bool = false
var _time: float = 0.0
var _blackout_timer: float = 0.0
var _soft_flicker_left: float = 0.0
var _soft_flicker_duration: float = 0.9


func _process(delta: float) -> void:
	if is_blown:
		return

	_time += delta * flicker_speed
	if _soft_flicker_left > 0.0:
		_soft_flicker_left = maxf(_soft_flicker_left - delta, 0.0)
		var duration := maxf(_soft_flicker_duration, 0.05)
		var remain := clampf(_soft_flicker_left / duration, 0.0, 1.0)
		var dip := 0.42 + 0.58 * absf(sin(_time * 3.4))
		if remain < 0.18:
			dip = lerpf(dip, 1.0, 1.0 - remain / 0.18)
		light_energy = clampf(base_energy * dip, min_energy, base_energy + 0.15)
		return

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


## Soft dip owned by this script so Phase 9E does not fight `_process()` energy writes.
func trigger_soft_flicker(duration: float = 0.9) -> void:
	if is_blown:
		return
	_soft_flicker_duration = maxf(duration, 0.05)
	_soft_flicker_left = _soft_flicker_duration


func blow_out() -> void:
	is_blown = true
	_soft_flicker_left = 0.0
	light_energy = 0.0
	visible = false
	if lamp_bar:
		var dead_mat := StandardMaterial3D.new()
		dead_mat.albedo_color = Color(0.08, 0.09, 0.09, 1.0)
		dead_mat.roughness = 0.9
		lamp_bar.material = dead_mat
