extends SceneTree
## Saves a strip of the bowling clip, so the whole delivery can be seen.

const TIMES := [0.35, 0.9, 1.5, 2.1, 2.7, 3.3]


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
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.position = Vector3(-4.2, 1.8, 2.2)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	cam.current = true
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-45, 40, 0)
	sun.light_energy = 1.4
	var actor := PlayerActor.new()
	root.add_child(actor)
	actor.setup("bowler", {"shirt": Color(0.12, 0.32, 0.72), "trim": Color(0.98, 0.55, 0.12), "pants": Color(0.1, 0.22, 0.5)}, {"name": "Test"}, 1.0, CharacterBuilder.M_SKIN, true)
	for i in TIMES.size():
		actor.play("bowl_pace", 0.0)
		actor.anim.seek(TIMES[i], true)
		await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("user://bowl_t%d.png" % i)
		print("BOWL ", i, " at ", TIMES[i])
	quit(0)
