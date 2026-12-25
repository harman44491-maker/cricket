extends SceneTree

func names_of(path: String) -> Array:
	var ps: PackedScene = load(path)
	var n: Node = ps.instantiate()
	var skel: Skeleton3D = null
	for s in n.find_children("*", "Skeleton3D", true, false):
		skel = s
		break
	var out: Array = []
	if skel != null:
		for i in skel.get_bone_count():
			out.append(skel.get_bone_name(i))
	n.free()
	return out

func _init() -> void:
	var a := names_of("res://assets/players/player_cricket_anim.glb")
	var b := names_of("res://assets/players/actions/Cricket_Batting.fbx")
	print("GLB ", a.size(), " : ", a.slice(0, 8))
	print("FBX ", b.size(), " : ", b.slice(0, 8))
	print("GLB tail: ", a.slice(a.size() - 4))
	print("FBX tail: ", b.slice(b.size() - 4))
	var same := 0
	for x in a:
		if x in b:
			same += 1
	print("SAME NAMES: ", same, "/", a.size())
	quit()
