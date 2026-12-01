extends SceneTree
## Headless checks of the game systems.
## Run: godot --headless --path . -s tests/core_test.gd

const DT := 1.0 / 60.0

var ok := true


func _initialize() -> void:
	Save.path = "user://test_save.json"      # never touch the player's real save
	Save.reset()
	_test_data()
	await _test_core_loop()
	await _test_weapons()
	await _test_evolution()
	await _test_enemies()
	await _test_timeline()
	await _test_player()
	await _test_light()
	await _test_braziers()
	await _test_fires()
	_test_art()
	await _test_meta()
	await _test_juice()
	await _test_perf()
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)


# ---------------------------------------------------------------- data

func _test_data() -> void:
	print("data")
	var good := true
	for d in GameData.WEAPONS:
		good = good and d.level_mods.size() == d.max_level - 1 and d.level_desc.size() == d.max_level - 1
		good = good and d.evolution != null and d.evolution.is_evolution and GameData.passive(d.evolve_with) != null
		good = good and Weapons.BEHAVIORS.has(d.behavior)
	_check(good, "6 weapons: 7 level steps each, evolution + valid passive")
	_check(GameData.PASSIVES.size() == 8 and GameData.ENEMIES.size() == 7, "8 passives, 7 enemy types load")
	var sorted := true
	var last := -1.0
	for e in GameData.WAVES.events:
		sorted = sorted and float(e["t"]) >= last
		last = float(e["t"])
	_check(sorted and GameData.WAVES.phases.size() > 0, "wave timeline sorted")
	_check(GameData.xp_to_next(1) == 5 and GameData.xp_to_next(10) > GameData.xp_to_next(9), "xp curve grows")
	_check(WaveTimeline.pick_kind({"a": 1.0, "b": 3.0}, 0.1) == "a"
		and WaveTimeline.pick_kind({"a": 1.0, "b": 3.0}, 0.5) == "b", "weighted kind pick")

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var c := GameData.roll_choices(rng, {"bolt": 1}, {}, 3)
	_check(c.size() == 3 and c[0] != c[1] and c[1] != c[2] and c[0] != c[2], "3 distinct choices")
	var full_w := {}
	for d in GameData.WEAPONS:
		full_w[d.id] = GameData.EVOLVED_LEVEL
	var full_p := {}
	for d in GameData.PASSIVES:
		full_p[d.id] = d.max_level
	_check(GameData.roll_choices(rng, full_w, full_p) == [GameData.FALLBACK], "fallback when everything is maxed")
	var six := {"bolt": 1, "orbit": 1, "aura": 1, "lightning": 1, "boomerang": 1, "bomb": 8}
	var no_new := true
	for i in 30:
		for id in GameData.roll_choices(rng, six, full_p):
			no_new = no_new and id != "w:bomb" and id.begins_with("w:")
	_check(no_new, "max-level weapons are not offered; only owned ones level up")
	var p6 := {"might": 1, "area": 1, "cooldown": 1, "amount": 1, "move": 1, "magnet": 1}
	var no_new_p := true
	for i in 30:
		for id in GameData.roll_choices(rng, full_w, p6):
			no_new_p = no_new_p and id in ["p:might", "p:area", "p:cooldown", "p:amount", "p:move", "p:magnet"]
	_check(no_new_p, "6 passive slots full -> no new passives")


# ---------------------------------------------------------------- core loop

