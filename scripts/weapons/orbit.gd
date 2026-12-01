extends Weapon
## Moth Ring / Halo of Moths: moths circle the player for `duration` seconds (0 = always).

const RING := 78.0
const HIT_RADIUS := 13.0
const REHIT := 0.5               ## seconds before the same enemy can be hit again

var active := 0.0
var angle := 0.0
var _clock := 0.0
var _next_hit := {}              ## enemy uid -> clock time it can be hit again


func is_out() -> bool:
	return stat("duration") <= 0.0 or active > 0.0


func moth_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := amount()
	var r := RING * area()
	for k in n:
		out.append(main.p_pos + Vector2.from_angle(angle + TAU * k / n) * r)
	return out


func step(dt: float) -> void:
	_clock += dt
	var dur := stat("duration")
	if dur > 0.0:
		if active > 0.0:
			active -= dt
			if active <= 0.0:
				timer = cooldown()
		else:
			timer -= dt
			if timer <= 0.0:
				active = dur
	if not is_out():
		return
	angle += stat("speed") * dt
	var hr := HIT_RADIUS * area()
	var dmg := damage()
	var en := main.enemies
	for p in moth_positions():
		for j in en.query(p, hr):
			var u := en.uid[j]
			if float(_next_hit.get(u, 0.0)) > _clock:
				continue
			_next_hit[u] = _clock + REHIT
			en.hit(j, dmg, (en.pos[j] - main.p_pos).normalized() * 140.0)
	if _next_hit.size() > 600:
		for u in _next_hit.keys():
			if float(_next_hit[u]) < _clock:
				_next_hit.erase(u)


func draw(c: CanvasItem) -> void:
	if not is_out():
		return
	var hr := HIT_RADIUS * area()
	var glow := def.color
	glow.a = 0.25
	var flap := absf(sin(_clock * 18.0))
	var sc := 2.0 * area() if def.is_evolution else 2.0 + area() * 0.5
	for p in moth_positions():
		c.draw_circle(p, hr + 6.0, glow)
		# wings beat: squash the sprite vertically
		var t := PixelArt.tex("moth")
		var size := Vector2(t.get_width(), t.get_height() * (0.55 + 0.45 * flap)) * sc
		c.draw_texture_rect(t, Rect2(p - size * 0.5, size), false)
