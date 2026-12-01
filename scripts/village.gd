class_name Village
extends Control
## The village hub between runs: spend Embers to light houses (permanent bonuses), unlock and pick a
## hero, then PLAY. Everything is drawn here; taps are hit-tested against the rects below.

const BG := Color("0b0d1c")
const PANEL := Color(0.09, 0.08, 0.15, 0.96)
const EDGE := Color(1.0, 0.8, 0.45)
const TEXT := Color("f4ead2")
const DIM := Color(0.72, 0.7, 0.82)
const GOLD := Color("ffcf5a")
const SCENE_TOP := 84.0
const SCENE_H := 380.0

var font: Font
var toast := ""
var toast_t := 0.0
var flash_house := -1
var flash_t := 0.0
var _t := 0.0
var _stars := PackedVector2Array()


func _ready() -> void:
	font = ThemeDB.fallback_font
	Save.ensure()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 70:
		_stars.append(Vector2(rng.randf(), rng.randf() * 0.6))
	Sfx.music()


func _process(delta: float) -> void:
	_t += delta
	toast_t = maxf(0.0, toast_t - delta)
	flash_t = maxf(0.0, flash_t - delta)
	queue_redraw()


# ---------------------------------------------------------------- actions (also used by tests)

func buy_house(i: int) -> bool:
	var d: HouseDef = GameData.HOUSES[i]
	if Save.next_cost(d) < 0:
		_say("%s is fully lit" % d.name)
		return false
	if not Save.buy_house(d):
		_say("Not enough Embers")
		Sfx.play("deny")
		return false
	Sfx.play("brazier")
	flash_house = i
	flash_t = 0.8
	_say("%s Lv %d: %s" % [d.name, Save.house_level(d.id), d.desc])
	return true


func pick_hero(i: int) -> bool:
	var d: CharacterDef = GameData.HEROES[i]
	if Save.has_hero(d.id):
		Sfx.play("click")
		return Save.select_hero(d.id)
	if Save.buy_hero(d):
		_say("%s joins you" % d.name)
		Sfx.play("chest")
		return true
	_say("Not enough Embers")
	Sfx.play("deny")
	return false


func play() -> void:
	Sfx.play("click")
	get_tree().change_scene_to_file("res://main.tscn")


func _say(text: String) -> void:
	toast = text
	toast_t = 1.8


# ---------------------------------------------------------------- layout

func house_card_rect(i: int) -> Rect2:
	var top := SCENE_TOP + SCENE_H + 20.0
	var bottom := size.y - 326.0
	var h := minf(92.0, (bottom - top - 4 * 8.0) / 5.0)
	return Rect2(24, top + i * (h + 8.0), size.x - 48, h)


func hero_rect(i: int) -> Rect2:
	var w := (size.x - 48 - 2 * 14.0) / 3.0
	return Rect2(24 + i * (w + 14.0), size.y - 280.0, w, 140)


func play_rect() -> Rect2:
	return Rect2(size.x * 0.5 - 190, size.y - 116, 380, 88)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed:
		tap(e.position)
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_SPACE]:
		play()


func tap(p: Vector2) -> void:
	if play_rect().has_point(p):
		play()
		return
	for i in GameData.HOUSES.size():
		if house_card_rect(i).has_point(p):
			buy_house(i)
			return
	for i in GameData.HEROES.size():
		if hero_rect(i).has_point(p):
			pick_hero(i)
			return


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	_draw_scene()
	_text("WICKLIGHT", Vector2(24, 54), 40, GOLD)
	PixelArt.draw(self, "flask", Vector2(size.x - 170, 40), 3.0)
	_text("%d" % Save.embers(), Vector2(size.x - 148, 52), 34, GOLD)
	_text("EMBERS", Vector2(size.x - 148, 74), 16, DIM)
	for i in GameData.HOUSES.size():
		_draw_house_card(i)
	_text("HEROES", Vector2(24, size.y - 292), 22, DIM)
	for i in GameData.HEROES.size():
		_draw_hero(i)
	var pr := play_rect()
	var pulse := 0.85 + 0.15 * sin(_t * 3.0)
	draw_rect(pr, Color(GOLD.r, GOLD.g, GOLD.b, pulse))
	draw_rect(Rect2(pr.position + Vector2(4, 4), pr.size - Vector2(8, 8)), Color("e0a84f"))
	_text("ENTER THE NIGHT", pr.position + Vector2(0, 58), 34, Color("2a1d14"), pr.size.x)
	if toast_t > 0.0:
		var c := TEXT
		c.a = minf(1.0, toast_t * 2.0)
		draw_rect(Rect2(40, SCENE_TOP + 12, size.x - 80, 44), Color(0, 0, 0, 0.6 * c.a))
		_text(toast, Vector2(40, SCENE_TOP + 42), 22, c, size.x - 80)


