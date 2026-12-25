extends SceneTree
## Checks the helmet is on the batsman only, and that players look different.


func _init() -> void:
	await process_frame
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 1.1
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.4

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.current = true
	cam.position = Vector3(0.0, 1.4, -4.6)
	cam.look_at(Vector3(0.0, 1.1, 0.0))

	var kinds := ["batsman", "keeper", "fielder", "bowler"]
	var names := ["Test Batsman", "Test Keeper", "Test Fielder", "Test Bowler"]
	var skins := [Color(0.78, 0.58, 0.42), Color(0.62, 0.42, 0.28), Color(0.5, 0.33, 0.22), Color(0.9, 0.75, 0.62)]
	var strip := Image.create(320 * kinds.size(), 460, false, Image.FORMAT_RGBA8)
	for i in kinds.size():
		var a := PlayerActor.new()
		root.add_child(a)
		a.setup(kinds[i], {}, {"name": names[i]}, 1.0, skins[i])
		a.global_position = Vector3((i - 1.5) * 1.1, 0.0, 0.0)
		a.play("idle", 0.0)
		var helm := a.find_child("Helmet", true, false)
		print("LOOK ", kinds[i], " helmet ", helm.visible if helm else "none", " mesh ",
			a.find_child("Player_Body", true, false) != null)
		await process_frame
		await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		if img.get_width() != 320 or img.get_height() != 460:
			img.resize(320, 460)
		strip.blit_rect(img, Rect2i(0, 0, 320, 460), Vector2i(320 * i, 0))
	strip.save_png("user://looks.png")
	print("SAVED looks")
	quit(0)
