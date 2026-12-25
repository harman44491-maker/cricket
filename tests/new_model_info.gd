extends SceneTree
## Prints bones, meshes, materials and node paths of the new player model.

const MODEL := "res://assets/players/player_cricket_anim.glb"

func _init() -> void:
	await process_frame
	var ps: PackedScene = load(MODEL)
	if ps == null:
		print("LOAD FAILED")
		quit(1)
		return
	var m := ps.instantiate()
	root.add_child(m)
	var skel: Skeleton3D = null
	for s in m.find_children("*", "Skeleton3D", true, false):
		skel = s
		break
	if skel:
		print("SKEL_PATH ", m.get_path_to(skel))
		print("BONES ", skel.get_bone_count())
		for i in skel.get_bone_count():
			print("BONE ", i, " ", skel.get_bone_name(i), " parent=", skel.get_bone_parent(i))
	for ap in m.find_children("*", "AnimationPlayer", true, false):
		print("AP_PATH ", m.get_path_to(ap), " root=", ap.root_node, " clips=", ap.get_animation_list())
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mat: Material = mi.get_active_material(0)
		var tex := ""
		if mat is BaseMaterial3D and mat.albedo_texture:
			tex = str(mat.albedo_texture.resource_path)
		print("MESH ", m.get_path_to(mi), " skel=", mi.skeleton, " tex=", tex)
	print("ALL_NODES")
	for n in m.find_children("*", "", true, false):
		print("NODE ", m.get_path_to(n), " ", n.get_class())
	quit(0)
