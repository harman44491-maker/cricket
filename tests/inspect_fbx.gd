extends SceneTree

# Prints what each imported FBX brings: animations, length, bones.


func _init() -> void:
	var dir := DirAccess.open("res://assets/players/actions")
	for f in dir.get_files():
		if not f.ends_with(".fbx"):
			continue
		var ps: PackedScene = load("res://assets/players/actions/" + f)
		if ps == null:
			print("FBX ", f, " LOAD FAIL")
			continue
		var n: Node = ps.instantiate()
		var skel: Skeleton3D = null
		for s in n.find_children("*", "Skeleton3D", true, false):
			skel = s
			break
		var ap: AnimationPlayer = null
		for a in n.find_children("*", "AnimationPlayer", true, false):
			ap = a
			break
		var bones := 0
		if skel != null:
			bones = skel.get_bone_count()
		var names: Array = []
		if ap != null:
			for a in ap.get_animation_list():
				var an: Animation = ap.get_animation(a)
				names.append("%s(%.2fs)" % [a, an.length])
		print("FBX ", f, " bones=", bones, " anims=", names)
		n.free()
	quit()
