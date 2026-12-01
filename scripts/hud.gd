extends Control
## Screen-space drawing: XP bar, timer, joystick, level-up cards and the end screen.

const XP_COL := Color("5fd4ff")
const PANEL := Color(0.09, 0.08, 0.15, 0.96)
const EDGE := Color(1.0, 0.8, 0.45)
const TEXT := Color("f4ead2")
const DIM := Color(0.75, 0.72, 0.85)

@onready var main: Main = owner
var font: Font
var _xp_shown := 0.0             ## XP bar fill, eased toward the real value


func _ready() -> void:
	font = ThemeDB.fallback_font


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var s := size
	# xp bar
	draw_rect(Rect2(0, 0, s.x, 16), Color(0, 0, 0, 0.7))
	var xp_k := float(main.xp) / main.xp_next
	_xp_shown = xp_k if xp_k < _xp_shown else lerpf(_xp_shown, xp_k, 0.2)
	draw_rect(Rect2(0, 0, s.x * _xp_shown, 16), XP_COL)
	_text("LV %d" % main.level, Vector2(18, 52), 28, TEXT)
	var left := maxf(0.0, GameData.RUN_TIME - main.t)
	_text("%d:%02d" % [int(left) / 60, int(left) % 60], Vector2(0, 60), 38, TEXT, s.x)
	_text("%d" % main.kills, Vector2(s.x - 18, 52), 28, DIM, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_inventory(s)
	_draw_fuel()
	_draw_brazier_arrow(s)
	if main.state == Main.State.PLAY:
		_draw_flare_button()
		_draw_pause_button()
	_draw_boss(s)
	if main.banner_t > 0.0 and main.state == Main.State.PLAY:
		var a := clampf(main.banner_t * 2.0, 0.0, 1.0)
		var c: Color = main.banner_col
		c.a = a
		_text(main.banner, Vector2(0, s.y * 0.24), 36, c, s.x)

	if main.joy_active:
		draw_arc(main.joy_origin, Main.JOY_R, 0.0, TAU, 40, Color(1, 1, 1, 0.25), 4.0)
		draw_circle(main.joy_origin + main.joy_vec.limit_length(1.0) * Main.JOY_R, 36.0, Color(1, 1, 1, 0.3))

	match main.state:
		Main.State.LEVELUP: _draw_levelup(s)
		Main.State.OVER: _draw_end(s, "THE LIGHT GOES OUT", Color("ff7a7a"))
		Main.State.WON: _draw_end(s, "DAWN BREAKS", Color("ffd36b"))
		Main.State.PAUSED: _draw_pause(s)


## Rect of choice card i (also used for tap hit-testing by Main).
func card_rect(i: int) -> Rect2:
	var n := maxi(1, main.choices.size())
	var w := minf(size.x - 64.0, 620.0)
	var h := 150.0
	var gap := 26.0
	var y0 := size.y * 0.5 - (n * h + (n - 1) * gap) * 0.5 + 50.0
	return Rect2((size.x - w) * 0.5, y0 + i * (h + gap), w, h)


func card_at(p: Vector2) -> int:
	for i in main.choices.size():
		if card_rect(i).has_point(p):
			return i
	return -1


func _draw_levelup(s: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.6))
	var top := card_rect(0).position.y
	_text("LEVEL UP", Vector2(0, top - 70), 54, EDGE, s.x)
	_text("choose one", Vector2(0, top - 28), 26, DIM, s.x)
	for i in main.choices.size():
		var info: Dictionary = main.describe_choice(main.choices[i])
		# cards slide in one after another
		var k := clampf((main.levelup_age - i * 0.07) / 0.25, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)
		var r := card_rect(i)
		r.position.x += (1.0 - k) * s.x * 0.7
		var col: Color = info["color"]
		draw_rect(r, PANEL)
		draw_rect(Rect2(r.position, Vector2(10, r.size.y)), col)
		draw_rect(r, EDGE, false, 3.0)
		# item picture
		var box := Rect2(r.position + Vector2(26, 23), Vector2(104, 104))
		draw_rect(box, Color(col.r, col.g, col.b, 0.14))
		draw_rect(box, Color(col.r, col.g, col.b, 0.5), false, 2.0)
		_icon(info["icon"], box.get_center(), 84.0)
		var tx := 152.0
		_text(info["name"], r.position + Vector2(tx, 58), 32, col.lerp(TEXT, 0.4))
		_text(info["tag"], r.position + Vector2(r.size.x - 24, 32), 20, EDGE, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(info["desc"], r.position + Vector2(tx, 106), 22, DIM)
		_text("%d" % (i + 1), r.position + Vector2(r.size.x - 24, r.size.y - 16), 18,
			Color(1, 1, 1, 0.25), 0.0, HORIZONTAL_ALIGNMENT_RIGHT)


## Draw a PixelArt icon centred at `at`, fitted into a `fit` px square with whole-pixel scaling.
func _icon(name: String, at: Vector2, fit: float, modulate := Color.WHITE) -> void:
	if name == "" or not PixelArt.has(name):
		return
	var t := PixelArt.tex(name)
	var sc := maxf(1.0, floorf(fit / maxf(t.get_width(), t.get_height())))
	PixelArt.draw(self, name, at, sc, 0, PixelArt.NORMAL, false, modulate)


## Weapon slots (icon + level) and passive slots (icon + level) in the top-left corner.
func _draw_inventory(s: Vector2) -> void:
	var x := 18.0
	var y := 72.0
	for w in main.weapons.list:
		var col: Color = w.def.color
		var cell := Rect2(x, y, 44, 44)
		draw_rect(cell, Color(0, 0, 0, 0.6))
		draw_rect(cell, Color(col.r, col.g, col.b, 0.7) if not w.is_evolved() else Color("ffd36b"), false, 2.0)
		_icon(w.def.icon, cell.get_center(), 36.0)
		if w.is_evolved():
			_text("*", Vector2(x + 30, y + 16), 22, Color("ffd36b"))
		else:
			draw_rect(Rect2(x + 28, y + 30, 16, 14), Color(0, 0, 0, 0.75))
			_text("%d" % w.level, Vector2(x + 28, y + 42), 14, TEXT, 16.0)
		x += 50.0
	x = 18.0
	y += 52.0
	for id in main.passives:
		var d := GameData.passive(id)
		var cell := Rect2(x, y, 32, 32)
		draw_rect(cell, Color(0, 0, 0, 0.55))
		draw_rect(cell, Color(d.color.r, d.color.g, d.color.b, 0.6), false, 2.0)
		_icon(d.icon, cell.get_center(), 26.0)
		_text("%d" % main.passives[id], Vector2(x + 20, y + 32), 14, TEXT)
		x += 38.0


const FUEL_COL := Color("ffcf5a")
const FLARE_R := 66.0


## Lantern fuel gauge under the inventory. Blinks when low, turns blue when empty.
func _draw_fuel() -> void:
	var at := Vector2(18, 168)
	var w := 240.0
	var k: float = main.fuel / GameData.FUEL_MAX
	var t := Time.get_ticks_msec() / 1000.0
	# little lantern icon
	draw_rect(Rect2(at + Vector2(7, -2), Vector2(6, 5)), Color("9a6a2f"))
	draw_circle(at + Vector2(10, 12), 10.0, Color("6b6f80"))
	draw_circle(at + Vector2(10, 12), 6.5, FUEL_COL if k > 0.0 else Color("7ec8ff"))
	var bar := Rect2(at + Vector2(28, 4), Vector2(w, 16))
	draw_rect(bar, Color(0, 0, 0, 0.7))
	var col := FUEL_COL
	if k <= 0.0:
		col = Color("7ec8ff")
	elif k < 0.25 and fmod(t, 0.6) < 0.3:
		col = Color("ff6b6b")
	draw_rect(Rect2(bar.position + Vector2(2, 2), Vector2((w - 4) * k, 12)), col)
	# flare cost tick
	var tick := bar.position.x + 2 + (w - 4) * GameData.FLARE_COST / GameData.FUEL_MAX
	draw_line(Vector2(tick, bar.position.y), Vector2(tick, bar.end.y), Color(1, 1, 1, 0.5), 2.0)
	if k <= 0.0:
		_text("COLD", bar.position + Vector2(w + 10, 15), 20, Color("7ec8ff"))
	# the buff of the brazier you stand in
	if main.fire_buff >= 0:
		var f: Dictionary = Braziers.FIRES[main.fire_buff]
		var fc: Color = f["color"]
		draw_circle(at + Vector2(10, 44), 8.0, fc)
		_text(f["name"] + ": " + f["buff"], at + Vector2(28, 51), 20, fc)


## Arrow at the screen edge toward the nearest unlit brazier, when it is off screen.
func _draw_brazier_arrow(s: Vector2) -> void:
	if main.state != Main.State.PLAY:
		return
	var target = main.braziers.nearest_unlit(main.p_pos)
	if target == null:
		return
	var off: Vector2 = target - main.p_pos
	var half := s * 0.5 - Vector2(48, 48)
	if absf(off.x) < half.x and absf(off.y) < half.y:
		return
	var k := minf(half.x / maxf(absf(off.x), 0.001), half.y / maxf(absf(off.y), 0.001))
	var at := s * 0.5 + off * k
	at.y = clampf(at.y, 250.0, s.y - 130.0)     # keep clear of the HUD at the top and the boss bar
	var dir := off.normalized()
	var side := dir.orthogonal()
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006)
	draw_colored_polygon(PackedVector2Array([at + dir * 18.0, at - dir * 10.0 + side * 13.0,
		at - dir * 10.0 - side * 13.0]), Color(1.0, 0.65, 0.25, pulse))
	_text("%dm" % int(off.length() / 60.0), at - dir * 34.0 + Vector2(-40, 8), 18, Color(1.0, 0.8, 0.5, pulse), 80.0)


