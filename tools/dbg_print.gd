extends Node3D
## debug: prints where the shirt print plates end up

func _ready() -> void:
	var pd := {"name": "Aarav Mehra", "bat": 80, "bowl": 50, "team": "India"}
	var a := PlayerActor.new()
	add_child(a)
	a.setup("batsman", GameData.team_kit("India"), pd, 1.0, CharacterBuilder.M_SKIN, true, "coloured")
	await get_tree().process_frame
	await get_tree().process_frame
	var skel := a.skel_node
	var bone_idx := skel.find_bone("Spine2")
	var gi := skel.get_bone_global_pose(bone_idx)
	print("skel xform ", skel.global_transform, " bone global pose ", gi)
	var kit: MeshInstance3D = null
	for mi in a.rig.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) == "Kit_ShirtTrousers":
			kit = mi
	var marks := PlayerLook.shirt_marks(kit)
	print("marks ", marks)
	print("kit xform ", kit.global_transform, " skel path ", kit.skeleton, " skin ", kit.skin)
	for n in kit.get_children():
		var m: MeshInstance3D = n
		var arr: Array = m.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var lo := Vector3(9, 9, 9)
		var hi := Vector3(-9, -9, -9)
		for v in vs:
			lo = lo.min(v)
			hi = hi.max(v)
		print("plate ", n.name, " verts ", vs.size(), " bounds ", lo, hi, " skeleton path ", m.skeleton, " skin ", m.skin, " global ", m.global_transform)
		var ibm := skel.get_bone_global_rest(bone_idx).affine_inverse()
		var skin_m: Array = arr[Mesh.ARRAY_BONES]
		var vw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for k in [0, vs.size() - 1]:
			var b := 0
			for q in 4:
				if vw[k * 4 + q] > vw[k * 4 + b]:
					b = q
			var j := int(skin_m[k * 4 + b])
			var pose := skel.get_bone_global_pose(j)
			var local := vs[k]
			print("  v", k, " rest ", local, " dominant bone ", skel.get_bone_name(j), " w ", vw[k * 4 + b])
			print("  skinned skel-space ", pose * skel.get_bone_global_rest(j).affine_inverse() * local, " -> global ", skel.global_transform * (pose * skel.get_bone_global_rest(j).affine_inverse() * local))

	var kam := Camera3D.new()
	add_child(kam)
	var m2: Dictionary = marks
	var bp: Vector3 = m2["back_pos"]
	var to_w: Transform3D = skel.global_transform
	var bname := "Spine2"
	var j2 := skel.find_bone(bname)
	var p: Vector3 = to_w * (skel.get_bone_global_pose(j2) * skel.get_bone_global_rest(j2).affine_inverse() * bp)
	print("back pos rest ", bp, " approx world ", p)
	var hp: Vector3 = m2["front_pos"]
	print("front pos rest ", hp)
	get_tree().quit(0)
