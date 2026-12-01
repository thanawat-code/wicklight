extends SceneTree
## Screenshots of the village (new save, progressed save) and the run's end screen (needs a window).
## Run: godot --path . -s tests/capture_village.gd -- <out_dir>


func _initialize() -> void:
	Save.path = "user://tool_save.json"     # keep the real save untouched
	Save.reset()
	var out: String = OS.get_cmdline_user_args()[0]
	var v: Village = load("res://village.tscn").instantiate()
	root.add_child(v)
	await _shot(out + "/village_1_new.png")
	Save.data["houses"] = {"forge": 3, "infirmary": 1, "moth_house": 2}
	Save.data["heroes"] = ["keeper", "wren"]
	Save.data["hero"] = "wren"
	Save.data["embers"] = 380
	await _shot(out + "/village_2_progress.png")
	v.free()
	# end of a run
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.auto_pause = false
	main.t = 412.0
	main.kills = 1870
	main.level = 24
	main.bosses_killed = 1
	main.braziers.lit_total = 6
	main._end(Main.State.OVER)
	main.ui_lock = 0.0
	await _shot(out + "/village_3_end.png")
	quit()


func _shot(path: String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