func pause_center() -> Vector2:
	return Vector2(size.x - 40.0, 96.0)


func pause_hit(p: Vector2) -> bool:
	return p.distance_to(pause_center()) <= 34.0


func _draw_pause_button() -> void:
	var c := pause_center()
	draw_circle(c, 24.0, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(c + Vector2(-8, -9), Vector2(6, 18)), TEXT)
	draw_rect(Rect2(c + Vector2(2, -9), Vector2(6, 18)), TEXT)


func pause_option_rect(i: int) -> Rect2:
	var w := minf(size.x - 120.0, 480.0)
	var h := 72.0
	var top := size.y * 0.5 - (Main.PAUSE_OPTIONS.size() * (h + 14.0)) * 0.5 + 40.0
	return Rect2((size.x - w) * 0.5, top + i * (h + 14.0), w, h)


func pause_option_at(p: Vector2) -> int:
	for i in Main.PAUSE_OPTIONS.size():
		if pause_option_rect(i).has_point(p):
			return i
	return -1


func _draw_pause(s: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.7))
	_text("PAUSED", Vector2(0, pause_option_rect(0).position.y - 40), 54, EDGE, s.x)
	var labels := {"resume": "Resume", "sfx": "Sound", "music": "Music", "numbers": "Damage numbers",
		"shake": "Screen shake", "quit": "Leave the night"}
	for i in Main.PAUSE_OPTIONS.size():
		var id: String = Main.PAUSE_OPTIONS[i]
		var r := pause_option_rect(i)
		var main_btn := id == "resume"
		draw_rect(r, Color(1.0, 0.8, 0.4, 0.9) if main_btn else PANEL)
		draw_rect(r, EDGE if main_btn else Color(1, 1, 1, 0.15), false, 2.0)
		var label: String = labels[id]
		if id in ["sfx", "music", "numbers", "shake"]:
			var on := Save.setting(id)
			_text(label, r.position + Vector2(28, 46), 28, TEXT)
			var pill := Rect2(r.end.x - 108, r.position.y + 18, 84, 36)
			draw_rect(pill, Color("5fe08a") if on else Color(1, 1, 1, 0.12))
			_text("ON" if on else "OFF", pill.position + Vector2(0, 27), 22, Color("10241a") if on else DIM, pill.size.x)
		elif id == "quit":
			_text(label, r.position + Vector2(0, 38), 28, Color("ff9a8a"), r.size.x)
			_text("keeps the Embers earned so far", r.position + Vector2(0, 62), 16, DIM, r.size.x)
		else:
			_text(label, r.position + Vector2(0, 47), 32, Color("2a1d14"), r.size.x)