func _test_core_loop() -> void:
	print("core loop")
	var main := await _fresh(false)
	for i in 60 * 30:
		if main.state == Main.State.LEVELUP:
			main.pick(0)
		if main.state == Main.State.PLAY:
			main.step(DT)
	_check(main.enemies.count() > 0 and main.kills > 0,
		"30 s idle: enemies spawn and die (alive=%d kills=%d)" % [main.enemies.count(), main.kills])

	main = await _fresh()
	main.enemies.spawn(main.p_pos + Vector2(400, 0), "shade", 5.0)
	main.enemies.hit(0, 99.0, Vector2.ZERO)
	main.step(DT)
	_check(main.kills == 1 and main.gems.count() == 1, "dead enemy -> kill + XP shard")
	main.gems.add(main.p_pos + Vector2(60, 0), 3)
	for i in 60:
		main.step(DT)
	_check(main.xp == 3 and main.gems.count() == 1, "nearby shard flies in and gives XP")
	main.gems.vacuum()
	for i in 120:
		main.step(DT)
	_check(main.gems.count() == 0, "vacuum pulls far shards in")

	main = await _fresh()
	main.add_xp(main.xp_next)
	_check(main.state == Main.State.LEVELUP and main.choices.size() == 3 and main.level == 2,
		"enough XP opens level-up with 3 choices")
	main.fuel = 50.0
	main.state = Main.State.PLAY
	main.pending_levelups = 0
	main.add_xp(main.xp_next)
	_check(main.fuel == 50.0 + GameData.LEVELUP_FUEL, "level-up adds %d fuel" % GameData.LEVELUP_FUEL)
	main.choices = ["w:aura", "p:might", "p:max_hp"]
	main.pick(0)
	_check(main.weapons.get_weapon("aura") != null and main.state == Main.State.PLAY, "picking a new weapon adds it")
	var bolt := main.weapons.get_weapon("bolt")
	var dmg := bolt.damage()
	main.add_xp(main.xp_next)
	main.choices = ["p:might"]
	main.pick(0)
	_check(is_equal_approx(bolt.damage(), dmg * 1.1) and main.passives["might"] == 1, "Ember Heart: +10% damage")
	main.add_xp(main.xp_next)
	main.choices = ["w:bolt"]
	main.pick(0)
	_check(bolt.level == 2 and bolt.amount() == 2, "Lantern Bolt Lv2: +1 bolt")
	var hp_max := main.p_max_hp
	main.add_xp(main.xp_next)
	main.choices = ["p:max_hp"]
	main.pick(0)
	_check(main.p_max_hp == hp_max + 20.0, "Warm Heart: max HP +20")
	main.add_xp(500)
	var queued: int = main.pending_levelups
	for i in queued:
		main.pick(0)
	_check(queued > 1 and main.state == Main.State.PLAY and main.pending_levelups == 0, "queued level-ups all resolve")
	for id in ["w:bolt", "p:might", "heal"]:
		var info := main.describe_choice(id)
		_check(info.has("name") and info.has("desc") and info.has("tag"), "card text for " + id)


# ---------------------------------------------------------------- weapons

func _test_weapons() -> void:
	print("weapons")
	for d in GameData.WEAPONS:
		_check(await _weapon_hurts(d, 1), d.name + " damages a target")
		_check(await _weapon_hurts(d, d.max_level), d.name + " Lv%d damages a target" % d.max_level)

	# piercing bolt hits each enemy only once
	var main := await _fresh()
	main.enemies.spawn(Vector2(200, 0), "shade", 1000.0)
	main.enemies.speed[0] = 0.0
	main.enemies.step(DT, Vector2.ZERO, Main.P_RADIUS)
	main.shots.fire(Vector2(200, 0), Vector2.RIGHT, 1.0, 10.0, 3)
	for i in 5:
		main.shots.step(DT, main.enemies, Vector2.ZERO)
	_check(is_equal_approx(main.enemies.hp[0], 990.0), "bolt never hits the same enemy twice")

	# boomerang flies out and is caught again
	main = await _fresh()
	main.shots.fire(main.p_pos, Vector2.RIGHT, 560.0, 1.0, 999, Shots.BOOMERANG, 14.0)
	var far := 0.0
	for i in 60 * 3:
		main.shots.step(DT, main.enemies, main.p_pos)
		if main.shots.count() > 0:
			far = maxf(far, main.shots.pos[0].distance_to(main.p_pos))
	_check(far > 120.0 and main.shots.count() == 0, "crescent flies out (%d px) and returns" % far)


## Fresh run with only weapon `d` at `lv`; a tough dummy stands where the weapon reaches.
func _weapon_hurts(d: WeaponDef, lv: int) -> bool:
	var main := await _fresh()
	main.weapons.list.clear()
	var w := main.weapons.add(d, main)
	w.level = lv
	main.p_face = Vector2.RIGHT
	var spot := {"bolt": 200.0, "orbit": 78.0, "aura": 50.0, "lightning": 200.0, "boomerang": 120.0, "bomb": 200.0}
	main.enemies.spawn(main.p_pos + Vector2(spot[d.behavior], 0), "brute", 1e6)
	main.enemies.speed[0] = 0.0
	var hp0: float = main.enemies.hp[0]
	for i in 60 * 4:
		main.step(DT)
	return main.enemies.count() == 1 and main.enemies.hp[0] < hp0


# ---------------------------------------------------------------- evolution

func _test_evolution() -> void:
	print("evolution")
	for d in GameData.WEAPONS:
		var main := await _fresh()
		main.weapons.list.clear()
		var w := main.weapons.add(d, main)
		w.level = d.max_level
		_check(not w.can_evolve(), d.name + " can't evolve without " + d.evolve_with)
		main.apply_choice("p:" + d.evolve_with)
		_check(w.can_evolve(), d.name + " ready to evolve with " + d.evolve_with)
		main.open_chest()
		_check(w.is_evolved() and w.def == d.evolution and main.banner.begins_with("EVOLVED"),
			"chest evolves %s -> %s" % [d.name, d.evolution.name])
		_check(main.weapons.levels()[d.id] == GameData.EVOLVED_LEVEL, d.evolution.name + " is never offered again")
		_check(await _weapon_hurts(d.evolution, 1), d.evolution.name + " damages a target")

	var main := await _fresh()
	main.open_chest()
	_check(main.state == Main.State.LEVELUP and main.pending_levelups == 1, "chest with nothing to evolve = free level-up")


