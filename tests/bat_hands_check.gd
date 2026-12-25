extends SceneTree
## Close-up of both hands and the bat grip, frame by frame, per shot.

const CLIPS := ["drive", "pull", "cut", "defend"]
const FRAMES := 4
const W := 360
const H := 360


func _init() -> void:
	await process_frame
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.6, 0.75, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.95, 1.0)
	env.ambient_light_energy = 1.2
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-40, 20, 0)
	sun.light_energy = 1.5

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30
	cam.current = true

	for clip in CLIPS:
		var actor := PlayerActor.new()
		root.add_child(actor)
		actor.setup("batsman", {})
		actor.play(clip, 0.0)
		await process_frame
		var len_s: float = actor.anim.get_animation(clip).length
		var strip := Image.create(W * FRAMES, H, false, Image.FORMAT_RGBA8)
		for i in FRAMES:
			actor.anim.seek(len_s * float(i) / float(FRAMES), true)
			await process_frame
			var hand: Vector3 = actor.hand_r().global_position
			cam.position = hand + Vector3(0.9, 0.25, -0.9)
			cam.look_at(hand)
			await process_frame
			await process_frame
			var img := root.get_viewport().get_texture().get_image()
			if img.get_width() != W or img.get_height() != H:
				img.resize(W, H)
			strip.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(W * i, 0))
		strip.save_png("user://bathands_%s.png" % clip)
		print("SAVED ", clip)
		actor.queue_free()
		await process_frame
	quit(0)
