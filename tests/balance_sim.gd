extends SceneTree
## Plays full runs with a simple bot and reports how long it survives (rough difficulty check).
## The bot steps away from nearby enemies, drifts toward shards, and picks level-ups at random.
## Run: godot --headless --path . -s tests/balance_sim.gd -- [runs]

const DT := 1.0 / 30.0


func _initialize() -> void:
	Save.path = "user://tool_save.json"     # keep the real save untouched
	Save.reset()
	var args := OS.get_cmdline_user_args()
	var runs := int(args[0]) if args.size() > 0 else 2
	for r in runs:
		var main: Main = load("res://main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		main.set_process(false)
		main.rng.seed = 100 + r
		seed(100 + r)
		var notes := []
		var fuel_sum := 0.0
		var frames := 0
		var boss_seen := {}
		while main.state != Main.State.OVER and main.state != Main.State.WON:
			if main.state == Main.State.LEVELUP:
				main.pick(_bot_pick(main))
				continue
			main.joy_vec = _bot_dir(main)
			if main.can_flare() and main.fuel > 50.0 and (main.enemies.query(main.p_pos, 150.0).size() >= 12
					or main.enemies.boss_index() >= 0 and main.hazards.count() > 0):
				main.flare()
			fuel_sum += main.fuel
			frames += 1
			main.step(DT)
			var b := main.enemies.boss_index()
			if b >= 0:
				var id: String = main.enemies.defs[main.enemies.def_i[b]].id
				if not boss_seen.has(id):
					boss_seen[id] = main.t
			for id in boss_seen.keys():
				if boss_seen[id] is float and (b < 0 or main.enemies.defs[main.enemies.def_i[b]].id != id):
					notes.append("%s killed in %.0fs" % [id, main.t - boss_seen[id]])
					boss_seen[id] = "done"
			if int(main.t) % 60 == 0 and int(main.t - DT) % 60 != 0:
				notes.append("%d:00 lv%d hp%.0f/%.0f fuel%.0f alive=%d" % [int(main.t) / 60, main.level, main.p_hp,
					main.p_max_hp, main.fuel, main.enemies.count()])
		var evolved := []
		for w in main.weapons.list:
			evolved.append(w.def.name + ("" if w.is_evolved() else " %d" % w.level))
		print("run %d: %s at %d:%02d, level %d, kills %d" % [r, "WON" if main.state == Main.State.WON else "DIED",
			int(main.t) / 60, int(main.t) % 60, main.level, main.kills])
		print("   light: avg fuel %.0f, %d flares, %.0f s cold, %d braziers lit" % [fuel_sum / maxi(1, frames),
			main.flares_used, main.cold_time, main.braziers.lit_total])
		print("   weapons: ", ", ".join(evolved))
		print("   passives: ", main.passives)
		for n in notes:
			print("   ", n)
		main.free()
	quit()


## Like a focused player: level owned weapons, take the passives they evolve with, keep 3-4 weapons.
func _bot_pick(main: Main) -> int:
	var best := 0
	var best_score := -1.0
	var wanted := {}
	for w in main.weapons.list:
		wanted[w.def.evolve_with] = true
	for i in main.choices.size():
		var id: String = main.choices[i]
		var score := main.rng.randf()
		if id.begins_with("w:"):
			score += 3.0 if main.weapons.get_weapon(id.substr(2)) else (2.0 if main.weapons.list.size() < 4 else 0.0)
		elif id.begins_with("p:"):
			score += 2.5 if wanted.has(id.substr(2)) else 1.0
		if score > best_score:
			best_score = score
			best = i
	return best


func _bot_dir(main: Main) -> Vector2:
	var away := Vector2.ZERO
	var en := main.enemies
	for i in en.query(main.p_pos, 110.0):
		var off: Vector2 = main.p_pos - en.pos[i]
		away += off / maxf(off.length_squared(), 100.0) * 1000.0
	for i in main.hazards.count():
		var off: Vector2 = main.p_pos - main.hazards.pos[i]
		if off.length() < 120.0:
			away += off / maxf(off.length_squared(), 100.0) * 2000.0
	var toward := Vector2.ZERO
	var best := 1e12
	for i in main.gems.count():
		var d := main.p_pos.distance_squared_to(main.gems.pos[i])
		if d < best:
			best = d
			toward = (main.gems.pos[i] - main.p_pos).normalized()
	# braziers: refuel in a lit one when low, light nearby ones when it's calm
	var bz := main.braziers
	var goal = null
	if main.fuel < 50.0:
		for l in bz.lit_lights():
			if main.p_pos.distance_to(l[0]) < 450.0:
				goal = l[0]
	if goal == null and away.length() < 0.5:
		var u = bz.nearest_unlit(main.p_pos, 450.0)
		if u != null:
			goal = u
	if goal != null:
		var gd: float = main.p_pos.distance_to(goal)
		toward = Vector2.ZERO if gd < 20.0 else main.p_pos.direction_to(goal)
	var v := away + toward * 1.5
	if v.length() < 0.1:
		v = Vector2.from_angle(main.t * 0.3)
	return v.normalized()