# ---------------------------------------------------------------- enemies

func _test_enemies() -> void:
	print("enemies")
	var main := await _fresh()
	main.weapons.list.clear()
	main.p_hp = 1e9
	var i := main.enemies.spawn(main.p_pos + Vector2(300, 0), "stalker", 1e6)
	var normal: float = main.enemies.speed[i]
	var dashed := false
	var fastest := 0.0
	for f in 60 * 6:
		var before: Vector2 = main.enemies.pos[0]
		main.step(DT)
		if main.enemies.count() == 0:
			break
		fastest = maxf(fastest, before.distance_to(main.enemies.pos[0]) / DT)
		dashed = dashed or main.enemies.ai_s[0] == 2
	_check(dashed and fastest > normal * 2.5, "stalker winds up and dashes (%.0f px/s vs %.0f)" % [fastest, normal])

	main = await _fresh()
	main.weapons.list.clear()
	var e := main.enemies.spawn(main.p_pos + Vector2(300, 0), "shade", 10.0, true)
	_check(main.enemies.radius[e] > 14.0 and main.enemies.hp[e] > 100.0, "elite is bigger and tougher")
	main.enemies.hit(e, 1e6, Vector2.ZERO)
	main.step(DT)
	var chest := false
	for k in main.gems.count():
		chest = chest or main.gems.kind[k] == Gems.CHEST
	_check(chest, "elite drops a chest")

	main = await _fresh()
	main.weapons.list.clear()
	main.p_hp = 1e9
	main.p_max_hp = 1e9
	main.run_event({"t": 0.0, "type": "boss", "kind": "warden", "count": 1})
	var b := main.enemies.boss_index()
	_check(b >= 0 and main.banner.contains("WARDEN"), "boss event spawns the Hollow Warden with a banner")
	var bursts := 0
	var summoned := false
	for f in 60 * 9:
		main.step(DT)
		bursts = maxi(bursts, main.hazards.count())
		summoned = summoned or main.enemies.count() > 5
	_check(bursts >= 10 and summoned, "boss alternates orb bursts (%d orbs) and summons" % bursts)
	b = main.enemies.boss_index()
	main.enemies.knock[b] = Vector2.ZERO
	main.enemies.hit(b, 1.0, Vector2(9999, 0))
	_check(main.enemies.knock[b] == Vector2.ZERO, "boss ignores knockback")

	main = await _fresh()
	main.hazards.ring(main.p_pos + Vector2(-30, 0), 1, 0.0, 12.0)
	var hp0 := main.p_hp
	main.step(DT)
	_check(main.p_hp == hp0 - 12.0 and main.hazards.count() == 0, "boss orb hurts the player and vanishes")


# ---------------------------------------------------------------- timeline

func _test_timeline() -> void:
	print("timeline")
	var main := await _fresh(false)
	main.weapons.list.clear()
	main.t = 59.99
	main._event_i = 0
	while main._event_i < main.waves.events.size() and float(main.waves.events[main._event_i]["t"]) < 59.0:
		main._event_i += 1
	main.step(DT)
	_check(main.enemies.count() >= 24, "minute ring spawns (%d enemies)" % main.enemies.count())
	var ph := main.waves.phase_at(250.0)
	_check(ph["weights"].has("stalker"), "stalkers join by 4:10")
	_check(main.waves.phase_at(310.0)["rate"] < 1.0, "spawns ease off during the first boss")


# ---------------------------------------------------------------- player

func _test_player() -> void:
	print("player")
	var main := await _fresh()
	main.weapons.list.clear()
	var hp0: float = main.p_hp
	main.enemies.spawn(main.p_pos + Vector2(5, 0), "brute", 999.0)
	main.step(DT)
	var hp1: float = main.p_hp
	main.step(DT)
	_check(hp1 < hp0 and is_equal_approx(main.p_hp, hp1), "touching hurts once, then i-frames")
	main.p_hp = 1.0
	main.p_hurt_t = 0.0
	main.step(DT)
	_check(main.state == Main.State.OVER, "player dies at 0 HP")

	main = await _fresh()
	main.p_hp = 50.0
	main.gems.add(main.p_pos + Vector2(20, 0), 0, Gems.FOOD)
	main.step(DT)
	_check(main.p_hp == 80.0, "food heals 30")

	main = await _fresh()
	main.t = GameData.RUN_TIME - 0.001
	main.step(DT)
	_check(main.state == Main.State.WON, "surviving the full run wins")


