extends SceneTree
## Screenshots of the light mechanic: full lantern, nearly empty, and a flare (needs a window).
## Run: godot --path . -s tests/capture_light.gd -- <out_dir>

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
	main.rng.seed = 9
	for i in 60 * 150:
		if main.state == Main.State.LEVELUP:
			main.pick(0)
		main.joy_active = true
		main.joy_origin = Vector2(360, 1000)
		main.joy_vec = Vector2.from_angle(i / 400.0) * 0.5
		main.p_hp = main.p_max_hp
		main.fuel = 100.0
		main.step(DT)
	main.state = Main.State.PLAY
	main.pending_levelups = 0
	main.joy_active = false
	main.joy_vec = Vector2.ZERO
	for i in 90:                      # let the horde close in
		main.p_hp = main.p_max_hp
		main.step(DT)
	await _shot(out + "/light_1_full.png")
	main.fuel = 12.0
	for i in 30:
		main.p_hp = main.p_max_hp
		main.step(DT)
	await _shot(out + "/light_2_low.png")
	main.fuel = 80.0
	main.flare()
	for i in 6:
		main.step(DT)
	await _shot(out + "/light_3_flare.png")
	quit()


func _shot(path: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
