extends SceneTree
## Puts the game's PlayerActor in a scene, plays clips and saves a strip of
## frames per clip to user://motion_<clip>.png so the motion can be looked at.

const CLIPS := ["stance", "drive", "run", "bowl_pace", "catch"]
const FRAMES := 6
const W := 420
const H := 620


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

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.35, 0.6, 0.3)
	ground.material_override = gm
	root.add_child(ground)

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.current = true
	cam.position = Vector3(3.0, 1.6, 3.4)
	cam.look_at(Vector3(0.0, 0.95, 0.0))

	var actor := PlayerActor.new()
	root.add_child(actor)
	actor.setup("batsman", {})
	print("CLIP_LIST ", actor.anim.get_animation_list() if actor.anim else "NONE")
	if actor.anim == null:
		print("NO ANIM")
		quit(1)
		return
	print("BAT ", actor.bat != null, " at ", actor.bat.global_position if actor.bat else Vector3.ZERO)
	print("HAND ", actor.hand_r().global_position if actor.hand_r() else Vector3.ZERO)

	for clip in CLIPS:
		if actor.anim.get_animation_list().has(clip) == false:
			print("MISSING ", clip)
			continue
		actor.play(clip, 0.0)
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
		strip.save_png("user://motion_%s.png" % clip)
		print("SAVED ", clip)
	quit(0)
