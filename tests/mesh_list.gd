extends SceneTree


func _init() -> void:
	await process_frame
	var a := PlayerActor.new()
	root.add_child(a)
	a.setup("batsman", {})
	for mi in a.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		print("MESH ", m.name, " path ", str(m.get_path()), " visible ", m.visible)
	quit(0)
