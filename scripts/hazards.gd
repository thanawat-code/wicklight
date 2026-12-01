class_name Hazards
extends Node2D
## Enemy projectiles (boss orbs). They hurt the player on touch and fade after `life`.

const RADIUS := 9.0
const CORE := Color("ffd1dc")
const GLOW := Color(1.0, 0.25, 0.4, 0.4)

var pos := PackedVector2Array()
var vel := PackedVector2Array()
var life := PackedFloat32Array()
var dmg := PackedFloat32Array()
var _t := 0.0


func count() -> int:
	return pos.size()


## Burn away every orb within r of center (flare). Returns how many.
func clear_within(center: Vector2, r: float) -> int:
	var n := 0
	var i := 0
	while i < pos.size():
		if pos[i].distance_squared_to(center) < r * r:
			var last := pos.size() - 1
			pos[i] = pos[last]; vel[i] = vel[last]; life[i] = life[last]; dmg[i] = dmg[last]
			pos.resize(last); vel.resize(last); life.resize(last); dmg.resize(last)
			n += 1
			continue
		i += 1
	return n


func ring(center: Vector2, n: int, speed: float, damage: float, offset := 0.0) -> void:
	for k in n:
		var d := Vector2.from_angle(offset + TAU * k / n)
		pos.append(center + d * 30.0)
		vel.append(d * speed)
		life.append(5.0)
		dmg.append(damage)


## Returns the damage of the first orb touching the player this frame (0 if none); that orb is removed.
func step(dt: float, player: Vector2, player_radius: float) -> float:
	_t += dt
	var hurt := 0.0
	var rr := (RADIUS + player_radius) * (RADIUS + player_radius)
	var i := 0
	while i < pos.size():
		pos[i] = pos[i] + vel[i] * dt
		life[i] -= dt
		var touch := hurt == 0.0 and pos[i].distance_squared_to(player) < rr
		if touch:
			hurt = dmg[i]
		if touch or life[i] <= 0.0:
			var last := pos.size() - 1
			pos[i] = pos[last]; vel[i] = vel[last]; life[i] = life[last]; dmg[i] = dmg[last]
			pos.resize(last); vel.resize(last); life.resize(last); dmg.resize(last)
			continue
		i += 1
	queue_redraw()
	return hurt


func _draw() -> void:
	var pulse := 1.0 + 0.15 * sin(_t * 12.0)
	for i in pos.size():
		draw_circle(pos[i], RADIUS * 1.6 * pulse, GLOW)
		draw_circle(pos[i], RADIUS * 0.7, CORE)
