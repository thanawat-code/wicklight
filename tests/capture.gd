extends SceneTree
## Renders scripted moments and saves screenshots (needs a window, not --headless).
## Run: godot --path . -s tests/capture.gd -- <out_dir>

const DT := 1.0 / 60.0


func _initialize() -> void:
	Save.path = "user://tool_save.json"     # keep the real save untouched
	Save.reset()
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://"
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.auto_pause = false
	main.rng.seed = 3
	# mid game: walk in a circle for 4 minutes, auto-picking upgrades
	for i in 60 * 240:
		if main.state == Main.State.LEVELUP:
			main.pick(i % main.choices.size())
		main.joy_active = true
		main.joy_origin = Vector2(360, 1000)
		main.joy_vec = Vector2.from_angle(i / 300.0) * 0.8
		main.p_hp = main.p_max_hp
		main.step(DT)
	main.state = Main.State.PLAY
	main.pending_levelups = 0
	await _shot(out + "/m2_1_midgame.png")

	# every weapon, then the first boss shows up
	for d in GameData.WEAPONS:
		var w := main.weapons.get_weapon(d.id)
		if w == null and main.weapons.list.size() < GameData.MAX_WEAPONS:
			w = main.weapons.add(d, main)
		if w:
			w.level = 5
	main.joy_active = false
	main.joy_vec = Vector2.ZERO
	main.run_event({"t": 0.0, "type": "boss", "kind": "warden", "count": 1})
	var b := main.enemies.boss_index()
	main.enemies.pos[b] = main.p_pos + Vector2(0, -260)
	for i in 60 * 4 + 20:
		main.p_hp = main.p_max_hp
		if main.state == Main.State.LEVELUP:
			main.pick(0)
		main.step(DT)
	main.banner_t = 2.0
	await _shot(out + "/m2_2_boss.png")

	# a level-up with weapon and passive cards
	main.add_xp(main.xp_next)
	await _shot(out + "/m2_3_levelup.png")
	print("t=%.0f kills=%d level=%d enemies=%d weapons=%d passives=%s" % [main.t, main.kills, main.level,
		main.enemies.count(), main.weapons.list.size(), main.passives])
	quit()


func _shot(path: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
