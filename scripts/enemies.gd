class_name Enemies
extends Node2D
## Every enemy lives in parallel packed arrays (no node per enemy) plus a spatial hash grid,
## so hundreds can move, separate and be hit cheaply. Dead ones (hp <= 0) are removed in compact().
## Types come from GameData.ENEMIES (EnemyDef). Behaviours: chase, dash (wind up, then charge), boss.

enum B { CHASE, DASH, BOSS, SNUFF }

const CELL := 80.0               ## grid cell; any two touching enemies must be < CELL apart
const MAX_RADIUS := 46.0
const RELOCATE_DIST := 1500.0    ## enemies left this far behind reappear ahead of the player
const ELITE_SCALE := 1.4
const ELITE_HP := 12.0
const ELITE_XP := 8
const DASH_RANGE := 420.0
const DASH_WINDUP := 0.45
const DASH_TIME := 0.5
const DASH_MUL := 4.2
const SNUFF_SEEK := 1000.0       ## Snuffers notice lit braziers this far away
const SNUFF_REACH := 22.0
const EYE := Color("ffe9a8")
const GOLD := Color("ffd36b")

var defs: Array[EnemyDef] = []
var def_index := {}              ## id -> index into defs
var _beh := PackedByteArray()    ## behaviour per def
var _scale := PackedFloat32Array() ## sprite scale per def

var pos := PackedVector2Array()
var knock := PackedVector2Array()
var hp := PackedFloat32Array()
var max_hp := PackedFloat32Array()
var flash := PackedFloat32Array()
var radius := PackedFloat32Array()
var speed := PackedFloat32Array()
var def_i := PackedByteArray()
var elite := PackedByteArray()
var uid := PackedInt32Array()     ## stable id, so a piercing bolt never hits the same enemy twice
var ai_t := PackedFloat32Array()  ## behaviour timer
var ai_s := PackedByteArray()     ## behaviour state
var ai_v := PackedVector2Array()  ## dash direction
var variant := PackedByteArray()  ## colour variant (PixelArt.VARIANTS)

## Boss attacks raised during step(), handled by Main: [["burst" | "summon", position, def index]]
var requests: Array = []
## Called on every flashing hit as on_hit.call(position, damage, lit) (damage numbers, sounds).
var on_hit := Callable()

var _next_uid := 0
var _grid := {}                   ## Vector2i -> Array of indices (built at the start of step)
var _target := Vector2.ZERO
var _t := 0.0
var _light := 0.0               ## player light radius (from the last step)
var _lights: Array = []         ## other light circles [[position, radius]] (lit braziers)


func _init() -> void:
	for d in GameData.ENEMIES:
		def_index[d.id] = defs.size()
		defs.append(d)
		_beh.append({"chase": B.CHASE, "dash": B.DASH, "boss": B.BOSS, "snuff": B.SNUFF}[d.behavior])
		var g := PixelArt.rows(d.id)
		var size := maxf(g.size(), g[0].length()) + 2.0
		_scale.append(maxf(2.0, roundf(d.radius * 2.5 / size)))


func count() -> int:
	return pos.size()


func spawn(at: Vector2, id: String, base_hp: float, is_elite := false) -> int:
	var di: int = def_index[id]
	var d := defs[di]
	var h := base_hp * d.hp_mul * (ELITE_HP if is_elite else 1.0)
	pos.append(at)
	knock.append(Vector2.ZERO)
	hp.append(h)
	max_hp.append(h)
	flash.append(0.0)
	radius.append(d.radius * (ELITE_SCALE if is_elite else 1.0))
	speed.append(d.speed * randf_range(0.9, 1.1))
	def_i.append(di)
	elite.append(1 if is_elite else 0)
	uid.append(_next_uid)
	ai_t.append(d.attack_every if _beh[di] == B.BOSS else randf_range(1.5, 3.5))
	ai_s.append(0)
	ai_v.append(Vector2.ZERO)
	variant.append(randi() % PixelArt.variant_count(id))
	_next_uid += 1
	return pos.size() - 1


func is_boss(i: int) -> bool:
	return _beh[def_i[i]] == B.BOSS


## show_flash = false for constant damage (aura, fire pools) so the horde doesn't blink white.
func hit(i: int, damage: float, push: Vector2, show_flash := true) -> void:
	var lit := is_lit(i)
	if lit:
		damage *= GameData.LIT_DAMAGE_MUL
	hp[i] -= damage
	if show_flash:
		flash[i] = 0.1
		if on_hit.is_valid():
			on_hit.call(pos[i], damage, lit)
	var k := defs[def_i[i]].knockback * (0.4 if elite[i] else 1.0)
	if k > 0.0:
		knock[i] += push * k


## True if enemy i stands inside the player's light or any other light (a lit brazier).
func is_lit(i: int) -> bool:
	return _lit_at(pos[i])


