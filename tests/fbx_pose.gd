extends SceneTree

# Renders one imported FBX clip at several times, so the motion can be judged.

var frame := 0
var times: Array = [0.5, 1.5, 2.5, 3.5, 4.5, 5.5]
var clip := "Cricket_Bowling"
var ap: AnimationPlayer
var cam: Camera3D
var holder: Node3D


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			clip = a.split("=")[1]
	print("CLIP ", clip)
	var ps: PackedScene = load("res://assets/players/actions/" + clip + ".fbx")
	holder = ps.instantiate()
	get_root().add_child(holder)
	for a in holder.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break
	var skel: Skeleton3D = null
	for s in holder.find_children("*", "Skeleton3D", true, false):
		skel = s
		break
	var target := "Rohit Sharma_Armature|" + clip
	if ap.has_animation(target):
		ap.play(target)
		ap.pause()
	else:
		print("MISSING ", target, " have ", ap.get_animation_list())
	var box := AABB()
	var first := true
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	print("BOX ", box)
	var c := box.get_center()
	cam = Camera3D.new()
	cam.fov = 40.0
	var d := maxf(box.size.y, 0.5) * 2.2
	cam.position = c + Vector3(d * 0.7, box.size.y * 0.15, d * 0.7)
	get_root().add_child(cam)
	cam.look_at(c)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.3
	get_root().add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.66, 0.78)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.85, 0.9)
	e.ambient_light_energy = 0.7
	env.environment = e
	get_root().add_child(env)
	process_frame.connect(_tick)


func _tick() -> void:
	if frame >= times.size():
		quit()
		return
	var t: float = times[frame]
	ap.seek(t, true)
	await process_frame
	await process_frame
	var img := get_root().get_texture().get_image()
	img.save_png("user://fbx_%s_%d.png" % [clip, frame])
	print("SHOT ", clip, " t=", t)
	frame += 1
