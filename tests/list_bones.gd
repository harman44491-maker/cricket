extends SceneTree
func _init() -> void:
	var n := (load("res://assets/players/player_cricket_anim.glb") as PackedScene).instantiate()
	for s in n.find_children("*", "Skeleton3D", true, false):
		var a: Array = []
		for i in s.get_bone_count():
			a.append(s.get_bone_name(i))
		print("TARGETBONES ", ", ".join(a))
		break
	n.free()
	quit()
