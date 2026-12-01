class_name Fx
extends Node2D
## Short-lived effects: expanding rings, floating damage numbers and pixel bursts when enemies die.
## Each kind is capped so a big horde can't flood the screen.

const LIFE := 0.3
const NUM_LIFE := 0.6
const NUM_MAX := 70
const BIT_LIFE := 0.45
const BIT_MAX := 400

# rings
var pos := PackedVector2Array()
var age := PackedFloat32Array()
var size := PackedFloat32Array()
var col := PackedColorArray()
# damage numbers
var num_pos := PackedVector2Array()
var num_val := PackedInt32Array()
var num_age := PackedFloat32Array()
var num_col := PackedColorArray()
# pixel bits
var bit_pos := PackedVector2Array()
var bit_vel := PackedVector2Array()
var bit_age := PackedFloat32Array()
var bit_col := PackedColorArray()

var numbers_on := true
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font


func ring(at: Vector2, r: float, c: Color) -> void:
	if pos.size() > 200:
		return
	pos.append(at)
	age.append(0.0)
	size.append(r)
	col.append(c)


## A floating damage number. Gold = the enemy was lit (bonus damage).
func number(at: Vector2, value: float, lit := false) -> void:
	if not numbers_on or num_pos.size() >= NUM_MAX or value < 1.0:
		return
	num_pos.append(at + Vector2(randf_range(-8, 8), -10))
	num_val.append(int(round(value)))
	num_age.append(0.0)
	num_col.append(Color("ffcf5a") if lit else Color("f4ead2"))


## A burst of square pixel bits in the enemy's colour.
func burst(at: Vector2, c: Color, n := 6) -> void:
	for i in n:
		if bit_pos.size() >= BIT_MAX:
			return
		bit_pos.append(at)
		bit_vel.append(Vector2.from_angle(randf() * TAU) * randf_range(60, 180) + Vector2(0, -80))
		bit_age.append(0.0)
		bit_col.append(c)


func step(dt: float) -> void:
	var i := 0
	while i < pos.size():
		age[i] += dt
		if age[i] >= LIFE:
			var last := pos.size() - 1
			pos[i] = pos[last]; age[i] = age[last]; size[i] = size[last]; col[i] = col[last]
			pos.resize(last); age.resize(last); size.resize(last); col.resize(last)
			continue
		i += 1
	i = 0
	while i < num_pos.size():
		num_age[i] += dt
		num_pos[i] = num_pos[i] + Vector2(0, -40.0 * dt)
		if num_age[i] >= NUM_LIFE:
			var last := num_pos.size() - 1
			num_pos[i] = num_pos[last]; num_val[i] = num_val[last]; num_age[i] = num_age[last]; num_col[i] = num_col[last]
			num_pos.resize(last); num_val.resize(last); num_age.resize(last); num_col.resize(last)
			continue
		i += 1
	i = 0
	while i < bit_pos.size():
		bit_age[i] += dt
		bit_vel[i] = bit_vel[i] + Vector2(0, 420.0 * dt)
		bit_pos[i] = bit_pos[i] + bit_vel[i] * dt
		if bit_age[i] >= BIT_LIFE:
			var last := bit_pos.size() - 1
			bit_pos[i] = bit_pos[last]; bit_vel[i] = bit_vel[last]; bit_age[i] = bit_age[last]; bit_col[i] = bit_col[last]
			bit_pos.resize(last); bit_vel.resize(last); bit_age.resize(last); bit_col.resize(last)
			continue
		i += 1
	queue_redraw()


func _draw() -> void:
	for i in pos.size():
		var k := age[i] / LIFE
		var c := col[i]
		c.a *= 1.0 - k
		var r := size[i] * (0.6 + k * 1.2)
		draw_arc(pos[i], r, 0.0, TAU, clampi(int(r / 5.0), 18, 96), c, 3.0 * (1.0 - k) + 1.0)
	for i in bit_pos.size():
		var c := bit_col[i]
		c.a = 1.0 - bit_age[i] / BIT_LIFE
		draw_rect(Rect2(bit_pos[i] - Vector2(3, 3), Vector2(6, 6)), c)
	for i in num_pos.size():
		var k := num_age[i] / NUM_LIFE
		var c := num_col[i]
		c.a = 1.0 - k * k
		var px := 20 if num_val[i] < 50 else 26
		var s := str(num_val[i])
		var p := num_pos[i] - Vector2(px * 0.3 * s.length(), 0)
		draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, c.a))
		draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
