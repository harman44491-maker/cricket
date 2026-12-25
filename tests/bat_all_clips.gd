extends SceneTree
## Renders three frames of all 14 clips in two sheets, and prints whether the
## bat is shown in the clip.

const CLIPS := ["idle", "stance", "drive", "pull", "cut", "defend", "run", "runup", "bowl_pace", "bowl_spin", "throw", "catch", "dive", "celebrate", "appeal"]
const FRAMES := 3
const W := 240
const H := 320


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

	var sheets: Array[Image] = []
	var rows := 0
	var sheet := Image.create(W * FRAMES, H * 7, false, Image.FORMAT_RGBA8)
	for clip in CLIPS:
		# a batsman plays all of these clips, so the bat must stay in his hand
		var kind := "batsman"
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
		for i in FRAMES:
			actor.anim.seek(len_s * float(i) / float(FRAMES), true)
			await process_frame
			await process_frame
			await process_frame
			var img := root.get_viewport().get_texture().get_image()
			if img.get_width() != W or img.get_height() != H:
				img.resize(W, H)
			sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(W * i, H * rows))
		print("CLIP ", clip, " kind ", kind, " bat ", actor.bat != null and actor.bat.visible)
		rows += 1
		actor.queue_free()
		await process_frame
		if rows == 7:
			sheet.save_png("user://allclips_%d.png" % sheets.size())
			print("SAVED sheet ", sheets.size())
			sheets.append(sheet)
			sheet = Image.create(W * FRAMES, H * 7, false, Image.FORMAT_RGBA8)
			rows = 0
	if rows > 0:
		sheet.save_png("user://allclips_%d.png" % sheets.size())
		print("SAVED sheet ", sheets.size())
	quit(0)
