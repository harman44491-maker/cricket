extends SceneTree
const MODEL := "res://assets/players/player_cricket_anim.glb"
func _init() -> void:
	await process_frame
	var m: Node = (load(MODEL) as PackedScene).instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = null
	for a in m.find_children("*", "AnimationPlayer", true, false):
		ap = a
	for n in ["idle", "run", "drive"]:
		var an: Animation = ap.get_animation(n)
		print("CLIP ", n, " len=", an.length, " loop=", an.loop_mode, " tracks=", an.get_track_count())
		for t in mini(an.get_track_count(), 6):
			print("  T ", t, " ", an.track_get_type(t), " ", an.track_get_path(t), " keys=", an.track_get_key_count(t))
		var hips_t := -1
		for t in an.get_track_count():
			if str(an.track_get_path(t)).ends_with(":Hips") and an.track_get_type(t) == Animation.TYPE_POSITION_3D:
				hips_t = t
		if hips_t >= 0:
			print("  HIPS keys first=", an.track_get_key_value(hips_t, 0), " last=", an.track_get_key_value(hips_t, an.track_get_key_count(hips_t) - 1))
	quit(0)
