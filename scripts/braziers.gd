class_name Braziers
extends Node2D
## Old braziers scattered over the endless map. Stand on an unlit one to light it; while it burns it:
## - casts its own light (enemies inside count as lit: slower, take more damage),
## - refuels your lantern while you stand in its light,
## - shoots fire bolts at enemies in its light.
## Snuffers (enemy) smother lit braziers. A burnt-out or snuffed brazier can be lit again.
## Each brazier burns one of five fire colours (its ember shows the colour before you light it),
## each with a small extra buff while you stand in its light — see FIRES.
##
## Positions come from hashing map cells (with a per-run salt), so the map needs no storage;
## only braziers you touched keep state in `state`.

const CELL := 900.0              ## one candidate brazier per cell
const CHANCE := 55               ## % of cells that hold a brazier
const ACTIVE_RANGE := 1400.0     ## braziers farther than this from the player are not simulated
const LIGHT_R := 150.0
const USE_R := 46.0              ## stand this close to light it
const LIGHT_TIME := 1.5          ## seconds standing still on it to light it
const BURN := 30.0               ## seconds a lit brazier burns
const REFUEL := 1.5              ## lantern fuel per second while standing in its light
const TURRET_CD := 1.1
const TURRET_RANGE := 150.0
const SNUFF_RATE := 6.0          ## burn seconds removed per second per Snuffer touching it
const SNUFF_TOUCH := 40.0
const LURE := 8                  ## lighting one draws this many enemies out of the dark
const LURE_DIST := 380.0
const START_POS := Vector2(0, -260)   ## one brazier always waits near the start

enum { EMBER, VERDANT, FROST, BLAZE, MOON }
## Fire colours, in PixelArt.VARIANTS["brazier"] order. weight = % chance.
const FIRES := [
	{"name": "Ember Fire", "buff": "Refuels your lantern twice as fast", "color": Color("ffcf5a"), "weight": 36},
	{"name": "Verdant Fire", "buff": "Heals 2 HP per second", "color": Color("5fe08a"), "weight": 16},
	{"name": "Frost Fire", "buff": "Enemies in its light crawl", "color": Color("6fb8ff"), "weight": 16},
	{"name": "Blaze Fire", "buff": "Its turret fires twice as fast, +50% damage", "color": Color("ff5a4a"), "weight": 16},
	{"name": "Moon Fire", "buff": "Pickup range x2.5", "color": Color("b98cff"), "weight": 16},
]
const VERDANT_HEAL := 2.0
const FROST_SLOW := 0.6          ## extra speed multiplier on top of the normal lit slow
const MOON_MAGNET := 2.5

var salt := 0
var state := {}                  ## Vector2i cell -> {"lit": bool, "burn": float, "prog": float, "cd": float}
var lit_total := 0               ## braziers lit this run
var _t := 0.0
var _near: Array = []            ## [[cell, pos]] within ACTIVE_RANGE, refreshed each step
var _snuffer := -1


func setup(run_salt: int) -> void:
	salt = run_salt


## Brazier position in a cell, or null if the cell has none.
func pos_of(cell: Vector2i):
	if cell == Vector2i.ZERO:
		return START_POS
	if absi(cell.x) <= 1 and absi(cell.y) <= 1:
		return null                  # keep the start area to the one brazier
	var h := _hash(cell.x, cell.y)
	if h % 100 >= CHANCE:
		return null
	var jitter := Vector2((h >> 8) & 255, (h >> 16) & 255) / 255.0 * (CELL * 0.6) + Vector2.ONE * CELL * 0.2
	return Vector2(cell) * CELL + jitter


## [[cell, pos], ...] for braziers within r of center.
func near(center: Vector2, r: float) -> Array:
	var out := []
	var lo := Vector2i(floori((center.x - r) / CELL), floori((center.y - r) / CELL))
	var hi := Vector2i(floori((center.x + r) / CELL), floori((center.y + r) / CELL))
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			var c := Vector2i(cx, cy)
			var p = pos_of(c)
			if p != null and center.distance_to(p) <= r:
				out.append([c, p])
	return out


## Fire colour of the brazier in a cell (the start brazier is always Ember).
func fire_of(cell: Vector2i) -> int:
	if cell == Vector2i.ZERO:
		return EMBER
	var roll := (_hash(cell.x + 7919, cell.y - 104729) >> 4) % 100
	for k in FIRES.size():
		roll -= int(FIRES[k]["weight"])
		if roll < 0:
			return k
	return EMBER


func info(cell: Vector2i) -> Dictionary:
	if not state.has(cell):
		state[cell] = {"lit": false, "burn": 0.0, "prog": 0.0, "cd": 0.0}
	return state[cell]


func is_lit(cell: Vector2i) -> bool:
	return state.has(cell) and state[cell]["lit"]


## Light circles of lit braziers near the player: [[pos, radius, enemy speed multiplier], ...]
func lit_lights() -> Array:
	var out := []
	for n in _near:
		if is_lit(n[0]):
			var slow := GameData.LIT_SPEED_MUL * (FROST_SLOW if fire_of(n[0]) == FROST else 1.0)
			out.append([n[1], LIGHT_R, slow])
	return out


func lit_positions() -> PackedVector2Array:
	var out := PackedVector2Array()
	for n in _near:
		if is_lit(n[0]):
			out.append(n[1])
	return out


## Nearest unlit brazier position within r (for the HUD arrow), or null.
func nearest_unlit(center: Vector2, r := 2200.0):
	var best = null
	var best_d := INF
	for n in near(center, r):
		if not is_lit(n[0]):
			var d: float = center.distance_to(n[1])
			if d < best_d:
				best_d = d
				best = n[1]
	return best