# ---------------------------------------------------------------- light

func _test_light() -> void:
	print("light")
	_check(is_equal_approx(GameData.light_radius(GameData.FUEL_MAX), GameData.LIGHT_MAX)
		and is_equal_approx(GameData.light_radius(0.0), GameData.LIGHT_MIN), "light radius follows fuel")
	var main := await _fresh()
	main.weapons.list.clear()
	for i in 600:
		main.step(DT)
	_check(absf(main.fuel - (100.0 - GameData.FUEL_DRAIN * 10.0)) < 0.5, "fuel drains %.1f/s (%.1f after 10 s)" % [GameData.FUEL_DRAIN, main.fuel])

	main.fuel = 0.0
	main.p_hurt_t = 99.0
	var hp0: float = main.p_hp
	for i in 60:
		main.step(DT)
	_check(absf(hp0 - main.p_hp - GameData.COLD_DPS) < 0.2 and main.cold_time > 0.9,
		"empty lantern: cold drains %.1f HP/s even through i-frames" % (hp0 - main.p_hp))

	main = await _fresh()
	main.fuel = 50.0
	main.gems.add(main.p_pos + Vector2(20, 0), 0, Gems.OIL)
	main.step(DT)
	_check(absf(main.fuel - (50.0 + GameData.OIL_FUEL)) < 0.1, "oil flask refills %d fuel" % GameData.OIL_FUEL)
	main.fuel = 95.0
	main.add_fuel(50.0)
	_check(main.fuel == GameData.FUEL_MAX, "fuel caps at max")

	# lit vs dark: damage and speed
	main = await _fresh()
	main.weapons.list.clear()
	var lit := main.enemies.spawn(main.p_pos + Vector2(150, 0), "shade", 100.0)
	var dark := main.enemies.spawn(main.p_pos + Vector2(-700, 0), "shade", 100.0)
	main.enemies.speed[lit] = 100.0
	main.enemies.speed[dark] = 100.0
	var a0: Vector2 = main.enemies.pos[lit]
	var b0: Vector2 = main.enemies.pos[dark]
	main.enemies.step(1.0 / 60.0, main.p_pos, Main.P_RADIUS, main.light_radius())
	var lit_v: float = a0.distance_to(main.enemies.pos[lit]) * 60.0
	var dark_v: float = b0.distance_to(main.enemies.pos[dark]) * 60.0
	_check(absf(lit_v - 100.0 * GameData.LIT_SPEED_MUL) < 1.0 and absf(dark_v - 100.0 * GameData.DARK_SPEED_MUL) < 1.0,
		"in light enemies slow (%.0f px/s), in dark they hurry (%.0f px/s)" % [lit_v, dark_v])
	main.enemies.hit(lit, 10.0, Vector2.ZERO)
	main.enemies.hit(dark, 10.0, Vector2.ZERO)
	_check(is_equal_approx(main.enemies.hp[lit], 100.0 - 10.0 * GameData.LIT_DAMAGE_MUL) and is_equal_approx(main.enemies.hp[dark], 90.0),
		"lit enemies take extra damage")

	# flare
	main = await _fresh()
	main.weapons.list.clear()
	var near := main.enemies.spawn(main.p_pos + Vector2(200, 0), "brute", 1e6)
	var far := main.enemies.spawn(main.p_pos + Vector2(900, 0), "brute", 1e6)
	main.hazards.ring(main.p_pos + Vector2(0, -150), 1, 0.0, 10.0)
	main.hazards.ring(main.p_pos + Vector2(0, -900), 1, 0.0, 10.0)
	main.enemies.step(DT, main.p_pos, Main.P_RADIUS, main.light_radius())
	var hp_near: float = main.enemies.hp[near]
	var hp_far: float = main.enemies.hp[far]
	var fuel0: float = main.fuel
	_check(main.flare() and is_equal_approx(main.fuel, fuel0 - GameData.FLARE_COST),
		"flare costs %d fuel" % GameData.FLARE_COST)
	_check(main.enemies.hp[near] < hp_near and main.enemies.hp[far] == hp_far
		and main.enemies.knock[near].x > 100.0, "flare hits and pushes enemies in the light only")
	_check(main.hazards.count() == 1, "flare burns away boss orbs in the light")
	_check(main.light_radius() > GameData.light_radius(main.fuel) * 1.6, "flare widens the light")
	_check(not main.flare(), "flare has a cooldown")
	for i in 60 * 3:
		main.step(DT)
	_check(main.light_radius() < GameData.LIGHT_MAX, "light returns to normal after the flare")
	main.fuel = GameData.FLARE_COST - 1.0
	_check(not main.flare(), "no flare without enough fuel")

	# tapping the flare button flares and doesn't grab the joystick
	main = await _fresh()
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = main.hud.flare_center()
	main._input(tap)
	_check(main.flares_used == 1 and not main.joy_active, "tap on FLARE button flares, joystick stays free")

	# oil drops more often when the lantern is low
	main = await _fresh()
	main.weapons.list.clear()
	main.fuel = 10.0
	for i in 600:
		main._on_enemy_died([main.p_pos + Vector2(2000, 0), 1, 0, false, false])
	var oils := 0
	for k in main.gems.count():
		oils += 1 if main.gems.kind[k] == Gems.OIL else 0
	_check(oils >= 12 and oils <= 40, "low fuel: more kills drop oil (%d of 600)" % oils)