## Night sky, hills and the row of houses; lit houses glow and show who lives there.
func _draw_scene() -> void:
	var top := SCENE_TOP
	var h := SCENE_H
	var bands := 12
	for b in bands:
		var k := float(b) / (bands - 1)
		draw_rect(Rect2(0, top + h * 0.7 * b / bands, size.x, h * 0.7 / bands + 1),
			Color("0b0d1c").lerp(Color("2b2350"), k))
	for s in _stars:
		var a := 0.5 + 0.5 * sin(_t * 2.0 + s.x * 40.0)
		draw_rect(Rect2(Vector2(s.x * size.x, top + s.y * h), Vector2(3, 3)), Color(0.8, 0.9, 1.0, a))
	draw_circle(Vector2(size.x - 120, top + 70), 30, Color("f1e4c4"))
	draw_circle(Vector2(size.x - 106, top + 62), 27, Color("1a1838"))
	var hill := PackedVector2Array([Vector2(0, top + h)])
	for x in range(0, int(size.x) + 40, 40):
		hill.append(Vector2(x, top + h * 0.62 + 14.0 * sin(x * 0.012) + 8.0 * sin(x * 0.031)))
	hill.append(Vector2(size.x, top + h))
	draw_colored_polygon(hill, Color("151a26"))
	draw_rect(Rect2(0, top + h * 0.86, size.x, h * 0.14), Color("1d2433"))
	# houses
	var n := GameData.HOUSES.size()
	var slot := (size.x - 24.0) / n
	var tex := PixelArt.tex("house")
	var sc := floorf(slot / tex.get_width())
	var base := top + h * 0.86
	for i in n:
		var d: HouseDef = GameData.HOUSES[i]
		var lv := Save.house_level(d.id)
		var cx := 12.0 + slot * (i + 0.5)
		var hs := Vector2(tex.get_width(), tex.get_height()) * sc
		var at := Vector2(cx, base - hs.y * 0.5 + sc)
		if lv > 0:
			var glow := 0.18 + 0.05 * lv + 0.04 * sin(_t * 2.0 + i)
			draw_circle(at + Vector2(0, hs.y * 0.15), hs.x * 0.55, Color(1.0, 0.75, 0.35, glow))
		if flash_house == i and flash_t > 0.0:
			draw_circle(at, hs.x * 0.7, Color(1.0, 0.9, 0.6, flash_t * 0.5))
		PixelArt.draw(self, "house", at, sc, d.roof * 2 + (0 if lv > 0 else 1))
		if lv > 0:
			PixelArt.draw(self, d.icon, Vector2(cx, base + 16), 2.0 if d.icon in ["smith", "healer"] else 2.0)
		# level pips
		for k in d.max_level:
			var pip := Rect2(cx - d.max_level * 6 + k * 12, base + 36, 8, 8)
			draw_rect(pip, GOLD if k < lv else Color(1, 1, 1, 0.15))
	# chosen hero on the path
	var hero := GameData.hero(Save.hero())
	PixelArt.draw(self, hero.sprite, Vector2(size.x * 0.5, top + h - 8), 3.0)


