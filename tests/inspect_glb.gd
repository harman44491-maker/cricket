extends SceneTree
## Lists what is inside the imported player model: nodes, meshes and animations.

func _init() -> void:
	await process_frame
	var ps: PackedScene = load("res://assets/players/player_cricket_anim.glb")
	if ps == null:
		print("GLB NOT LOADED")
		quit(1)
		return
	var n := ps.instantiate()
	root.add_child(n)
	_dump(n, 0)
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		print("ANIMATION PLAYER: ", ap.name, " list=", ap.get_animation_list())
	for sk in n.find_children("*", "Skeleton3D", true, false):
		print("SKELETON: ", sk.name, " bones=", sk.get_bone_count())
	quit(0)


func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var aabb: AABB = mi.get_aabb()
		extra = " mesh=" + str(mi.mesh.get_class()) + " aabb=" + str(aabb.size) + " surfaces=" + str(mi.mesh.get_surface_count())
	print("  ".repeat(depth), n.name, " [", n.get_class(), "]", extra)
	for c in n.get_children():
		_dump(c, depth + 1)
