class_name PassiveDef
extends Resource
## A passive item: each level adds `per_level` to Main.mods[stat].

@export var id := ""
@export var name := ""
@export var desc := ""           ## per level, e.g. "Damage +10%"
@export_enum("might", "area", "cooldown", "amount", "move", "magnet", "max_hp", "regen") var stat := "might"
@export var per_level := 0.1
@export var icon := ""           ## PixelArt sprite name
@export var max_level := 5
@export var color := Color.WHITE
