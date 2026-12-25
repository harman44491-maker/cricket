extends SceneTree
## Renders a strip of frames for the shots and the bowling clips, so the bat in
## the hands can be checked clip by clip.

const CLIPS := [["pull", "batsman"], ["cut", "batsman"], ["defend", "batsman"], ["runup", "bowler"], ["bowl_pace", "bowler"]]
const FRAMES := 4
const W := 340
const H := 460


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
	cam.fov = 38
	cam.current = true
	cam.position = Vector3(1.9, 1.35, -2.9)
	cam.look_at(Vector3(0.0, 1.0, 0.0))

	for entry in CLIPS:
		var clip: String = entry[0]
		var kind: String = entry[1]
		var actor := PlayerActor.new()
		root.add_child(actor)
		actor.setup(kind, {})
		if actor.anim == null or actor.anim.get_animation_list().has(clip) == false:
			print("MISSING ", clip)
			actor.queue_free()
			continue
		actor.play(clip, 0.0)
		await process_frame
		var len_s: float = actor.anim.get_animation(clip).length
		var strip := Image.create(W * FRAMES, H, false, Image.FORMAT_RGBA8)
		for i in FRAMES:
			actor.anim.seek(len_s * float(i) / float(FRAMES), true)
			await process_frame
			await process_frame
			await process_frame
			var img := root.get_viewport().get_texture().get_image()
			if img.get_width() != W or img.get_height() != H:
				img.resize(W, H)
			strip.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(W * i, 0))
		strip.save_png("user://batclip_%s.png" % clip)
		print("SAVED ", clip, " bat_visible ", actor.bat != null and actor.bat.visible)
		actor.queue_free()
		await process_frame
	quit(0)
