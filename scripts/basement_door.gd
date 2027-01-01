extends Node3D
## Service door between Ward 9 and Sector S-09. No monsters, no chase.

const Lang = preload("res://scripts/lang.gd")
const S09Strings = preload("res://scripts/s09_strings.gd")

@export var to_basement: bool = true


func _ready() -> void:
	add_to_group("basement_door")


func get_prompt(_player: Node3D) -> String:
	return S09Strings.t(Lang.current_lang, _prompt_key())


func interact(player: Node3D) -> void:
	if player == null:
		return
	if to_basement and not BasementSession.is_basement_unlocked():
		_toast(player, S09Strings.t(Lang.current_lang, "s09_door_locked"))
		return
	if to_basement:
		BasementSession.enter_basement(player)
	else:
		BasementSession.return_to_main(player)


func is_unlocked() -> bool:
	if not to_basement:
		return true
	return BasementSession.is_basement_unlocked()


func _prompt_key() -> String:
	if to_basement and not BasementSession.is_basement_unlocked():
		return "s09_door_locked"
	if to_basement:
		return "s09_door_descend"
	return "s09_door_return"


func _toast(player: Node, message: String) -> void:
	if player.has_method("show_notification"):
		player.call("show_notification", message, 4.5)
