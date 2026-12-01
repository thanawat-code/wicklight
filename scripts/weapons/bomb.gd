extends Weapon
## Oil Flask / Hellfire Flask: lobs flasks at enemies; they burst in an area.
## Hellfire (duration > 0) leaves a burning pool behind.

const FLIGHT := 0.55
const BURST := 62.0
const RANGE := 420.0
const POOL_TICK := 0.4
const POOL_DAMAGE := 0.3
const BOOM_SHOW := 0.25

var flasks := []                 ## [from, to, age]
var pools := []                  ## [pos, age, tick]
var booms := []                  ## [pos, age, radius]


func radius() -> float:
	return BURST * area()


func step(dt: float) -> void:
	timer -= dt
	if timer <= 0.0:
		timer = cooldown()
		var en := main.enemies
		var targets := en.random_near(main.p_pos, RANGE, amount(), main.rng)
		for k in amount():
			var to: Vector2
			if k < targets.size():
				to = en.pos[targets[k]]
			else:
				to = main.p_pos + main.p_face * 200.0 + Vector2(main.rng.randf_range(-80, 80), main.rng.randf_range(-80, 80))
			flasks.append([main.p_pos, to, 0.0])
	var i := 0
	while i < flasks.size():
		flasks[i][2] += dt
		if flasks[i][2] >= FLIGHT:
			_explode(flasks[i][1])
			flasks.remove_at(i)
		else:
			i += 1
	i = 0
	var dur := stat("duration")
	while i < pools.size():
		var pl: Array = pools[i]
		pl[1] += dt
		pl[2] -= dt
		if pl[2] <= 0.0:
			pl[2] = POOL_TICK
			for j in main.enemies.query(pl[0], radius()):
				main.enemies.hit(j, damage() * POOL_DAMAGE, Vector2.ZERO, false)
		if pl[1] >= dur:
			pools.remove_at(i)
		else:
			i += 1
	i = 0
	while i < booms.size():
		booms[i][1] += dt
		if booms[i][1] >= BOOM_SHOW:
			booms.remove_at(i)
		else:
			i += 1


func _explode(at: Vector2) -> void:
	var r := radius()
	var en := main.enemies
	for j in en.query(at, r):
		en.hit(j, damage(), (en.pos[j] - at).normalized() * 220.0)
	booms.append([at, 0.0, r])
	if stat("duration") > 0.0:
		pools.append([at, 0.0, POOL_TICK])


func draw(c: CanvasItem) -> void:
	var r := radius()
	for pl in pools:
		var col := def.color
		col.a = 0.18 + 0.06 * sin(float(pl[1]) * 20.0)
		c.draw_circle(pl[0], r, col)
	for b in booms:
		var k := float(b[1]) / BOOM_SHOW
		var col := Color(1.0, 0.5, 0.2, 0.35 * (1.0 - k))
		c.draw_circle(b[0], float(b[2]) * (0.5 + 0.5 * k), col)
	for f in flasks:
		var k := float(f[2]) / FLIGHT
		var p: Vector2 = (f[0] as Vector2).lerp(f[1], k) + Vector2(0, -sin(k * PI) * 90.0)
		PixelArt.draw(c, "flask", p, 2.0)
