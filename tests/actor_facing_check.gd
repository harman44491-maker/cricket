extends SceneTree
## Which way does the new model face, and which way does the bat point?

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
	actor.play("stance", 0.0)
	await process_frame
	await process_frame

	var h: Node3D = actor.hand_r()
	var gb: Basis = h.global_transform.basis
	print("HAND_ORIGIN ", h.global_position)
	print("HAND_X ", gb.x)
	print("HAND_Y ", gb.y)
	print("HAND_Z ", gb.z)
	print("ACTOR_YAW ", actor.rotation.y, " BODY_YAW ", actor.get_node("body").rotation.y)
	if actor.bat:
		print("BAT_POS ", actor.bat.global_position)

	for view in [["front_pz", Vector3(0, 1.3, 4.0)], ["back_nz", Vector3(0, 1.3, -4.0)]]:
		var v: Array = view
		cam.position = v[1]
		cam.look_at(Vector3(0, 1.0, 0))
		await process_frame
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("user://facing_%s.png" % v[0])
		print("SAVED ", v[0])
	quit(0)