# ---------------------------------------------------------------- braziers

func _test_braziers() -> void:
	print("braziers")
	var main := await _fresh()
	main.weapons.list.clear()
	var bz := main.braziers
	_check(bz.pos_of(Vector2i.ZERO) == Braziers.START_POS, "a brazier waits near the start")
	var n := bz.near(Vector2(5000, 5000), 3000.0).size()
	_check(n >= 8 and n <= 60, "braziers are scattered over the map (%d within 3000 px)" % n)
	_check(bz.pos_of(Vector2i(7, -3)) == bz.pos_of(Vector2i(7, -3)), "brazier positions are stable")

	main.p_pos = Braziers.START_POS
	for i in 60:
		main.step(DT)
	_check(not bz.is_lit(Vector2i.ZERO), "not lit after 1 s")
	for i in 40:
		main.step(DT)
	_check(bz.is_lit(Vector2i.ZERO) and bz.lit_total == 1, "standing on it for 1.5 s lights it")
	_check(main.enemies.count() >= Braziers.LURE, "lighting it draws a pack out of the dark")

	main.fuel = 50.0
	for i in 120:
		main.step(DT)
	var expect := 50.0 + 2.0 * (Braziers.REFUEL * 2.0 - GameData.FUEL_DRAIN)   # start brazier = Ember (2x)
	_check(absf(main.fuel - expect) < 0.5, "its light refuels the lantern (%.1f, expected %.1f)" % [main.fuel, expect])

	# its light makes enemies lit even far from the player, and its turret shoots them
	main.p_pos = Braziers.START_POS + Vector2(0, 700)
	main.enemies.hp.fill(0.0)          # clear the pack that lighting it drew in
	main.step(DT)
	var e := main.enemies.spawn(Braziers.START_POS + Vector2(110, 0), "brute", 1e6)
	var e_uid: int = main.enemies.uid[e]
	main.enemies.speed[e] = 0.0
	var hp0: float = main.enemies.hp[e]
	for i in 60 * 3:
		main.step(DT)
	e = main.enemies.uid.find(e_uid)
	_check(main.enemies.is_lit(e) and main.p_pos.distance_to(main.enemies.pos[e]) > main.light_radius(),
		"enemy in a brazier's light counts as lit")
	_check(main.enemies.hp[e] < hp0, "lit brazier shoots enemies in its light")
	main.enemies.hp[e] = 0.0
	main.step(DT)

	bz.info(Vector2i.ZERO)["burn"] = 0.5
	for i in 60:
		main.step(DT)
	_check(not bz.is_lit(Vector2i.ZERO), "brazier burns out")

	# progress fades if you walk away
	main = await _fresh()
	main.weapons.list.clear()
	bz = main.braziers
	main.p_pos = Braziers.START_POS
	for i in 60:
		main.step(DT)
	main.p_pos = Braziers.START_POS + Vector2(300, 0)
	for i in 60:
		main.step(DT)
	main.p_pos = Braziers.START_POS
	for i in 50:
		main.step(DT)
	_check(not bz.is_lit(Vector2i.ZERO), "lighting progress fades when you step off")

	# Snuffers go for lit braziers and smother them
	main = await _fresh()
	main.weapons.list.clear()
	bz = main.braziers
	var b := bz.info(Vector2i.ZERO)
	b["lit"] = true
	b["burn"] = Braziers.BURN
	main.p_pos = Braziers.START_POS + Vector2(0, 800)
	main.p_hp = 1e9
	var s := main.enemies.spawn(Braziers.START_POS + Vector2(420, 0), "snuffer", 1e6)
	for i in 60 * 4:
		main.step(DT)
	var near_fire: float = main.enemies.pos[s].distance_to(Braziers.START_POS)
	_check(near_fire < Braziers.SNUFF_TOUCH, "Snuffer walks to the lit brazier (%.0f px away)" % near_fire)
	_check(b["lit"] and b["burn"] < Braziers.BURN - 4.0 - 3.0, "Snuffer smothers it faster (%.1f s left)" % b["burn"])


# ---------------------------------------------------------------- brazier fires

