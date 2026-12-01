class_name Shots
extends Node2D
## Player projectiles as packed arrays.
## BOLT flies straight until it has hit `pierce` enemies or runs out of life.
## BOOMERANG slows to a stop, then flies back to the player (it may hit each enemy once per pass).

enum { BOLT, BOOMERANG }

const KNOCKBACK := 170.0
const OUT_TIME := 0.6            ## boomerang: seconds flying outward
const CATCH := 24.0              ## boomerang disappears this close to the player

var pos := PackedVector2Array()
var vel := PackedVector2Array()
var dir := PackedVector2Array()
var spd := PackedFloat32Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var dmg := PackedFloat32Array()
var rad := PackedFloat32Array()
var pierce := PackedInt32Array()
var kind := PackedByteArray()
var col := PackedColorArray()
var hits: Array = []              ## per projectile: enemy uids already hit (this pass)


func count() -> int:
	return pos.size()


func fire(from: Vector2, d: Vector2, speed: float, damage: float, pierce_n: int,
		k := BOLT, r := 7.0, c := Color("ffd36b")) -> void:
	pos.append(from)
	vel.append(d * speed)
	dir.append(d)
	spd.append(speed)
	age.append(0.0)
	life.append(1.4 if k == BOLT else 4.0)
	dmg.append(damage)
	rad.append(r)
	pierce.append(pierce_n)
	kind.append(k)
	col.append(c)
	hits.append([])


func step(dt: float, en: Enemies, player: Vector2) -> void:
	for s in pos.size():
		age[s] += dt
		life[s] -= dt
		if life[s] <= 0.0:
			pierce[s] = 0
			continue
		if kind[s] == BOOMERANG:
			if age[s] < OUT_TIME:
				vel[s] = dir[s] * spd[s] * (1.0 - age[s] / OUT_TIME)
			else:
				if age[s] - dt < OUT_TIME:
					(hits[s] as Array).clear()      # new pass on the way back
				var to := player - pos[s]
				var d := to.length()
				if d < CATCH:
					pierce[s] = 0
					continue
				vel[s] = to / d * spd[s] * minf(1.6, (age[s] - OUT_TIME) * 2.5 + 0.2)
		pos[s] = pos[s] + vel[s] * dt
		var near := en.query(pos[s], rad[s])
		if near.is_empty():
			continue
		var h: Array = hits[s]
		var push := vel[s].normalized() * KNOCKBACK
		for j in near:
			if en.hp[j] <= 0.0 or h.has(en.uid[j]):
				continue
			en.hit(j, dmg[s], push)
			h.append(en.uid[j])
			pierce[s] -= 1
			if pierce[s] <= 0:
				break
	_compact()
	queue_redraw()


func _compact() -> void:
	var w := 0
	var n := pos.size()
	for i in n:
		if pierce[i] <= 0:
			continue
		if w != i:
			pos[w] = pos[i]; vel[w] = vel[i]; dir[w] = dir[i]; spd[w] = spd[i]; age[w] = age[i]
			life[w] = life[i]; dmg[w] = dmg[i]; rad[w] = rad[i]; pierce[w] = pierce[i]
			kind[w] = kind[i]; col[w] = col[i]; hits[w] = hits[i]
		w += 1
	if w != n:
		pos.resize(w); vel.resize(w); dir.resize(w); spd.resize(w); age.resize(w)
		life.resize(w); dmg.resize(w); rad.resize(w); pierce.resize(w)
		kind.resize(w); col.resize(w); hits.resize(w)


func _draw() -> void:
	for i in pos.size():
		var p := pos[i]
		var r := rad[i]
		var glow := col[i]
		glow.a = 0.35
		if kind[i] == BOLT:
			draw_line(p, p - vel[i] * 0.035, glow, r * 0.9)
			draw_circle(p, r + 3.0, glow)
			draw_circle(p, maxf(2.0, r - 2.0), col[i].lerp(Color.WHITE, 0.6))
		else:
			var a := age[i] * 14.0
			draw_circle(p, r + 2.0, glow)
			draw_arc(p, r * 0.75, a, a + PI * 1.25, 12, col[i], r * 0.45)
