extends SceneTree

# Finds the moment the bat swings fastest in the real batting clip.

var ap: AnimationPlayer
var skel: Skeleton3D
var wrist := -1
var t := 0.0
var last := Vector3.ZERO
var first := true
var speeds: Array = []
var body: Node3D


func _init() -> void:
	var ps: PackedScene = load("res://assets/players/player_cricket_anim.glb")
	body = ps.instantiate()
	get_root().add_child(body)
	for s in body.find_children("*", "Skeleton3D", true, false):
		skel = s
		break
	wrist = skel.find_bone("mixamorig_RightHand_022")
	ap = GlbAnim.build(body, 1.0, skel)
	ap.play("drive")
	ap.seek(0.0, true)
	process_frame.connect(_step)


func _step() -> void:
	if t > 6.5:
		var best := 0.0
		var best_t := 0.0
		for i in speeds.size():
			if speeds[i][1] > best:
				best = speeds[i][1]
				best_t = speeds[i][0]
		print("CONTACT best_t=", best_t, " speed=", best)
		# also print the top five
		speeds.sort_custom(func(a, b): return a[1] > b[1])
		for i in mini(5, speeds.size()):
			print("TOP ", speeds[i][0], " ", speeds[i][1])
		quit()
		return
	ap.seek(t, true)
	var p: Vector3 = skel.get_bone_global_pose(wrist).origin
	if not first:
		speeds.append([snappedf(t, 0.01), p.distance_to(last) * 60.0])
	first = false
	last = p
	t += 1.0 / 60.0
