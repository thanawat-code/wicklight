extends Weapon
## Lantern Bolt / Sunlance: volleys of bolts at the nearest enemy.

const RANGE := 720.0
const SPREAD := 0.16


func step(dt: float) -> void:
	timer -= dt
	if timer > 0.0:
		return
	var target := main.enemies.nearest(main.p_pos, RANGE)
	if target < 0:
		timer = 0.1
		return
	var aim := (main.enemies.pos[target] - main.p_pos).normalized()
	var n := amount()
	for k in n:
		var a := (k - (n - 1) * 0.5) * SPREAD
		main.shots.fire(main.p_pos + aim * 18.0, aim.rotated(a), stat("speed"), damage(),
			int(stat("pierce")), Shots.BOLT, 7.0 * area(), def.color)
	timer = cooldown()
	Sfx.play("shoot", -16.0, randf_range(0.95, 1.05))
