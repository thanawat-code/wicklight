extends SceneTree
## Screenshots of combat juice (damage numbers, pixel bursts) and the pause menu (needs a window).
## Run: godot --path . -s tests/capture_juice.gd -- <out_dir>

const DT := 1.0 / 60.0


func _initialize() -> void:
	Save.path = "user://tool_save.json"     # keep the real save untouched
	Save.reset()
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.auto_pause = false
	main.rng.seed = 21
	for i in 60 * 130:
		if main.state == Main.State.LEVELUP:
			main.pick(0)
		main.p_hp = main.p_max_hp
		main.joy_vec = Vector2.from_angle(i / 500.0) * 0.3
		main.step(DT)
	main.state = Main.State.PLAY
	main.pending_levelups = 0
	main.joy_vec = Vector2.ZERO
	main.flare()
	for i in 8:
		main.step(DT)
	await _shot(out + "/juice_1_combat.png")
	main.pause()
	await _shot(out + "/juice_2_pause.png")
	quit()


func _shot(path: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
