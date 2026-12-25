extends SceneTree
## Debug/inspection helper: dumps player models, clips, bones and materials.
## godot --headless --path . --script tools/inspect_model.gd -- [glb path]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "res://assets/players/player_cricket_anim.glb"
	var ps: PackedScene = load(path)
	print("PATH ", path, " -> ", ps)
	if ps == null:
		quit(1)
		return
	var root: Node = ps.instantiate()
	_dump(root, 0)
	var aps := root.find_children("*", "AnimationPlayer", true, false)
	for ap in aps:
		print("ANIMPLAYER ", ap.name, " root_node=", ap.root_node, " anims=", ap.get_animation_list())
		for a in ap.get_animation_list():
			var an: Animation = ap.get_animation(a)
			var types := {}
			for t in an.get_track_count():
				var ty := an.track_get_type(t)
				types[ty] = int(types.get(ty, 0)) + 1
			print("   clip %-22s len=%.3f loop=%d tracks=%d types=%s" % [a, an.length, an.loop_mode, an.get_track_count(), types])
	for s in root.find_children("*", "Skeleton3D", true, false):
		print("SKELETON ", s.name, " bones=", s.get_bone_count())
		var names := []
		for i in s.get_bone_count():
			names.append(s.get_bone_name(i))
		print("   ", names)
	quit(0)


func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var mats := []
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			var mn := str(m.resource_name) if m else "null"
			var al := ""
			if m is BaseMaterial3D:
				var bm := m as BaseMaterial3D
				al = " albedo=%s tex=%s" % [bm.albedo_color, bm.albedo_texture.resource_path if bm.albedo_texture else "none"]
			mats.append("%s(%d verts)%s" % [mn, mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size(), al])
		extra = " mesh aabb=%s mats=%s skinned=%s" % [mi.mesh.get_aabb(), mats, mi.skin != null]
	if n is Node3D:
		extra += " pos=%s rot=%s scale=%s" % [(n as Node3D).position, (n as Node3D).rotation_degrees, (n as Node3D).scale]
	print("  ".repeat(depth), n.name, " [", n.get_class(), "]", extra)
	if depth < 4:
		for c in n.get_children():
			_dump(c, depth + 1)
