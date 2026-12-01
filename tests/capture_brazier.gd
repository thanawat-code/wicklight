extends SceneTree
## Screenshots of braziers: lighting one, and a lit one beside the player at night (needs a window).
## Run: godot --path . -s tests/capture_brazier.gd -- <out_dir>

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
	main.rng.seed = 4
	# survive a while near the start brazier
	for i in 60 * 200:
		if main.state == Main.State.LEVELUP:
			main.pick(0)
		main.p_hp = main.p_max_hp
		main.joy_vec = Vector2.from_angle(i / 300.0) * 0.4
		main.step(DT)
	main.state = Main.State.PLAY
	main.pending_levelups = 0
	main.joy_vec = Vector2.ZERO
	# walk onto the start brazier and light it halfway
	main.p_pos = Braziers.START_POS
	main.fuel = 40.0
	for i in 50:
		main.p_hp = main.p_max_hp
		main.step(DT)
	await _shot(out + "/brazier_1_lighting.png")
	for i in 60 * 2:
		main.p_hp = main.p_max_hp
		main.step(DT)
	# step away so both lights show; the lured pack closes in
	main.p_pos = Braziers.START_POS + Vector2(-60, 230)
	for i in 70:
		main.p_hp = main.p_max_hp
		main.step(DT)
	await _shot(out + "/brazier_2_lit.png")
	# stand inside a lit Verdant (green) brazier to show its buff
	var bz := main.braziers
	for x in range(-12, 12):
		for y in range(-12, 12):
			var c := Vector2i(x, y)
			var p = bz.pos_of(c)
			if p != null and c != Vector2i.ZERO and bz.fire_of(c) == Braziers.VERDANT:
				var b := bz.info(c)
				b["lit"] = true
				b["burn"] = 25.0
				main.p_pos = p + Vector2(40, 60)
				for i in 40:
					main.p_hp = main.p_max_hp * 0.6
					main.step(DT)
				await _shot(out + "/brazier_3_verdant.png")
				quit()
				return
	quit()


func _shot(path: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
