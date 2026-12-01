extends Weapon
## Static Spark / Thunder Choir: strikes random enemies near the player with a small blast.
## Thunder Choir chains each strike to up to CHAIN more enemies.

const RANGE := 520.0
const BLAST := 36.0
const CHAIN := 3
const CHAIN_RANGE := 170.0
const CHAIN_DAMAGE := 0.6
const SHOW := 0.18

var strikes := []                ## [from, to, age]


func step(dt: float) -> void:
	var i := 0
	while i < strikes.size():
		strikes[i][2] += dt
		if strikes[i][2] > SHOW:
			strikes.remove_at(i)
		else:
			i += 1
	timer -= dt
	if timer > 0.0:
		return
	var en := main.enemies
	var targets := en.random_near(main.p_pos, RANGE, amount(), main.rng)
	if targets.is_empty():
		timer = 0.2
		return
	timer = cooldown()
	var dmg := damage()
	var r := BLAST * area()
	for j in targets:
		var at := en.pos[j]
		strikes.append([at + Vector2(main.rng.randf_range(-40, 40), -620), at, 0.0])
		_blast(at, r, dmg)
		if def.id == "thunder":
			var hops := 0
			for k in en.query(at, CHAIN_RANGE):
				if hops >= CHAIN:
					break
				if en.hp[k] <= 0.0:
					continue
				strikes.append([at, en.pos[k], 0.0])
				_blast(en.pos[k], r * 0.7, dmg * CHAIN_DAMAGE)
				hops += 1


func _blast(at: Vector2, r: float, dmg: float) -> void:
	for k in main.enemies.query(at, r):
		main.enemies.hit(k, dmg, Vector2.ZERO)
	main.fx.ring(at, r, Color(0.8, 0.75, 1.0, 0.9))


func draw(c: CanvasItem) -> void:
	for s in strikes:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var fade := 1.0 - float(s[2]) / SHOW
		var pts := PackedVector2Array([a])
		var side := (b - a).orthogonal().normalized()
		for k in range(1, 8):
			pts.append(a.lerp(b, k / 8.0) + side * randf_range(-14.0, 14.0))
		pts.append(b)
		var col := def.color
		col.a = fade
		c.draw_polyline(pts, col, 4.0)
		c.draw_polyline(pts, Color(1, 1, 1, fade), 1.5)
