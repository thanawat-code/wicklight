extends Node2D
## Draws glowing eyes of enemies in the dark, above the darkness layer (its CanvasLayer follows the camera).

@onready var main: Main = owner


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	main.enemies.draw_eyes(self)
	main.braziers.draw_embers(self)
