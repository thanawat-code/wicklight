class_name WeaponDef
extends Resource
## One weapon (or its evolved form). Stats at level N = base + sum of level_mods[0 .. N-2].

@export var id := ""
@export var name := ""
@export_multiline var desc := ""
@export_enum("bolt", "orbit", "aura", "lightning", "boomerang", "bomb") var behavior := "bolt"
@export var color := Color.WHITE
@export var icon := ""           ## PixelArt sprite name shown on cards and in the inventory
@export var max_level := 8

@export_group("Base stats")
@export var damage := 10.0
@export var cooldown := 1.0      ## seconds between attacks (aura: between damage ticks)
@export var count := 1.0         ## projectiles / moths / strikes per attack
@export var pierce := 1.0        ## enemies a projectile can hit
@export var speed := 500.0       ## projectile px/s (orbit: radians/s)
@export var area := 1.0          ## size multiplier
@export var duration := 0.0      ## orbit: seconds active (0 = always on); bomb: fire pool seconds

@export_group("Levels")
## level_mods[i] is added when going from level i+1 to i+2, e.g. {"damage": 5.0, "count": 1.0}
@export var level_mods: Array = []
@export var level_desc: PackedStringArray = []

@export_group("Evolution")
@export var evolve_with := ""    ## passive id needed (weapon must be max level)
@export var evolution: WeaponDef
@export var is_evolution := false
