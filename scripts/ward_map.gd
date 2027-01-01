extends Control

const Lang = preload("res://scripts/lang.gd")

var player_ref: Node3D = null
var exit_unlocked: bool = false

func _draw() -> void:
	var w := size.x
	var h := size.y
	# Dark blueprint background
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.065, 0.085, 0.94), true)
	draw_rect(Rect2(4, 4, w - 8, h - 8), Color(0.28, 0.55, 0.65, 0.7), false, 2.0)

	# World bounds: X [-9, 17] -> 26m, Z [-28.5, 3] -> 31.5m
	var fill := Color(0.14, 0.24, 0.3, 0.9)
	var border := Color(0.45, 0.78, 0.88, 0.85)

	var rects := [
		Rect2(-2.2, -22.2, 4.4, 24.4),  # West Corridor
		Rect2(2.2, -22.2, 14.0, 4.4),   # North Corridor
		Rect2(11.8, -17.8, 4.4, 10.0),  # East Corridor
		Rect2(2.2, -12.2, 9.6, 4.4),    # South Corridor
		Rect2(-8.2, -20.2, 6.0, 5.4),   # Exam Room
		Rect2(4.3, -27.4, 6.4, 5.2),    # Security Office
	]

	for r in rects:
		var p1 := _world_to_map(Vector2(r.position.x, r.position.y))
		var p2 := _world_to_map(Vector2(r.position.x + r.size.x, r.position.y + r.size.y))
		var mr := Rect2(p1, p2 - p1)
		draw_rect(mr, fill, true)
		draw_rect(mr, border, false, 1.8)

	# Exit door dot (Red or Green)
	var exit_pt := _world_to_map(Vector2(15.6, -20.0))
	var exit_col := Color(0.2, 1.0, 0.35, 1.0) if exit_unlocked else Color(1.0, 0.18, 0.15, 1.0)
	draw_circle(exit_pt, 7.0, exit_col)

	# Player position & direction arrow
	if player_ref and is_instance_valid(player_ref):
		var pp := _world_to_map(Vector2(player_ref.global_position.x, player_ref.global_position.z))
		var fwd := -player_ref.global_transform.basis.z
		var dir2 := Vector2(fwd.x, fwd.z).normalized()
		var tip := pp + dir2 * 13.0
		var side := Vector2(-dir2.y, dir2.x) * 6.5
		var poly := PackedVector2Array([tip, pp - dir2 * 6.0 + side, pp - dir2 * 6.0 - side])
		draw_colored_polygon(poly, Color(1.0, 0.98, 0.85, 1.0))

func _world_to_map(wp: Vector2) -> Vector2:
	var pad_x := 46.0
	var pad_top := 56.0
	var pad_bot := 50.0
	var nx := (wp.x + 9.0) / 26.0
	var nz := (wp.y + 28.5) / 31.5
	return Vector2(
		pad_x + nx * (size.x - pad_x * 2.0),
		pad_top + nz * (size.y - pad_top - pad_bot)
	)