extends Node2D
## Endless ground: pebbles and grass tufts placed by hashing grid cells around the camera.

const CELL := 80.0
const PEBBLE := Color(0.24, 0.26, 0.34, 0.8)
const GRASS := Color(0.2, 0.3, 0.27, 0.9)
const PATCH := Color(0.06, 0.07, 0.11, 0.6)

@onready var main: Main = owner


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var half := get_viewport_rect().size * 0.5 + Vector2(CELL, CELL)
	var c := main.p_pos
	for cx in range(floori((c.x - half.x) / CELL), floori((c.x + half.x) / CELL) + 1):
		for cy in range(floori((c.y - half.y) / CELL), floori((c.y + half.y) / CELL) + 1):
			var h := _hash(cx, cy)
			var p := Vector2(cx, cy) * CELL + Vector2(h & 63, (h >> 6) & 63) / 63.0 * CELL
			var kind := (h >> 12) % 16
			if kind < 2:
				draw_circle(p, 26.0 + (h >> 16) % 20, PATCH)
			elif kind < 7:
				draw_circle(p, 2.0 + (h >> 16) % 3, PEBBLE)
			elif kind < 10:
				for g in 3:
					var x := (g - 1) * 4.0
					draw_line(p + Vector2(x, 0), p + Vector2(x * 1.6, -8.0 - g % 2 * 3.0), GRASS, 2.0)


static func _hash(x: int, y: int) -> int:
	var h := x * 374761393 + y * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff
