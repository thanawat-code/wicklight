class_name Weapon
extends RefCounted
## Base for one owned weapon. Subclasses implement step() and draw().
## Stats come from the WeaponDef (base + level_mods) times the player's passive mods.

var def: WeaponDef
var base_id := ""                ## id before evolution (used for level-up offers)
var level := 1
var main: Main
var timer := 0.4                 ## time until the next attack


func setup(d: WeaponDef, m: Main) -> void:
	def = d
	base_id = d.id
	main = m


func stat(key: String) -> float:
	var v := float(def.get(key))
	for i in mini(level - 1, def.level_mods.size()):
		v += float(def.level_mods[i].get(key, 0.0))
	return v


func damage() -> float:
	return stat("damage") * float(main.mods["might"])


func area() -> float:
	return stat("area") * float(main.mods["area"])


func cooldown() -> float:
	return maxf(0.08, stat("cooldown") * float(main.mods["cooldown"]))


func amount() -> int:
	return int(stat("count")) + int(main.mods["amount"])


func is_evolved() -> bool:
	return def.is_evolution


func can_evolve() -> bool:
	return not def.is_evolution and def.evolution != null and level >= def.max_level \
		and main.passives.has(def.evolve_with)


func evolve() -> void:
	def = def.evolution
	level = 1
	timer = 0.1


func step(_dt: float) -> void:
	pass


func draw(_c: CanvasItem) -> void:
	pass