## Speed multiplier from light: the slowest light the enemy stands in, or the dark-haste bonus.
func _speed_mul_at(p: Vector2) -> float:
	var m := INF
	if p.distance_squared_to(_target) < _light * _light:
		m = GameData.LIT_SPEED_MUL
	for l in _lights:
		if p.distance_squared_to(l[0]) < float(l[1]) * float(l[1]):
			m = minf(m, float(l[2]) if l.size() > 2 else GameData.LIT_SPEED_MUL)
	return GameData.DARK_SPEED_MUL if m == INF else m


func _lit_at(p: Vector2) -> bool:
	if p.distance_squared_to(_target) < _light * _light:
		return true
	for l in _lights:
		if p.distance_squared_to(l[0]) < float(l[1]) * float(l[1]):
			return true
	return false


## Chase the target, push apart from neighbours and from the player.
## Inside any light enemies slow down; in the dark they speed up.
## lights: other light circles [[pos, radius]]; fires: lit brazier positions (Snuffers go for them).
func step(dt: float, target: Vector2, player_radius: float, light_r := 0.0, lights: Array = [],
		fires := PackedVector2Array()) -> void:
	_light = light_r
	_lights = lights
	_t += dt
	_target = target
	_rebuild_grid()
	var decay := maxf(0.0, 1.0 - 9.0 * dt)
	for i in pos.size():
		var p := pos[i]
		var ri := radius[i]
		var to := target - p
		var d := to.length()
		if d > RELOCATE_DIST:
			pos[i] = target + to / d * (RELOCATE_DIST * 0.6)
			continue
		var dir := to / d if d > 0.5 else Vector2.ZERO
		var b := _beh[def_i[i]]
		if b == B.SNUFF:
			# head for the nearest lit brazier and smother it; with none, hunt the player
			var best := SNUFF_SEEK * SNUFF_SEEK
			for f in fires:
				var fd := p.distance_squared_to(f)
				if fd < best:
					best = fd
					dir = p.direction_to(f)
					if fd < (SNUFF_REACH + ri) * (SNUFF_REACH + ri):
						dir = Vector2.ZERO
		var v := dir * speed[i] * _speed_mul_at(p)
		if b == B.DASH:
			ai_t[i] -= dt
			match ai_s[i]:
				0:
					if ai_t[i] <= 0.0:
						if d < DASH_RANGE:
							ai_s[i] = 1
							ai_t[i] = DASH_WINDUP
						else:
							ai_t[i] = 0.5
				1:
					v = Vector2.ZERO
					if ai_t[i] <= 0.0:
						ai_s[i] = 2
						ai_t[i] = DASH_TIME
						ai_v[i] = dir
				2:
					v = ai_v[i] * speed[i] * DASH_MUL
					if ai_t[i] <= 0.0:
						ai_s[i] = 0
						ai_t[i] = randf_range(2.5, 4.0)
		elif b == B.BOSS:
			ai_t[i] -= dt
			if ai_t[i] <= 0.0:
				ai_t[i] = defs[def_i[i]].attack_every
				ai_s[i] = (ai_s[i] + 1) % 2
				requests.append(["burst" if ai_s[i] == 1 else "summon", p, def_i[i]])
		var push := Vector2.ZERO
		if b != B.BOSS:
			var c := _cell(p)
			for cx in range(c.x - 1, c.x + 2):
				for cy in range(c.y - 1, c.y + 2):
					var bucket = _grid.get(Vector2i(cx, cy))
					if bucket == null:
						continue
					for j in bucket:
						if j == i:
							continue
						var off := p - pos[j]
						var rr := ri + radius[j]
						var dd := off.length_squared()
						if dd < rr * rr and dd > 0.0001:
							var dist := sqrt(dd)
							push += off * ((rr - dist) / dist)
		# keep a ring around the player, with slight overlap so contact still registers
		var min_d := (ri + player_radius) * 0.8
		if d < min_d and d > 0.01:
			push -= to * ((min_d - d) / d)
		var kb := knock[i]
		pos[i] = p + (v + kb) * dt + push * 0.3
		knock[i] = kb * decay
		if flash[i] > 0.0:
			flash[i] -= dt
	queue_redraw()


