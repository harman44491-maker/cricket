extends SceneTree
## Renders the bat that comes from its own file, held in the hands.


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

	var actor := PlayerActor.new()
	root.add_child(actor)
	actor.setup("batsman", {})
	if actor.bat == null:
		print("NO_BAT")
		quit(1)
		return
	var model := actor.bat.get_node_or_null("BatModel")
	print("BAT_MODEL ", model != null)
	var local := actor._local_bounds(model)
	print("LOCAL_BOX pos ", local.position, " size ", local.size)

	for clip in ["stance", "drive"]:
		actor.play(clip, 0.0)
		var len_s: float = actor.anim.get_animation(clip).length
		var frames := 4
		var strip := Image.create(400 * frames, 500, false, Image.FORMAT_RGBA8)
		for i in frames:
			actor.anim.seek(len_s * float(i) / float(frames), true)
			await process_frame
			await process_frame
			await process_frame
			cam.position = Vector3(2.2, 1.4, 2.4)
			cam.look_at(Vector3(0.0, 1.0, 0.0))
			await process_frame
			await process_frame
			var img := root.get_viewport().get_texture().get_image()
			if img.get_width() != 400 or img.get_height() != 500:
				img.resize(400, 500)
			strip.blit_rect(img, Rect2i(0, 0, 400, 500), Vector2i(400 * i, 0))
		strip.save_png("user://bat_%s.png" % clip)
		print("SAVED ", clip)
	quit(0)
