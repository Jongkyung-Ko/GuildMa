extends Node2D

## Ring under a royal soldier: gold for the player's side, red for the opponent's.

var color := Color(1.0, 0.82, 0.35)


func _ready() -> void:
	name = "RoyalRing"
	show_behind_parent = true


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 27.0, Color(color, 0.22))
	draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, Color(0, 0, 0, 0.55), 6.0, true)
	draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, color, 3.5, true)