func _draw_house_card(i: int) -> void:
	var d: HouseDef = GameData.HOUSES[i]
	var r := house_card_rect(i)
	var lv := Save.house_level(d.id)
	var cost := Save.next_cost(d)
	var afford := cost >= 0 and Save.embers() >= cost
	draw_rect(r, PANEL)
	draw_rect(r, EDGE if afford else Color(1, 1, 1, 0.12), false, 2.0)
	var box := Rect2(r.position + Vector2(10, 10), Vector2(r.size.y - 20, r.size.y - 20))
	draw_rect(box, Color(1, 1, 1, 0.05))
	var it := PixelArt.tex(d.icon)
	var isc := maxf(1.0, floorf((box.size.x - 8) / maxf(it.get_width(), it.get_height())))
	PixelArt.draw(self, d.icon, box.get_center(), isc, 0, PixelArt.NORMAL, false,
		Color.WHITE if lv > 0 else Color(0.5, 0.5, 0.6))
	var tx := r.position.x + r.size.y + 4
	_text("%s  Lv %d/%d" % [d.name, lv, d.max_level], Vector2(tx, r.position.y + 34), 24,
		TEXT if lv > 0 else DIM)
	var now := _bonus_text(d, lv)
	var nxt := _bonus_text(d, lv + 1) if lv < d.max_level else ""
	_text(d.keeper + ":  " + (now if lv > 0 else "dark") + ("  >  " + nxt if nxt != "" else ""),
		Vector2(tx, r.position.y + 64), 18, DIM)
	# cost pill
	var pill := Rect2(r.end.x - 130, r.position.y + r.size.y * 0.5 - 22, 116, 44)
	if cost < 0:
		draw_rect(pill, Color(1, 1, 1, 0.08))
		_text("MAX", pill.position + Vector2(0, 30), 22, GOLD, pill.size.x)
	else:
		draw_rect(pill, Color(GOLD.r, GOLD.g, GOLD.b, 0.9) if afford else Color(1, 1, 1, 0.1))
		PixelArt.draw(self, "flask", pill.position + Vector2(24, 22), 2.0)
		_text("%d" % cost, pill.position + Vector2(42, 30), 22, Color("2a1d14") if afford else DIM)


func _bonus_text(d: HouseDef, lv: int) -> String:
	var v := d.per_level * lv
	match d.stat:
		"might": return "damage +%d%%" % roundi(v * 100)
		"max_hp": return "HP +%d" % roundi(v)
		"drain": return "lantern -%d%% drain" % roundi(v * 100)
		"magnet": return "pickup +%d%%" % roundi(v * 100)
		"embers": return "embers +%d%%" % roundi(v * 100)
	return ""


func _draw_hero(i: int) -> void:
	var d: CharacterDef = GameData.HEROES[i]
	var r := hero_rect(i)
	var owned := Save.has_hero(d.id)
	var chosen := Save.hero() == d.id
	draw_rect(r, PANEL)
	draw_rect(r, GOLD if chosen else Color(1, 1, 1, 0.15), false, 3.0 if chosen else 2.0)
	PixelArt.draw(self, d.sprite, r.position + Vector2(r.size.x * 0.5, 52), 3.0, 0, PixelArt.NORMAL, false,
		Color.WHITE if owned else Color(0.25, 0.25, 0.3))
	_text(d.name, r.position + Vector2(0, 112), 18, TEXT if owned else DIM, r.size.x)
	if owned:
		_text("CHOSEN" if chosen else "tap to choose", r.position + Vector2(0, 132), 14,
			GOLD if chosen else DIM, r.size.x)
	else:
		PixelArt.draw(self, "flask", r.position + Vector2(r.size.x * 0.5 - 30, 126), 1.5)
		_text("%d" % d.cost, r.position + Vector2(r.size.x * 0.5 - 18, 133), 18,
			GOLD if Save.embers() >= d.cost else DIM)


func _text(s: String, at: Vector2, px: int, col: Color, width := 0.0) -> void:
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_CENTER if width > 0.0 else HORIZONTAL_ALIGNMENT_LEFT,
		width if width > 0.0 else -1.0, px, col)
