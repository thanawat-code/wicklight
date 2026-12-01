class_name Weapons
extends Node2D
## The player's weapons: steps and draws each owned Weapon.

const BEHAVIORS := {
	"bolt": preload("res://scripts/weapons/bolt.gd"),
	"orbit": preload("res://scripts/weapons/orbit.gd"),
	"aura": preload("res://scripts/weapons/aura.gd"),
	"lightning": preload("res://scripts/weapons/lightning.gd"),
	"boomerang": preload("res://scripts/weapons/boomerang.gd"),
	"bomb": preload("res://scripts/weapons/bomb.gd"),
}

var list: Array[Weapon] = []


func add(d: WeaponDef, main: Main) -> Weapon:
	var w: Weapon = BEHAVIORS[d.behavior].new()
	w.setup(d, main)
	list.append(w)
	return w


func get_weapon(base_id: String) -> Weapon:
	for w in list:
		if w.base_id == base_id:
			return w
	return null


func first_evolvable() -> Weapon:
	for w in list:
		if w.can_evolve():
			return w
	return null


## base id -> level (evolved weapons report GameData.EVOLVED_LEVEL).
func levels() -> Dictionary:
	var out := {}
	for w in list:
		out[w.base_id] = GameData.EVOLVED_LEVEL if w.is_evolved() else w.level
	return out


func step(dt: float) -> void:
	for w in list:
		w.step(dt)
	queue_redraw()


func _draw() -> void:
	for w in list:
		w.draw(self)