func flare_center() -> Vector2:
	return Vector2(size.x - 104.0, size.y - 190.0)


## Tap target for the flare button (a bit larger than drawn, for thumbs).
func flare_hit(p: Vector2) -> bool:
	return p.distance_to(flare_center()) <= FLARE_R + 14.0


func _draw_flare_button() -> void:
	var c := flare_center()
	var ready: bool = main.can_flare()
	draw_circle(c, FLARE_R, Color(0, 0, 0, 0.55))
	if ready:
		draw_circle(c, FLARE_R - 6, Color(1.0, 0.8, 0.35, 0.85))
		draw_circle(c, FLARE_R - 20, Color(1.0, 0.95, 0.75, 0.9))
	else:
		draw_circle(c, FLARE_R - 6, Color(0.35, 0.33, 0.4, 0.7))
		if main.flare_cd > 0.0:
			var k: float = main.flare_cd / GameData.FLARE_COOLDOWN
			draw_arc(c, FLARE_R - 3, -PI / 2, -PI / 2 + TAU * k, 32, EDGE, 5.0)
	draw_arc(c, FLARE_R, 0.0, TAU, 40, EDGE if ready else Color(1, 1, 1, 0.3), 3.0)
	_text("FLARE", c + Vector2(-FLARE_R, 6), 22, Color("2a1d14") if ready else DIM, FLARE_R * 2)
	_text("-%d" % GameData.FLARE_COST, c + Vector2(-FLARE_R, 32), 18, Color("2a1d14") if ready else DIM, FLARE_R * 2)


