extends SceneTree
## Saves one picture per animation clip, so the poses can be checked.

const CLIPS := [
	["idle", 0.8], ["stance", 0.6], ["run", 0.2], ["runup", 0.3],
	["bowl_pace", 0.66], ["bowl_spin", 0.66], ["throw", 0.45], ["catch", 0.4],
	["dive", 0.6], ["celebrate", 0.3], ["drive", 0.55], ["pull", 0.55],
]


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
	cam.fov = 38
	cam.position = Vector3(3.2, 1.7, 4.6)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	cam.current = true

	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.4

	var actor := PlayerActor.new()
	root.add_child(actor)
	var kit := {"shirt": Color(0.12, 0.32, 0.72), "trim": Color(0.98, 0.55, 0.12), "pants": Color(0.1, 0.22, 0.5)}
	actor.setup("batsman", kit, {"name": "Test"}, 1.0, CharacterBuilder.M_SKIN, true)
	for c in CLIPS:
		var clip: String = c[0]
		var t: float = c[1]
		actor.play(clip, 0.0)
		actor.anim.seek(t, true)
		await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("user://pose_%s.png" % clip)
		print("POSE ", clip, " at ", t)
	quit(0)
