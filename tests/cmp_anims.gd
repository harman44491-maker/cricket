extends SceneTree

func _init() -> void:
	var ps: PackedScene = load("res://assets/players/actions/Cricket_Batting.fbx")
	var n: Node = ps.instantiate()
	var ap: AnimationPlayer = null
	for a in n.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break
	for nm in ap.get_animation_list():
		if "Rohit" not in nm:
			continue
		var an: Animation = ap.get_animation(nm)
		# first rotation track of the right arm, at a few times
		var sig := ""
		for t in an.get_track_count():
			if an.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			if "RightArm" in String(an.track_get_path(t)):
				for tt in [1.0, 3.0, 5.0]:
					sig += str(an.track_get_key_value(t, an.track_find_key(t, tt, Animation.FIND_MODE_NEAREST))) + " "
				break
		print("ANIM ", nm, " keys=", an.track_get_key_count(0), " len=", an.length, " sig=", sig)
	n.free()
	quit()