## A lit brazier of fire colour k near the player; returns its position.
func _lit_fire(main: Main, k: int) -> Vector2:
	var bz := main.braziers
	for x in range(-30, 30):
		for y in range(-30, 30):
			var c := Vector2i(x, y)
			var p = bz.pos_of(c)
			if p != null and c != Vector2i.ZERO and bz.fire_of(c) == k:
				var b := bz.info(c)
				b["lit"] = true
				b["burn"] = 999.0
				main.p_pos = p
				return p
	return Vector2.INF


func _test_fires() -> void:
	print("brazier fires")
	var main := await _fresh()
	main.weapons.list.clear()
	var seen := {}
	for x in range(-30, 30):
		for y in range(-30, 30):
			if main.braziers.pos_of(Vector2i(x, y)) != null:
				seen[main.braziers.fire_of(Vector2i(x, y))] = true
	_check(seen.size() == Braziers.FIRES.size(), "all %d fire colours appear on the map" % Braziers.FIRES.size())

	main = await _fresh()
	main.weapons.list.clear()
	_lit_fire(main, Braziers.VERDANT)
	main.p_hp = 50.0
	for i in 60:
		main.step(DT)
	_check(absf(main.p_hp - 50.0 - Braziers.VERDANT_HEAL) < 0.1 and main.fire_buff == Braziers.VERDANT,
		"Verdant Fire heals %.1f HP/s" % (main.p_hp - 50.0))

	main = await _fresh()
	main.weapons.list.clear()
	var fp := _lit_fire(main, Braziers.FROST)
	main.step(DT)
	main.p_pos = fp + Vector2(0, 900)          # far away: only the brazier's light matters
	var e := main.enemies.spawn(fp + Vector2(80, 0), "shade", 1e6)
	main.enemies.speed[e] = 100.0
	var p0: Vector2 = main.enemies.pos[e]
	main.enemies.step(1.0 / 60.0, main.p_pos, Main.P_RADIUS, main.light_radius(), main.braziers.lit_lights(),
		main.braziers.lit_positions())
	var v: float = p0.distance_to(main.enemies.pos[e]) * 60.0
	_check(absf(v - 100.0 * GameData.LIT_SPEED_MUL * Braziers.FROST_SLOW) < 1.5, "Frost Fire: enemies crawl (%.0f px/s)" % v)

	main = await _fresh()
	main.weapons.list.clear()
	_lit_fire(main, Braziers.MOON)
	main.step(DT)
	_check(main.magnet_mul == Braziers.MOON_MAGNET, "Moon Fire widens pickup range")

	main = await _fresh()
	main.weapons.list.clear()
	var bp := _lit_fire(main, Braziers.BLAZE)
	var target := main.enemies.spawn(bp + Vector2(100, 0), "brute", 1e6)
	main.enemies.speed[target] = 0.0
	var hp0: float = main.enemies.hp[target]
	for i in 60 * 3:
		main.step(DT)
	var per_shot := (5.0 + 1.5 * main.level) * 1.5 * GameData.LIT_DAMAGE_MUL
	var shots := (hp0 - main.enemies.hp[target]) / per_shot
	_check(shots >= 4.5, "Blaze Fire turret fires fast (~%.0f shots in 3 s)" % shots)


# ---------------------------------------------------------------- art

func _test_art() -> void:
	print("art")
	var ok_tex := true
	for name in PixelArt.SPRITES.keys() + ["mother"]:
		for v in PixelArt.variant_count(name):
			var t := PixelArt.tex(name, v)
			ok_tex = ok_tex and t != null and t.get_width() > 2 and t.get_height() > 2
	_check(ok_tex, "every sprite and colour variant builds a texture")
	var icons := true
	for d in GameData.WEAPONS:
		icons = icons and PixelArt.has(d.icon) and PixelArt.has(d.evolution.icon)
	for d in GameData.PASSIVES:
		icons = icons and PixelArt.has(d.icon)
	_check(icons, "every weapon, evolution and passive has an icon")
	var enemy_variants := true
	for id in ["shade", "wisp", "brute", "stalker", "snuffer"]:
		enemy_variants = enemy_variants and PixelArt.variant_count(id) == 3
	_check(enemy_variants, "each regular enemy has 3 colour variants")
	var glow := PixelArt.image("shade", 0, PixelArt.GLOW)
	var lit_px := 0
	for y in glow.get_height():
		for x in glow.get_width():
			lit_px += 1 if glow.get_pixel(x, y).a > 0.0 else 0
	_check(lit_px == 8, "glow layer keeps only the eyes (%d px)" % lit_px)
	var en := Enemies.new()
	var vs := {}
	for i in 60:
		en.spawn(Vector2.ZERO, "shade", 1.0)
		vs[en.variant[i]] = true
	en.free()
	_check(vs.size() == 3, "spawned enemies use all colour variants")


