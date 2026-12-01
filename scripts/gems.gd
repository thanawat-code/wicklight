class_name Gems
extends Node2D
## Pickups: XP shards plus special items (chest, food, vacuum).
## Inside the magnet range they fly to the player, speeding up. When there are too many shards,
## new XP is merged into an existing shard instead.

enum { XP, CHEST, FOOD, VACUUM, OIL }

const PULL_ACCEL := 1500.0

var pos := PackedVector2Array()
var val := PackedInt32Array()
var spd := PackedFloat32Array()   ## 0 = resting, > 0 = flying to the player
var kind := PackedByteArray()
var collected: Array = []         ## special kinds picked up during the last step()
var _t := 0.0


func count() -> int:
	return pos.size()


func add(at: Vector2, v: int, k := XP) -> void:
	if k == XP and pos.size() >= GameData.MAX_GEMS:
		var j := randi() % pos.size()
		if kind[j] == XP:
			val[j] += v
			return
	pos.append(at)
	val.append(v)
	spd.append(0.0)
	kind.append(k)


## Pull every XP shard on the map toward the player.
func vacuum() -> void:
	for i in pos.size():
		if kind[i] == XP and spd[i] == 0.0:
			spd[i] = 200.0


## Move pickups and collect the ones that reach the player. Returns the XP collected;
## specials collected are listed in `collected`.
func step(dt: float, target: Vector2, magnet: float, pickup: float) -> int:
	_t += dt
	collected.clear()
	var got := 0
	var i := 0
	while i < pos.size():
		var to := target - pos[i]
		var d := to.length()
		if spd[i] == 0.0 and d < magnet:
			spd[i] = 60.0
		if spd[i] > 0.0:
			spd[i] += PULL_ACCEL * dt
			var stepd := spd[i] * dt
			if d <= pickup or d <= stepd:
				if kind[i] == XP:
					got += val[i]
				else:
					collected.append(kind[i])
				_remove(i)
				continue
			pos[i] = pos[i] + to / d * stepd
		i += 1
	queue_redraw()
	return got


func _remove(i: int) -> void:
	var last := pos.size() - 1
	pos[i] = pos[last]
	val[i] = val[last]
	spd[i] = spd[last]
	kind[i] = kind[last]
	pos.resize(last)
	val.resize(last)
	spd.resize(last)
	kind.resize(last)


func _draw() -> void:
	for i in pos.size():
		var p := pos[i]
		match kind[i]:
			XP:
				var v := val[i]
				var sc := 2.0
				var tint := Color.WHITE
				if v >= 10:
					sc = 3.0
					tint = Color(1.6, 1.3, 0.5)
				elif v >= 4:
					tint = Color(0.8, 1.5, 0.8)
				var bob := sin(_t * 6.0 + i) * 1.5
				PixelArt.draw(self, "shard", p + Vector2(0, bob), sc, 0, PixelArt.NORMAL, false, tint)
			CHEST:
				var bob := sin(_t * 4.0) * 3.0
				draw_circle(p, 28.0, Color(1.0, 0.8, 0.3, 0.2 + 0.1 * sin(_t * 6.0)))
				PixelArt.draw(self, "chest", p + Vector2(0, bob), 3.0)
			FOOD:
				PixelArt.draw(self, "food", p + Vector2(0, sin(_t * 5.0 + i) * 2.0), 3.0)
			OIL:
				var bob := sin(_t * 5.0 + i) * 2.0
				draw_circle(p, 16.0, Color(1.0, 0.8, 0.35, 0.18 + 0.08 * sin(_t * 6.0)))
				PixelArt.draw(self, "flask", p + Vector2(0, bob), 3.0)
			VACUUM:
				draw_circle(p, 13.0, Color(0.6, 0.85, 1.0, 0.3))
				draw_arc(p, 9.0, _t * 3.0, _t * 3.0 + PI * 1.4, 10, Color("a0c4ff"), 4.0)
