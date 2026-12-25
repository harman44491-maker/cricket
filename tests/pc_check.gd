extends SceneTree
## Loads assets/players/player_cricket.glb, prints rig facts and saves 3 views.

func _init() -> void:
	await process_frame
	var ps: PackedScene = load("res://assets/players/player_cricket.glb")
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
	var model := ps.instantiate()
	root.add_child(model)

	var skel: Skeleton3D = null
	var meshes := 0
	var tris := 0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		meshes += 1
		if m.mesh:
			tris += m.mesh.get_faces().size() / 3
	for s in model.find_children("*", "Skeleton3D", true, false):
		skel = s
	var bones := []
	if skel:
		for i in skel.get_bone_count():
			bones.append(skel.get_bone_name(i))
	print("MESHES ", meshes, " TRIS ", tris)
	print("BONES ", bones.size())
	print("BONE_LIST ", bones)
	print("ANIMS ", model.find_children("*", "AnimationPlayer", true, false).size())

	var bounds := _bounds(model)
	print("BOUNDS pos=", bounds.position, " size=", bounds.size)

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
	cam.fov = 38
	cam.current = true

	var mid := bounds.position.y + bounds.size.y * 0.55
	var views := [
		["front", Vector3(0.0, mid, 3.6)],
		["side", Vector3(3.2, mid, 1.4)],
		["back", Vector3(-1.6, mid, -3.2)],
	]
	for v in views:
		cam.position = v[1]
		cam.look_at(Vector3(0.0, mid, 0.0))
		await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("user://pc_%s.png" % v[0])
		print("SAVED ", v[0])
	quit(0)


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		var box: AABB = m.global_transform * m.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out
