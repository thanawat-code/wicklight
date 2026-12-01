class_name CharacterDef
extends Resource
## A playable hero.

@export var id := ""
@export var name := ""
@export var desc := ""
@export var sprite := ""         ## PixelArt sprite
@export var start_weapon := "bolt"
@export var hp_mul := 1.0
@export var speed_mul := 1.0
@export var cost := 0            ## Embers to unlock (0 = free)
