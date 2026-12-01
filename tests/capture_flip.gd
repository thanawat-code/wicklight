extends SceneTree
## Check that sprites stay on their hitboxes when facing left or right (needs a window).
## Draws each hitbox as a ring over the scene. Run: godot --path . -s tests/capture_flip.gd -- <out_dir>


class Rings extends Node2D:
	var main: Main

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		draw_arc(main.p_pos, Main.P_RADIUS, 0.0, TAU, 32, Color.RED, 2.0)
		for i in main.enemies.count():
			draw_arc(main.enemies.pos[i], main.enemies.radius[i], 0.0, TAU, 32, Color.RED, 2.0)


func _initialize() -> void:
	Save.path = "user://tool_save.json"     # keep the real save untouched
	Save.reset()
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.auto_pause = false
	main.weapons.list.clear()
	var rings := Rings.new()
	rings.main = main
	main.add_child(rings)
	# enemies on both sides so some face left, some right
	var kinds := ["shade", "wisp", "brute", "stalker", "snuffer"]
	for k in kinds.size():
		var e := main.enemies.spawn(main.p_pos + Vector2(-150, -120 + k * 60), kinds[k], 1e6)
		main.enemies.speed[e] = 0.0
		e = main.enemies.spawn(main.p_pos + Vector2(150, -120 + k * 60), kinds[k], 1e6)
		main.enemies.speed[e] = 0.0
	main.p_face = Vector2.LEFT
	main.step(1.0 / 60.0)
	await _shot(out + "/flip_left.png")
	main.p_face = Vector2.RIGHT
	main.step(1.0 / 60.0)
	await _shot(out + "/flip_right.png")
	quit()


func _shot(path: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
