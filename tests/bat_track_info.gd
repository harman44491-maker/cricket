extends SceneTree
## Prints what is inside the bat track file: nodes, clips, tracks and values.

const PATH := "res://assets/players/bat_track.glb"


func _init() -> void:
	await process_frame
	var ps: PackedScene = load(PATH)
	if ps == null:
		print("NO_FILE")
		quit(1)
		return
	var n: Node = ps.instantiate()
	root.add_child(n)
	_dump(n, 0)
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		var p: AnimationPlayer = ap
		print("PLAYER ", p.get_path(), " clips ", p.get_animation_list())
		for clip in p.get_animation_list():
			var a: Animation = p.get_animation(clip)
			print("CLIP ", clip, " len ", a.length, " loop ", a.loop_mode, " tracks ", a.get_track_count())
			for t in a.get_track_count():
				print("  TRACK ", a.track_get_path(t), " type ", a.track_get_type(t), " keys ", a.track_get_key_count(t))
				for k in mini(2, a.track_get_key_count(t)):
					print("    key ", a.track_get_key_time(t, k), " = ", a.track_get_key_value(t, k))
	quit(0)


func _dump(n: Node, depth: int) -> void:
	print("  ".repeat(depth), n.name, " [", n.get_class(), "]")
	for c in n.get_children():
		_dump(c, depth + 1)
