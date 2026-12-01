class_name Save
extends RefCounted
## Persistent progress (JSON in user://): Embers, village house levels, unlocked and chosen hero, stats.
## Static so both the village and the run can reach it. Tests point `path` at a scratch file.

const VERSION := 1

static var path := "user://save.json"
static var data := {}


static func defaults() -> Dictionary:
	return {"version": VERSION, "embers": 0, "houses": {}, "heroes": ["keeper"], "hero": "keeper",
		"runs": 0, "wins": 0, "best_time": 0.0, "total_embers": 0,
		"settings": {"sfx": true, "music": true, "numbers": true, "shake": true}}


## Load once (or again with force); a missing or broken file gives a fresh save.
static func ensure(force := false) -> void:
	if not data.is_empty() and not force:
		return
	data = defaults()
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		for k in parsed:
			data[k] = parsed[k]


static func write() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))


static func reset() -> void:
	data = defaults()
	write()


static func embers() -> int:
	ensure()
	return int(data["embers"])


static func house_level(id: String) -> int:
	ensure()
	return int(data["houses"].get(id, 0))


## Cost of the next level of a house, or -1 if it is maxed.
static func next_cost(d: HouseDef) -> int:
	var lv := house_level(d.id)
	return -1 if lv >= d.max_level else int(d.costs[lv])


## Spend Embers on the next level of a house. Returns false if maxed or too expensive.
static func buy_house(d: HouseDef) -> bool:
	var cost := next_cost(d)
	if cost < 0 or embers() < cost:
		return false
	data["embers"] = embers() - cost
	data["houses"][d.id] = house_level(d.id) + 1
	write()
	return true


static func has_hero(id: String) -> bool:
	ensure()
	return id in data["heroes"]


static func buy_hero(d: CharacterDef) -> bool:
	if has_hero(d.id) or embers() < d.cost:
		return false
	data["embers"] = embers() - d.cost
	data["heroes"].append(d.id)
	data["hero"] = d.id
	write()
	return true


static func select_hero(id: String) -> bool:
	if not has_hero(id):
		return false
	data["hero"] = id
	write()
	return true


static func hero() -> String:
	ensure()
	return String(data["hero"])


## Bonus total from the village for one stat (house per_level x level, summed).
static func bonus(stat: String) -> float:
	var total := 0.0
	for d in GameData.HOUSES:
		if d.stat == stat:
			total += d.per_level * house_level(d.id)
	return total


static func setting(key: String) -> bool:
	ensure()
	return bool(data.get("settings", {}).get(key, true))


static func toggle_setting(key: String) -> bool:
	ensure()
	if not data.has("settings"):
		data["settings"] = defaults()["settings"]
	data["settings"][key] = not setting(key)
	write()
	return data["settings"][key]


static func record_run(gained: int, t: float, won: bool) -> void:
	ensure()
	data["embers"] = embers() + gained
	data["total_embers"] = int(data["total_embers"]) + gained
	data["runs"] = int(data["runs"]) + 1
	if won:
		data["wins"] = int(data["wins"]) + 1
	data["best_time"] = maxf(float(data["best_time"]), t)
	write()
