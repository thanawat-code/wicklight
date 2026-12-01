class_name EnemyDef
extends Resource
## An enemy type. HP = GameData.enemy_hp(time) * hp_mul.

@export var id := ""
@export var name := ""
@export_enum("chase", "dash", "boss", "snuff") var behavior := "chase"
@export var radius := 14.0
@export var speed := 100.0
@export var hp_mul := 1.0
@export var damage_mul := 1.0    ## contact damage multiplier
@export var xp := 1
@export var knockback := 1.0     ## 0 = immune
@export var body := Color.WHITE
@export var rim := Color.BLACK

@export_group("Boss")
@export var burst_count := 16    ## orbs per radial burst
@export var summon_count := 10   ## shades per summon
@export var attack_every := 4.0
