extends Weapon
## Warm Glow / Hearthfire: damages everything within a radius every `cooldown` seconds.
## Hearthfire also heals the player for each enemy burned.

const RADIUS := 75.0
const HEAL_PER_HIT := 0.3
const HEAL_CAP := 3.0

var _pulse := 0.0


func radius() -> float:
	return RADIUS * area()


func step(dt: float) -> void:
	_pulse += dt
	timer -= dt
	if timer > 0.0:
		return
	timer = cooldown()
	var hits := main.enemies.query(main.p_pos, radius())
	var dmg := damage()
	for j in hits:
		main.enemies.hit(j, dmg, Vector2.ZERO, false)
	if def.id == "hearthfire" and not hits.is_empty():
		main.heal(minf(HEAL_CAP, hits.size() * HEAL_PER_HIT))


func draw(c: CanvasItem) -> void:
	var r := radius() * (1.0 + 0.03 * sin(_pulse * 4.0))
	var col := def.color
	col.a = 0.1
	c.draw_circle(main.p_pos, r, col)
	col.a = 0.4
	c.draw_arc(main.p_pos, r, 0.0, TAU, 48, col, 2.0)
