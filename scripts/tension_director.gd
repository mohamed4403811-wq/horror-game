extends Node

const HorrorSFX := preload("res://scripts/horror_sfx.gd")

signal tension_changed(level: float)
signal panic_started()
signal panic_ended()

const PLAYER_GROUP := &"player"
const MONSTER_GROUP := &"monster"
# Matches scripts/monster.gd enum State order: PATROL, INVESTIGATE, CHASE, ATTACK.
const MONSTER_PATROL := 0
const MONSTER_INVESTIGATE := 1
const MONSTER_CHASE := 2
const MONSTER_ATTACK := 3

const TENSION_SMOOTH := 2.8
const PANIC_ON := 0.74
const PANIC_OFF := 0.56
const EMIT_EPSILON := 0.01
const RUMBLE_COOLDOWN := 8.0
const VIGNETTE_EPSILON := 0.02

var tension_level: float = 0.0

var _player: Node3D = null
var _monster: Node3D = null
var _scene_token: int = -1
var _in_panic: bool = false
var _last_emitted: float = 0.0
var _rumble_cooldown: float = 0.0
var _pulse_time: float = 0.0
var _refresh_queued: bool = false
var _vignette_layer: CanvasLayer = null
var _vignette_rect: ColorRect = null
var _vignette_mat: ShaderMaterial = null
var _rumble: AudioStreamPlayer = null


func _ready() -> void:
	_build_vignette()
	_build_rumble()
	var tree := get_tree()
	if tree == null:
		return
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	if not tree.node_removed.is_connected(_on_node_removed):
		tree.node_removed.connect(_on_node_removed)


func _process(delta: float) -> void:
	_rumble_cooldown = maxf(0.0, _rumble_cooldown - delta)
	if _consume_scene_change():
		_drop_actors()
		_reset_tension(true)
	_refresh_actors()
	var player_gone := not is_instance_valid(_player)
	var run_over := false
	if not player_gone:
		run_over = _player.get("is_dead") == true or _player.get("is_won") == true
	if player_gone or run_over:
		if absf(tension_level) >= EMIT_EPSILON or _in_panic:
			_reset_tension(false)
		else:
			tension_level = 0.0
			_stop_rumble()
		_apply_vignette(delta)
		return
	_update_tension(delta)
	_apply_vignette(delta)


func _on_node_added(_node: Node) -> void:
	_queue_actor_refresh()


func _on_node_removed(node: Node) -> void:
	var cleared := false
	if is_instance_valid(_player) and node == _player:
		_player = null
		cleared = true
	if is_instance_valid(_monster) and node == _monster:
		_monster = null
		cleared = true
	if cleared:
		_reset_tension(false)
		_queue_actor_refresh()


func _queue_actor_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	_refresh_actors_deferred.call_deferred()


func _refresh_actors_deferred() -> void:
	_refresh_queued = false
	_refresh_actors()


func _refresh_actors() -> void:
	if not is_instance_valid(_player):
		_player = _find_grouped_node3d(PLAYER_GROUP)
	if not is_instance_valid(_monster):
		_monster = _find_grouped_node3d(MONSTER_GROUP)
	_sync_vignette_layer()


func _drop_actors() -> void:
	_player = null
	_monster = null


func _consume_scene_change() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var token := 0
	var scene: Node = tree.current_scene
	if is_instance_valid(scene):
		token = scene.get_instance_id()
	if token == _scene_token:
		return false
	_scene_token = token
	return true


func _find_grouped_node3d(group_name: StringName) -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	var nodes: Array[Node] = tree.get_nodes_in_group(group_name)
	for node: Node in nodes:
		if not is_instance_valid(node):
			continue
		if node is Node3D:
			return node as Node3D
	return null


func _update_tension(delta: float) -> void:
	var target := _compute_target()
	var blend := clampf(delta * TENSION_SMOOTH, 0.0, 1.0)
	tension_level = clampf(lerpf(tension_level, target, blend), 0.0, 1.0)
	if absf(tension_level - _last_emitted) >= EMIT_EPSILON:
		_last_emitted = tension_level
		tension_changed.emit(tension_level)
	_update_panic_state()