# ---------------------------------------------------------------- meta: save, village, heroes

func _test_meta() -> void:
	print("meta")
	var r := GameData.embers_for_run(300.0, 1000, 1, 5, false)
	_check(r[0] == 100 + 50 + 20 + 60, "embers formula (%d for a 5 min run)" % r[0])
	_check(GameData.embers_for_run(600.0, 0, 0, 0, true)[1]["dawn"] == 150, "dawn bonus for a win")

	Save.reset()
	var forge: HouseDef = GameData.HOUSES[0]
	Save.data["embers"] = 100
	_check(Save.buy_house(forge) and Save.house_level("forge") == 1 and Save.embers() == 60, "buy Forge Lv1 for 40")
	_check(not Save.buy_house(forge) and Save.house_level("forge") == 1, "can't buy Lv2 without 90 Embers")
	Save.data["houses"]["forge"] = forge.max_level
	_check(Save.next_cost(forge) == -1 and not Save.buy_house(forge), "maxed house can't be bought")
	Save.write()
	Save.data = {}
	Save.ensure()
	_check(Save.house_level("forge") == forge.max_level and Save.embers() == 60, "save survives a reload")

	# village bonuses apply to the run
	Save.reset()
	Save.data["houses"] = {"forge": 3, "infirmary": 2, "oil_press": 5, "moth_house": 1}
	Save.write()
	var main := await _fresh(true, false)
	_check(is_equal_approx(main.mods["might"], 1.18), "Forge Lv3: damage +18%")
	_check(is_equal_approx(main.p_max_hp, 124.0) and is_equal_approx(main.p_hp, 124.0), "Infirmary Lv2: max HP 124")
	_check(is_equal_approx(main.drain_mul, 0.6), "Oil Press Lv5: lantern burns 40% slower")
	_check(is_equal_approx(main.p_magnet, Main.BASE_MAGNET * 1.12), "Moth House Lv1: pickup +12%")

	# heroes
	Save.reset()
	var wren: CharacterDef = GameData.hero("wren")
	_check(not Save.select_hero("wren"), "locked hero can't be chosen")
	Save.data["embers"] = 300
	_check(Save.buy_hero(wren) and Save.hero() == "wren" and Save.embers() == 50, "unlock Wren for 250 and choose her")
	Save.write()
	main = await _fresh(true, false)
	_check(main.weapons.list.size() == 1 and main.weapons.list[0].base_id == "boomerang", "Wren starts with Crescent")
	_check(is_equal_approx(main.p_speed, Main.BASE_SPEED * 1.15) and is_equal_approx(main.p_max_hp, 80.0),
		"Wren is faster and frailer")

	# a run ends: Embers awarded once, Market bonus applies
	Save.reset()
	Save.data["houses"] = {"market": 2}
	Save.write()
	main = await _fresh(true, false)
	main.t = 120.0
	main.kills = 300
	main._end(Main.State.OVER)
	main._end(Main.State.OVER)
	var expect := int(round((30 + 20) * 1.2))
	_check(main.embers_gained == expect and Save.embers() == expect and Save.data["runs"] == 1,
		"run end awards %d Embers once (Market +20%%)" % expect)

	# village screen
	Save.reset()
	Save.data["embers"] = 540
	var v: Village = load("res://village.tscn").instantiate()
	root.add_child(v)
	await process_frame
	v.tap(v.house_card_rect(1).get_center())
	_check(Save.house_level("infirmary") == 1 and Save.embers() == 500, "tap a house card to light it")
	v.tap(v.hero_rect(2).get_center())
	_check(Save.hero() == "bram" and Save.embers() == 0, "tap a locked hero to unlock Bram")
	v.tap(v.house_card_rect(0).get_center())
	_check(Save.house_level("forge") == 0 and v.toast == "Not enough Embers", "can't buy without Embers")
	var inside := Rect2(Vector2.ZERO, v.size)
	_check(inside.encloses(v.play_rect()) and inside.encloses(v.hero_rect(2))
		and v.house_card_rect(4).end.y < v.hero_rect(0).position.y, "village layout fits the screen")
	v.free()
	Save.reset()


# ---------------------------------------------------------------- M4: sound, numbers, shake, pause

