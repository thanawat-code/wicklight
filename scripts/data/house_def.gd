class_name HouseDef
extends Resource
## A village house. Lighting it (spending Embers) gives a permanent bonus per level.

@export var id := ""
@export var name := ""
@export var keeper := ""         ## who lives there (shown on the card)
@export var desc := ""           ## per level, e.g. "Damage +6%"
@export_enum("might", "max_hp", "drain", "magnet", "embers") var stat := "might"
@export var per_level := 0.06
@export var max_level := 5
@export var costs: PackedInt32Array = [40, 90, 160, 260, 400]   ## cost of each level
@export var icon := ""           ## PixelArt sprite for the card and in front of the lit house
@export var roof := 0            ## PixelArt house roof variant
