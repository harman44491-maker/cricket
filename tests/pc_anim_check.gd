extends SceneTree
## Loads assets/players/player_cricket_anim.glb, prints clips and saves one pose per clip to user://anim_<name>.png

const MODEL := "res://assets/players/player_cricket_anim.glb"
const SHOTS := ["stance", "drive", "pull", "cut", "defend", "runup", "bowl_pace", "throw", "catch", "dive"]

func _init() -> void:
	await process_frame
	var ps: PackedScene = load(MODEL)
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
	var model := ps.instantiate()
	root.add_child(model)

	var bones := 0
	var skel: Skeleton3D = null
	for s in model.find_children("*", "Skeleton3D", true, false):
		skel = s
	if skel:
		bones = skel.get_bone_count()
	print("BONES ", bones)

	var players := model.find_children("*", "AnimationPlayer", true, false)
	print("ANIM_PLAYERS ", players.size())
	var ap: AnimationPlayer = null
	if players.size() > 0:
		ap = players[0]
		if players.size() > 1:
			ap = players[players.size() - 1]
	var names: Array = []
	if ap:
		names = ap.get_animation_list()
		print("CLIP_COUNT ", names.size())
		for n in names:
			print("CLIP ", n, " LEN ", "%.3f" % ap.get_animation(n).length, " LOOPS ", ap.get_animation(n).loop_mode)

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
	cam.fov = 40
	cam.current = true
	var mid := 0.95
	cam.position = Vector3(2.6, mid, 3.2)
	cam.look_at(Vector3(0.0, mid, 0.0))

	if ap == null:
		print("NO ANIMATION PLAYER")
		quit(1)
		return

	for n in SHOTS:
		if not names.has(n):
			print("MISSING ", n)
			continue
		ap.play(n)
		var len_s: float = ap.get_animation(n).length
		ap.seek(len_s * 0.5, true)
		await process_frame
		await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("user://anim_%s.png" % n)
		print("SAVED ", n)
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
