extends Node

## Tiny combat manager for validate_core_skills.gd.

var allies: Array = []
var enemies: Array = []


func get_allies() -> Array:
	return allies


func get_opponents(team: int) -> Array:
	if team == 0:
		return enemies
	return allies


func get_def_mitigation() -> float:
	return 0.5


func is_combat_active() -> bool:
	return true


func log_combat(_msg: String) -> void:
	pass


func get_combat_speed() -> float:
	return 1.0
