extends Node2D
## Draws the lantern keeper (state lives in Main) and the edge of the light.

@onready var main: Main = owner


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var p := main.p_pos
	var ms := Time.get_ticks_msec()
	var flick := 1.0 + 0.06 * sin(ms * 0.013)
	var k: float = main.fuel / GameData.FUEL_MAX
	# edge of the light: enemies inside are slowed and take more damage
	var lr: float = main.light_radius()
	draw_arc(p, lr, 0.0, TAU, 72, Color(1.0, 0.8, 0.4, 0.10 + 0.05 * sin(ms * 0.004)), 3.0)
	if main.flare_t > 0.0:
		draw_circle(p, lr, Color(1.0, 0.9, 0.6, 0.10 * main.flare_t / GameData.FLARE_TIME))
	for i in 4:
		draw_circle(p, (40.0 + 30.0 * k - i * 10.0) * flick, Color(1.0, 0.72, 0.32, 0.04 + i * 0.025))
	var tint := Color.WHITE
	if main.fuel <= 0.0:
		tint = Color(0.7, 0.85, 1.0)
	var hurt: bool = main.p_hurt_t > 0.0 and main.hurt_flash > 0.0 and fmod(main.p_hurt_t, 0.12) < 0.06
	draw_circle(p + Vector2(0, 20), 13.0, Color(0, 0, 0, 0.3))      # shadow
	var bob := absf(sin(ms * 0.012)) * 2.0 if main.joy_vec != Vector2.ZERO or main.move_input() != Vector2.ZERO else 0.0
	PixelArt.draw(self, main.hero.sprite if main.hero else "keeper", p + Vector2(0, -4 - bob), 3.0, 0,
		PixelArt.FLASH if hurt else PixelArt.NORMAL, main.p_face.x < -0.1, tint)
	# lantern glow (dims with fuel), at the lantern held in the sprite
	var lp := p + Vector2(-15.0 if main.p_face.x < -0.1 else 15.0, 3.0 - bob)
	draw_circle(lp, (7.0 + 6.0 * k) * flick, Color(1.0, 0.8, 0.4, 0.3 * minf(1.0, k * 3.0)))
	# hp bar
	var w := 44.0
	var at := p + Vector2(-w * 0.5, 28.0)
	draw_rect(Rect2(at, Vector2(w, 6)), Color(0, 0, 0, 0.65))
	draw_rect(Rect2(at + Vector2(1, 1), Vector2((w - 2) * main.p_hp / main.p_max_hp, 4)), Color("ff5d5d"))
