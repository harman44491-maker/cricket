extends SceneTree
func _init() -> void:
	var n := (load("res://assets/players/actions/cricket_bowl.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = null
	var ap: AnimationPlayer = null
	for s in n.find_children("*", "Skeleton3D", true, false):
		sk = s
		break
	for a in n.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break
	var an: Animation = ap.get_animation(ap.get_animation_list()[0])
	for t in an.get_track_count():
		var p := String(an.track_get_path(t))
		if p.contains("upperarm_r") or p.contains("pelvis"):
			var kc := an.track_get_key_count(t)
			print("TRK ", p, " type=", an.track_get_type(t), " keys=", kc, " t0=", an.track_get_key_time(t, 0) if kc else -1, " t1=", an.track_get_key_time(t, kc - 1) if kc else -1)
	n.free()
	quit()
