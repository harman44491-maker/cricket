extends SceneTree
## Shows the imported player model at match size and saves frames of its clip.

func _init() -> void:
	await process_frame
	var ps: PackedScene = load("res://assets/players/player_cricket_anim.glb")
	var model := ps.instantiate()
	root.add_child(model)
	var bounds := _bounds(model)
	print("MODEL BOUNDS pos=", bounds.position, " size=", bounds.size)
	var height: float = maxf(bounds.size.y, 0.001)
	var target := 1.83
	model.scale = Vector3.ONE * (target / height)
	print("SCALED BY ", target / height)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 1.2
	we.environment = env
	root.add_child(we)

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.current = true
	cam.position = Vector3(2.4, 1.4, 2.6)
	cam.look_at(Vector3(0.0, 0.95, 0.0))

	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.5

	var ap: AnimationPlayer = null
	for a in model.find_children("*", "AnimationPlayer", true, false):
		ap = a
	if ap:
		ap.play("Virat Playing Cricket")
	for step in 4:
		if ap:
			ap.seek(float(step) * 1.4, true)
		await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("user://glb_%d.png" % step)
		print("SAVED ", step)
	quit(0)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var box: AABB = m.global_transform * m.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out
