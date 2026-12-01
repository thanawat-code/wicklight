class_name GameData
extends RefCounted
## Data registry (preloaded .tres files) and pure formulas, so they are easy to test and tweak.
## Weapons, passives, enemies and the wave timeline live in res://data/ and can be edited in the inspector.

const RUN_TIME := 600.0          ## seconds to survive (dawn)
const MAX_ENEMIES := 500
const MAX_GEMS := 400
const MAX_WEAPONS := 6
const MAX_PASSIVES := 6
const START_WEAPON := "bolt"
const FALLBACK := "heal"         ## offered when nothing else can be upgraded
const EVOLVED_LEVEL := 999       ## level reported for an evolved weapon (never offered again)

# ---- Light: the lantern's fuel is both your vision and your power ----
const FUEL_MAX := 100.0
const FUEL_DRAIN := 1.2          ## fuel per second (a full lantern lasts ~83 s)
const LEVELUP_FUEL := 5.0        ## the flame grows a little on every level-up
const OIL_FUEL := 22.0           ## fuel per oil flask picked up
const OIL_CHANCE := 0.012        ## per normal kill
const OIL_PITY_CHANCE := 0.04    ## per kill while fuel is below OIL_PITY_BELOW
const OIL_PITY_BELOW := 30.0
const LIGHT_MIN := 120.0         ## light radius (px) at 0 fuel
const LIGHT_MAX := 300.0         ## light radius at full fuel
const LIT_DAMAGE_MUL := 1.2      ## enemies inside your light take more damage...
const LIT_SPEED_MUL := 0.9       ## ...and move slower
const DARK_SPEED_MUL := 1.25     ## enemies in the dark move faster
const COLD_DPS := 4.0            ## HP lost per second while the lantern is empty
const FLARE_COST := 30.0
const FLARE_TIME := 2.5          ## seconds the flare keeps the light wide
const FLARE_MUL := 1.7           ## light radius multiplier at the start of a flare
const FLARE_COOLDOWN := 1.0
const FLARE_KNOCKBACK := 420.0


## Light radius for a fuel level; flare_k (1 -> 0) widens it during a flare.
static func light_radius(fuel: float, flare_k := 0.0) -> float:
	var r := lerpf(LIGHT_MIN, LIGHT_MAX, clampf(fuel / FUEL_MAX, 0.0, 1.0))
	return r * (1.0 + (FLARE_MUL - 1.0) * clampf(flare_k, 0.0, 1.0))


static func flare_damage(level: int) -> float:
	return 25.0 + 5.0 * level


const WEAPONS: Array[WeaponDef] = [
	preload("res://data/weapons/bolt.tres"),
	preload("res://data/weapons/orbit.tres"),
	preload("res://data/weapons/aura.tres"),
	preload("res://data/weapons/lightning.tres"),
	preload("res://data/weapons/boomerang.tres"),
	preload("res://data/weapons/bomb.tres"),
]
const PASSIVES: Array[PassiveDef] = [
	preload("res://data/passives/might.tres"),
	preload("res://data/passives/area.tres"),
	preload("res://data/passives/cooldown.tres"),
	preload("res://data/passives/amount.tres"),
	preload("res://data/passives/move.tres"),
	preload("res://data/passives/magnet.tres"),
	preload("res://data/passives/max_hp.tres"),
	preload("res://data/passives/regen.tres"),
]
const ENEMIES: Array[EnemyDef] = [
	preload("res://data/enemies/shade.tres"),
	preload("res://data/enemies/wisp.tres"),
	preload("res://data/enemies/brute.tres"),
	preload("res://data/enemies/stalker.tres"),
	preload("res://data/enemies/warden.tres"),
	preload("res://data/enemies/mother.tres"),
	preload("res://data/enemies/snuffer.tres"),
]
const WAVES: WaveTimeline = preload("res://data/waves.tres")
const HOUSES: Array[HouseDef] = [
	preload("res://data/houses/forge.tres"),
	preload("res://data/houses/infirmary.tres"),
	preload("res://data/houses/oil_press.tres"),
	preload("res://data/houses/moth_house.tres"),
	preload("res://data/houses/market.tres"),
]
const HEROES: Array[CharacterDef] = [
	preload("res://data/characters/keeper.tres"),
	preload("res://data/characters/wren.tres"),
	preload("res://data/characters/bram.tres"),
]


static func hero(id: String) -> CharacterDef:
	for d in HEROES:
		if d.id == id:
			return d
	return HEROES[0]


## Embers earned by a run, before the Market bonus: [total, {part: amount}].
static func embers_for_run(t: float, kills: int, bosses: int, braziers: int, won: bool) -> Array:
	var parts := {
		"kills": int(kills / 10.0),
		"time": int(t / 6.0),
		"braziers": braziers * 4,
		"bosses": bosses * 60,
		"dawn": 150 if won else 0,
	}
	var total := 0
	for k in parts:
		total += parts[k]
	return [total, parts]


static func weapon(id: String) -> WeaponDef:
	for d in WEAPONS:
		if d.id == id:
			return d
	return null


static func passive(id: String) -> PassiveDef:
	for d in PASSIVES:
		if d.id == id:
			return d
	return null


## XP needed to go from `level` to `level + 1`.
static func xp_to_next(level: int) -> int:
	var l := level - 1
	return 5 + 4 * l + int(pow(l, 1.45))


## Base enemies per second at time t (the timeline phase multiplies it).
static func spawn_rate(t: float) -> float:
	return 1.0 + t * 0.018


static func enemy_hp(t: float) -> float:
	return 10.0 * (1.0 + t / 200.0)


static func contact_damage(t: float) -> float:
	return 8.0 + t / 60.0


## Up to `n` distinct level-up choices: "w:<weapon id>", "p:<passive id>", or FALLBACK.
## weapon_levels / passive_levels map id -> current level (missing = not owned).
static func roll_choices(rng: RandomNumberGenerator, weapon_levels: Dictionary,
		passive_levels: Dictionary, n := 3) -> Array:
	var pool: Array = []
	for d in WEAPONS:
		var lv := int(weapon_levels.get(d.id, 0))
		if (lv > 0 and lv < d.max_level) or (lv == 0 and weapon_levels.size() < MAX_WEAPONS):
			pool.append("w:" + d.id)
	for d in PASSIVES:
		var lv := int(passive_levels.get(d.id, 0))
		if (lv > 0 and lv < d.max_level) or (lv == 0 and passive_levels.size() < MAX_PASSIVES):
			pool.append("p:" + d.id)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var out := pool.slice(0, n)
	if out.is_empty():
		out = [FALLBACK]
	return out