func _test_juice() -> void:
	print("juice")
	Save.reset()
	var built := true
	for n in Sfx.names():
		var st := Sfx.stream(n)
		built = built and st != null and st.data.size() > 200
	_check(built, "all %d sound effects synthesise" % Sfx.names().size())
	var m: AudioStreamWAV = Sfx._music()
	_check(m.loop_mode == AudioStreamWAV.LOOP_FORWARD and m.data.size() > 100000, "ambient music loop builds")
	Sfx._ensure_pool()
	await process_frame
	_check(Sfx.play("levelup"), "a sound plays")
	_check(Sfx.play("hit") and not Sfx.play("hit"), "rapid repeats of one sound are throttled")
	Save.toggle_setting("sfx")
	_check(not Sfx.play("chest"), "Sound off: nothing plays")
	Save.reset()

	var main := await _fresh()
	main.weapons.list.clear()
	var e := main.enemies.spawn(main.p_pos + Vector2(100, 0), "brute", 1e6)
	main.enemies.step(DT, main.p_pos, Main.P_RADIUS, main.light_radius())
	main.enemies.hit(e, 12.0, Vector2.ZERO)
	_check(main.fx.num_pos.size() == 1 and main.fx.num_val[0] == roundi(12.0 * GameData.LIT_DAMAGE_MUL),
		"a hit shows a damage number (gold when lit)")
	for i in 200:
		main.enemies.hit(e, 5.0, Vector2.ZERO)
	_check(main.fx.num_pos.size() == Fx.NUM_MAX, "damage numbers are capped at %d" % Fx.NUM_MAX)
	main.enemies.hit(e, 5.0, Vector2.ZERO, false)
	main.enemies.hp[e] = 0.0
	main.step(DT)
	_check(main.fx.bit_pos.size() > 0, "dying enemies burst into pixels")

	main.pause_option(Main.PAUSE_OPTIONS.find("numbers"))
	var before: int = main.fx.num_pos.size()
	main.enemies.spawn(main.p_pos + Vector2(100, 0), "brute", 1e6)
	main.enemies.hit(main.enemies.count() - 1, 5.0, Vector2.ZERO)
	_check(not main.fx.numbers_on and not Save.setting("numbers") and main.fx.num_pos.size() <= before,
		"Damage numbers can be turned off (and it is saved)")

	# shake
	main = await _fresh()
	main.damage_player(5.0)
	_check(main.trauma > 0.3, "getting hit shakes the screen")
	main = await _fresh()
	Save.toggle_setting("shake")
	main.damage_player(5.0)
	_check(main.trauma == 0.0, "Screen shake off: no shake")
	Save.reset()

	# pause
	main = await _fresh()
	main.set_process(true)
	main.pause()
	var t0: float = main.t
	await process_frame
	await process_frame
	_check(main.state == Main.State.PAUSED and main.t == t0, "paused: time stands still")
	main.pause_option(Main.PAUSE_OPTIONS.find("resume"))
	_check(main.state == Main.State.PLAY, "Resume continues the run")
	main.set_process(false)
	main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(main.state == Main.State.PAUSED, "switching away from the app pauses")
	main.resume()
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = main.hud.pause_center()
	main._input(tap)
	_check(main.state == Main.State.PAUSED and not main.joy_active, "tap the pause button")
	tap.position = main.hud.pause_option_rect(0).get_center()
	main._input(tap)
	_check(main.state == Main.State.PLAY, "tap Resume in the pause menu")
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	main._input(esc)
	_check(main.state == Main.State.PAUSED, "Esc pauses")
	var inside := Rect2(Vector2.ZERO, main.hud.size)
	_check(inside.encloses(main.hud.pause_option_rect(Main.PAUSE_OPTIONS.size() - 1)), "pause menu fits the screen")


# ---------------------------------------------------------------- perf

func _test_perf() -> void:
	print("perf")
	var main := await _fresh()
	main.weapons.list.clear()
	for d in GameData.WEAPONS:
		main.weapons.add(d.evolution, main)
	for i in GameData.MAX_ENEMIES:
		var kind: String = ["shade", "wisp", "brute", "stalker"][i % 4]
		main.enemies.spawn(main.p_pos + Vector2.from_angle(i * 2.4) * (60.0 + i * 1.1), kind, 1e9)
	main.p_max_hp = 1e9
	main.p_hp = 1e9
	var t0 := Time.get_ticks_usec()
	var frames := 180
	for i in frames:
		main.step(DT)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	print("  perf: %.2f ms per step, %d enemies, 6 evolved weapons, %d projectiles"
		% [ms, main.enemies.count(), main.shots.count()])
	_check(ms < 10.0, "simulation step under 10 ms on desktop")


# ---------------------------------------------------------------- helpers

## A fresh run. With quiet = true, the timeline spawns nothing (isolated tests).
func _fresh(quiet := true, reset_save := true) -> Main:
	if reset_save:
		Save.reset()
	for n in root.get_children():
		if n is Main:
			n.free()
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.rng.seed = 42
	if quiet:
		var w := WaveTimeline.new()
		w.phases = [{"t": 0.0, "rate": 0.0, "weights": {"shade": 1.0}}]
		w.events = []
		main.waves = w
	return main


func _check(cond: bool, label: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + label)
	ok = ok and cond
