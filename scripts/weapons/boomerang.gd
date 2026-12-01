extends Weapon
## Crescent / Twin Moon: blades fly out the way you face, then return (see Shots.BOOMERANG).
## Twin Moon throws them in every direction.

const SPREAD := 0.35


func step(dt: float) -> void:
	timer -= dt
	if timer > 0.0:
		return
	timer = cooldown()
	var n := amount()
	for k in n:
		var dir := main.p_face
		if def.id == "twin_moon":
			dir = dir.rotated(TAU * k / n)
		else:
			dir = dir.rotated((k - (n - 1) * 0.5) * SPREAD)
		main.shots.fire(main.p_pos, dir, stat("speed"), damage(), 9999, Shots.BOOMERANG,
			14.0 * area(), def.color)