func _compute_target() -> float:
	if not is_instance_valid(_player):
		return 0.0
	if not is_instance_valid(_monster):
		return 0.0

	var dist := _player.global_position.distance_to(_monster.global_position)
	var state := _read_monster_state(_monster)
	# Full threat inside ~2m, gone by ~17m (just past the flashlight vision range).
	var proximity := clampf(1.0 - (dist - 2.0) / 15.0, 0.0, 1.0)

	var alert := 0.0
	if state == MONSTER_INVESTIGATE:
		alert = 0.42
	elif state == MONSTER_CHASE:
		alert = 0.82
	elif state == MONSTER_ATTACK:
		alert = 1.0

	var threat := clampf(proximity * 0.68 + alert * 0.34 + proximity * alert * 0.22, 0.0, 1.0)

	if _player.get("is_hidden") == true:
		var retain := 0.32
		if state == MONSTER_INVESTIGATE:
			retain = 0.48
		elif state == MONSTER_CHASE:
			retain = 0.72
		elif state == MONSTER_ATTACK:
			retain = 0.90
		threat *= retain

	var flashlight_on: bool = _player.get("flashlight_on") == true
	if not flashlight_on:
		threat = clampf(threat + 0.05 + proximity * 0.08, 0.0, 1.0)
	elif alert > 0.0:
		threat = clampf(threat + 0.04 * alert, 0.0, 1.0)

	var max_stamina := _read_float(_player, &"max_stamina", 100.0)
	var stamina := _read_float(_player, &"stamina", max_stamina)
	var stamina_ratio := 1.0
	if max_stamina > 0.001:
		stamina_ratio = clampf(stamina / max_stamina, 0.0, 1.0)
	var fatigue := (1.0 - stamina_ratio) * (0.08 + proximity * 0.10)
	if _player.get("stamina_exhausted") == true:
		fatigue += 0.05
	return clampf(threat + fatigue, 0.0, 1.0)


func _read_monster_state(monster: Node) -> int:
	var raw: Variant = monster.get("state")
	if raw is int:
		return raw as int
	if raw is float:
		return int(raw as float)
	return MONSTER_PATROL


func _read_float(node: Node, prop: StringName, fallback: float) -> float:
	var raw: Variant = node.get(prop)
	if raw is float:
		return raw as float
	if raw is int:
		return float(raw as int)
	return fallback


func _update_panic_state() -> void:
	if not _in_panic and tension_level >= PANIC_ON:
		_in_panic = true
		panic_started.emit()
		_play_panic_rumble()
	elif _in_panic and tension_level <= PANIC_OFF:
		_in_panic = false
		panic_ended.emit()


func _reset_tension(clear_cooldown: bool) -> void:
	var previous := tension_level
	var was_panic := _in_panic
	tension_level = 0.0
	_in_panic = false
	_stop_rumble()
	if clear_cooldown:
		_rumble_cooldown = 0.0
	if absf(previous) >= EMIT_EPSILON:
		_last_emitted = 0.0
		tension_changed.emit(0.0)
	if was_panic:
		panic_ended.emit()


func _build_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TensionVignette"
	layer.layer = 0
	add_child(layer)
	_vignette_layer = layer

	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(0.0, 0.0, 0.0, 0.0)
	rect.visible = false
	layer.add_child(rect)
	_vignette_rect = rect

	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float tension : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.18, 1.02));
	float edge = smoothstep(0.48, 0.98, dist);
	float alpha = edge * tension * (0.12 + pulse * 0.07);
	COLOR = vec4(0.16, 0.01, 0.015, clamp(alpha, 0.0, 0.22));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	_vignette_mat = mat


func _sync_vignette_layer() -> void:
	if _vignette_layer == null:
		return
	var hud_layer := 1
	if is_instance_valid(_player):
		var hud: Node = _player.get_node_or_null("HUD")
		if hud is CanvasLayer:
			var canvas: CanvasLayer = hud as CanvasLayer
			if canvas != null:
				hud_layer = canvas.layer
	var below := hud_layer - 1
	if _vignette_layer.layer != below:
		_vignette_layer.layer = below


func _apply_vignette(delta: float) -> void:
	if _vignette_rect == null or _vignette_mat == null or _vignette_layer == null:
		return
	_sync_vignette_layer()
	var show := tension_level >= VIGNETTE_EPSILON
	_vignette_rect.visible = show
	_vignette_layer.visible = show
	if not show:
		return
	_pulse_time += delta
	var rate := lerpf(0.9, 3.2, tension_level)
	var pulse := 0.5 + 0.5 * sin(_pulse_time * rate)
	_vignette_mat.set_shader_parameter("tension", tension_level)
	_vignette_mat.set_shader_parameter("pulse", pulse)


func _build_rumble() -> void:
	var rumble := AudioStreamPlayer.new()
	rumble.name = "PanicRumble"
	rumble.volume_db = -18.0
	var stream: AudioStream = HorrorSFX.load_audio_by_name("low_rumble")
	if stream == null:
		stream = HorrorSFX.create_low_rumble_sound()
	rumble.stream = stream
	add_child(rumble)
	_rumble = rumble


func _play_panic_rumble() -> void:
	if _rumble_cooldown > 0.0:
		return
	if not is_instance_valid(_rumble) or _rumble.stream == null:
		return
	if _rumble.playing:
		return
	_rumble.volume_db = -18.0
	_rumble.pitch_scale = randf_range(0.94, 1.05)
	_rumble.play()
	_rumble_cooldown = RUMBLE_COOLDOWN


func _stop_rumble() -> void:
	if _rumble != null and _rumble.playing:
		_rumble.stop()
