extends SceneTree

func _init() -> void:
	var ps: PackedScene = load("res://assets_src/anim/bowl0.glb")
	if ps == null:
		print("LOAD FAIL")
		quit()
		return
	var n := ps.instantiate()
	var sk: Skeleton3D = null
	var ap: AnimationPlayer = null
	for s in n.find_children("*", "Skeleton3D", true, false):
		sk = s
		break
	for a in n.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break
	print("SKEL ", sk != null, " bones=", sk.get_bone_count() if sk else 0)
	if sk:
		var names: Array = []
		for i in sk.get_bone_count():
			names.append(sk.get_bone_name(i))
		print("BONES ", ", ".join(names))
		print("ROOT ", sk.get_bone_name(0))
	if ap:
		for a in ap.get_animation_list():
			print("ANIM ", a, " len=", ap.get_animation(a).length, " tracks=", ap.get_animation(a).get_track_count())
	n.free()
	quit()