## Indices of enemies overlapping a circle. Uses the grid from the last step().
func query(center: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var reach := r + MAX_RADIUS + 8.0
	var lo := _cell(center - Vector2(reach, reach))
	var hi := _cell(center + Vector2(reach, reach))
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			var bucket = _grid.get(Vector2i(cx, cy))
			if bucket == null:
				continue
			for j in bucket:
				if j >= pos.size():
					continue
				var rr := r + radius[j]
				if center.distance_squared_to(pos[j]) < rr * rr:
					out.append(j)
	return out


## Highest contact-damage multiplier among enemies touching the circle (0 = none touching).
func contact_mul(center: Vector2, r: float) -> float:
	var best := 0.0
	for j in query(center, r):
		var m := defs[def_i[j]].damage_mul * (1.5 if elite[j] else 1.0)
		best = maxf(best, m)
	return best


## Index of the nearest living enemy within max_dist, or -1.
func nearest(from: Vector2, max_dist: float) -> int:
	var best := -1
	var best_d := max_dist * max_dist
	for i in pos.size():
		if hp[i] <= 0.0:
			continue
		var d := from.distance_squared_to(pos[i])
		if d < best_d:
			best_d = d
			best = i
	return best


## Up to n distinct random living enemies within max_dist.
func random_near(from: Vector2, max_dist: float, n: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var cand := PackedInt32Array()
	var md := max_dist * max_dist
	for i in pos.size():
		if hp[i] > 0.0 and from.distance_squared_to(pos[i]) < md:
			cand.append(i)
	if cand.size() <= n:
		return cand
	for k in n:
		var j := rng.randi_range(k, cand.size() - 1)
		var tmp := cand[k]
		cand[k] = cand[j]
		cand[j] = tmp
	return cand.slice(0, n)


## Index of the first living boss, or -1.
func boss_index() -> int:
	for i in pos.size():
		if _beh[def_i[i]] == B.BOSS:
			return i
	return -1


## Remove dead enemies. Returns [[position, xp, def index, elite, boss], ...].
func compact() -> Array:
	var dead := []
	var w := 0
	var n := pos.size()
	for i in n:
		if hp[i] <= 0.0:
			var d := defs[def_i[i]]
			dead.append([pos[i], d.xp * (ELITE_XP if elite[i] else 1), def_i[i], elite[i] == 1,
				_beh[def_i[i]] == B.BOSS])
			continue
		if w != i:
			pos[w] = pos[i]; knock[w] = knock[i]; hp[w] = hp[i]; max_hp[w] = max_hp[i]
			flash[w] = flash[i]; radius[w] = radius[i]; speed[w] = speed[i]; def_i[w] = def_i[i]
			elite[w] = elite[i]; uid[w] = uid[i]; ai_t[w] = ai_t[i]; ai_s[w] = ai_s[i]; ai_v[w] = ai_v[i]
			variant[w] = variant[i]
		w += 1
	if w != n:
		pos.resize(w); knock.resize(w); hp.resize(w); max_hp.resize(w); flash.resize(w)
		radius.resize(w); speed.resize(w); def_i.resize(w); elite.resize(w); uid.resize(w)
		ai_t.resize(w); ai_s.resize(w); ai_v.resize(w); variant.resize(w)
	return dead


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func _rebuild_grid() -> void:
	_grid.clear()
	for i in pos.size():
		var c := _cell(pos[i])
		var bucket = _grid.get(c)
		if bucket == null:
			_grid[c] = [i]
		else:
			bucket.append(i)


## Eyes of enemies beyond the light, drawn by a node above the darkness layer.
func draw_eyes(c: CanvasItem) -> void:
	var pulse := Color(1, 1, 1, 0.7 + 0.3 * sin(_t * 3.0))
	for i in pos.size():
		if is_lit(i):
			continue
		var d := defs[def_i[i]]
		PixelArt.draw(c, d.id, _sprite_pos(i), _sprite_scale(i), variant[i], PixelArt.GLOW,
			_target.x < pos[i].x, pulse)


## Sprite scale (screen px per sprite px) for enemy i: whole pixels, elites a bit bigger.
func _sprite_scale(i: int) -> float:
	var s: float = _scale[def_i[i]]
	return s * (ELITE_SCALE if elite[i] else 1.0)


## Sprite centre for enemy i, with a little bob so the horde feels alive.
func _sprite_pos(i: int) -> Vector2:
	return pos[i] + Vector2(0, sin(_t * 7.0 + uid[i]) * 1.5 - radius[i] * 0.15)


func _draw() -> void:
	for i in pos.size():
		var d := defs[def_i[i]]
		var p := pos[i]
		var r := radius[i]
		var lit := flash[i] > 0.0
		var b := _beh[def_i[i]]
		if elite[i]:
			draw_circle(p, r + 6.0, Color(1.0, 0.8, 0.3, 0.30 + 0.15 * sin(_t * 8.0)))
		if b == B.BOSS:
			draw_arc(p, r + 12.0 + 3.0 * sin(_t * 3.0), 0.0, TAU, 48, Color(1.0, 0.3, 0.4, 0.6), 3.0)
		if b == B.DASH and ai_s[i] == 1 and fmod(_t, 0.12) < 0.06:
			lit = true
		draw_circle(p + Vector2(0, r * 0.75), r * 0.8, Color(0, 0, 0, 0.25))     # shadow
		PixelArt.draw(self, d.id, _sprite_pos(i), _sprite_scale(i), variant[i],
			PixelArt.FLASH if lit else PixelArt.NORMAL, _target.x < p.x)
