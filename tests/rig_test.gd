extends SceneTree
## Checks the character rig and animation track paths.

func _init() -> void:
	await process_frame
	var actor := Node3D.new()
	root.add_child(actor)
	var kit := {"shirt": Color(0.12, 0.32, 0.72), "trim": Color(0.98, 0.55, 0.12), "pants": Color(0.1, 0.22, 0.5)}
	var rig := CharacterBuilder.build("batsman", kit, Color(0.8, 0.6, 0.45), 1.0)
	rig.name = "root"
	actor.add_child(rig)
	var ap := AnimationLib.build(actor)
	print("actor children: ", actor.get_children().map(func(c): return c.name))
	print("rig children: ", rig.get_children().slice(0, 6).map(func(c): return c.name))
	print("root_node: ", ap.root_node, "  resolves to: ", ap.get_node_or_null(ap.root_node))
	print("ap parent: ", ap.get_parent(), " children: ", ap.get_node_or_null(ap.root_node).get_children().map(func(c): return c.name))
	var t := ap.get_node_or_null(ap.root_node).get_node_or_null(NodePath("root"))
	print("root child: ", t, " hips: ", t.get_node_or_null(NodePath("hips")) if t else null)
	var lib := ap.get_animation_library("")
	print("clips: ", lib.get_animation_list().size())
	var a: Animation = lib.get_animation("appeal")
	for i in a.get_track_count():
		var p: NodePath = a.track_get_path(i)
		var base: Node = actor.get_node_or_null(NodePath(String(ap.root_node)))
		print("track ", i, ": ", p, " base=", base, " found=", base.get_node_or_null(NodePath(p.get_concatenated_names())) if base else null)
	ap.play("appeal")
	print("playing: ", ap.is_playing(), " clip ", ap.current_animation)
	quit(0)