func step(dt: float, main: Main) -> void:
	_t += dt
	if _snuffer < 0:
		_snuffer = main.enemies.def_index.get("snuffer", -1)
	_near = near(main.p_pos, ACTIVE_RANGE)
	var en := main.enemies
	for n in _near:
		var cell: Vector2i = n[0]
		var p: Vector2 = n[1]
		var b := info(cell)
		var d := main.p_pos.distance_to(p)
		if not b["lit"]:
			if d <= USE_R:
				b["prog"] += dt
				if b["prog"] >= LIGHT_TIME:
					b["lit"] = true
					b["burn"] = BURN
					b["prog"] = 0.0
					b["cd"] = 0.3
					lit_total += 1
					var fc: Color = FIRES[fire_of(cell)]["color"]
					main.fx.ring(p, 60.0, fc)
					main.fx.ring(p, LIGHT_R * 0.7, fc.lerp(Color.WHITE, 0.4))
					main.show_banner(FIRES[fire_of(cell)]["name"].to_upper() + " LIT", fc, 2.0)
					Sfx.play("brazier")
					main.shake(0.15)
					_lure(main, p)
			else:
				b["prog"] = maxf(0.0, b["prog"] - dt * 2.0)
			continue
		# burning
		b["burn"] -= dt
		if _snuffer >= 0:
			for j in en.query(p, SNUFF_TOUCH):
				if en.def_i[j] == _snuffer:
					b["burn"] -= SNUFF_RATE * dt
		var fire := fire_of(cell)
		if d <= LIGHT_R:
			main.add_fuel(REFUEL * dt * (2.0 if fire == EMBER else 1.0))
			main.fire_buff = fire
			match fire:
				VERDANT: main.heal(VERDANT_HEAL * dt)
				MOON: main.magnet_mul = MOON_MAGNET
		b["cd"] -= dt
		if b["cd"] <= 0.0:
			var target := en.nearest(p, TURRET_RANGE)
			if target >= 0:
				var aim := p.direction_to(en.pos[target])
				var blaze := fire == BLAZE
				main.shots.fire(p + aim * 14.0 + Vector2(0, -16), aim, 480.0,
					(5.0 + 1.5 * main.level) * (1.5 if blaze else 1.0), 1, Shots.BOLT, 6.0, FIRES[fire]["color"])
				b["cd"] = TURRET_CD * (0.5 if blaze else 1.0)
			else:
				b["cd"] = 0.2
		if b["burn"] <= 0.0:
			b["lit"] = false
			b["burn"] = 0.0
			main.fx.ring(p, 40.0, Color(0.6, 0.6, 0.7, 0.8))
	queue_redraw()


## Light draws attention: a pack comes out of the dark toward a freshly lit brazier
## (Snuffers among them once they appear in the waves).
func _lure(main: Main, p: Vector2) -> void:
	for k in LURE:
		var kind := "shade"
		if main.t > 150.0 and k % 3 == 0:
			kind = "snuffer"
		elif main.t > 210.0 and k % 3 == 1:
			kind = "stalker"
		var at := p + Vector2.from_angle(main.rng.randf() * TAU) * LURE_DIST
		if main.enemies.count() < GameData.MAX_ENEMIES:
			main.enemies.spawn(at, kind, GameData.enemy_hp(main.t))


static func _hash_raw(x: int, y: int, s: int) -> int:
	var h := x * 374761393 + y * 668265263 + s * 1442695041
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


func _hash(x: int, y: int) -> int:
	return _hash_raw(x, y, salt)


## A faint ember on unlit braziers (in its fire colour), drawn above the darkness so they can be found at night.
func draw_embers(c: CanvasItem) -> void:
	for n in _near:
		if not is_lit(n[0]):
			var p: Vector2 = n[1]
			var col: Color = FIRES[fire_of(n[0])]["color"]
			col.a = 0.55 + 0.3 * sin(_t * 2.5 + p.x)
			c.draw_circle(p + Vector2(0, -14), 4.0, col)


func _draw() -> void:
	for n in _near:
		var cell: Vector2i = n[0]
		var p: Vector2 = n[1]
		var lit := is_lit(cell)
		var fire := fire_of(cell)
		var fc: Color = FIRES[fire]["color"]
		var b: Dictionary = state.get(cell, {"prog": 0.0, "burn": 0.0})
		if lit:
			var k: float = b["burn"] / BURN
			draw_circle(p, LIGHT_R, Color(fc.r, fc.g, fc.b, 0.07))
			draw_arc(p, LIGHT_R, 0.0, TAU, 64, Color(fc.r, fc.g, fc.b, 0.25), 2.0)
			draw_arc(p + Vector2(0, 6), 28.0, -PI / 2, -PI / 2 + TAU * k, 32, Color(fc.r, fc.g, fc.b, 0.8), 3.0)
			var f := 1.0 + 0.15 * sin(_t * 14.0 + p.x)
			draw_circle(p + Vector2(0, -16), 18.0 * f, Color(fc.r, fc.g, fc.b, 0.3))
			PixelArt.draw(self, "brazier", p, 3.0, fire)
		else:
			draw_circle(p + Vector2(0, 16), 14.0, Color(0, 0, 0, 0.3))
			PixelArt.draw(self, "brazier_off", p + Vector2(0, 7), 3.0)
			draw_arc(p, USE_R, 0.0, TAU, 32, Color(fc.r, fc.g, fc.b, 0.15 + 0.08 * sin(_t * 3.0)), 2.0)
			if b["prog"] > 0.0:
				draw_arc(p, USE_R, -PI / 2, -PI / 2 + TAU * b["prog"] / LIGHT_TIME, 32, fc, 5.0)