func _draw_boss(s: Vector2) -> void:
	var b: int = main.enemies.boss_index()
	if b < 0:
		return
	var d: EnemyDef = main.enemies.defs[main.enemies.def_i[b]]
	var w := s.x - 120.0
	var r := Rect2(60, s.y - 70, w, 18)
	draw_rect(r, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2((w - 4) * clampf(main.enemies.hp[b] / main.enemies.max_hp[b], 0, 1), 14)),
		Color("ff4d6d"))
	_text(d.name, Vector2(0, s.y - 80), 24, Color("ffb3c1"), s.x)


func _draw_end(s: Vector2, title: String, col: Color) -> void:
	draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.75))
	var y := s.y * 0.3
	_text(title, Vector2(0, y), 50, col, s.x)
	var lived := minf(main.t, GameData.RUN_TIME)
	_text("Survived %d:%02d" % [int(lived) / 60, int(lived) % 60], Vector2(0, y + 76), 32, TEXT, s.x)
	_text("Level %d    Defeated %d" % [main.level, main.kills], Vector2(0, y + 120), 26, DIM, s.x)
	# embers for the village
	var ey := y + 200
	PixelArt.draw(self, "flask", Vector2(s.x * 0.5 - 110, ey - 12), 4.0)
	_text("+%d EMBERS" % main.embers_gained, Vector2(s.x * 0.5 - 76, ey), 40, Color("ffcf5a"))
	var parts: Dictionary = main.embers_parts
	var lines := []
	for k in ["kills", "time", "braziers", "bosses", "dawn"]:
		if int(parts.get(k, 0)) > 0:
			lines.append("%s +%d" % [k, int(parts[k])])
	_text("   ".join(lines), Vector2(0, ey + 42), 20, DIM, s.x)
	if Save.bonus("embers") > 0.0:
		_text("Market bonus +%d%%" % roundi(Save.bonus("embers") * 100), Vector2(0, ey + 70), 20, DIM, s.x)
	_text("You have %d Embers" % Save.embers(), Vector2(0, ey + 110), 24, TEXT, s.x)
	if main.ui_lock <= 0.0:
		_text("Tap to return to the village", Vector2(0, ey + 200), 30, EDGE, s.x)


func _text(str: String, at: Vector2, px: int, col: Color, width := 0.0,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if width > 0.0:
		align = HORIZONTAL_ALIGNMENT_CENTER
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		# right-align against `at.x`
		var w := font.get_string_size(str, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		at.x -= w
		align = HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, at, str, align, width if width > 0.0 else -1.0, px, col)
