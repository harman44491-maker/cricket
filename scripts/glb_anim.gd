extends RefCounted
class_name GlbAnim
## Moves the game's own clips onto the imported human skeleton (Mixamo bones).
## A clip key is turned into a rotation about the same world axis, so a swing
## or a run looks the same on the new body.

const BONE := {
	"hips": "Hips",
	"spine": "Spine",
	"chest": "Spine1",
	"neck": "Neck",
	"head": "Head",
	"shoulder_R": "RightArm",
	"shoulder_L": "LeftArm",
	"elbow_R": "RightForeArm",
	"elbow_L": "LeftForeArm",
	"wrist_R": "RightHand",
	"wrist_L": "LeftHand",
	"hip_R": "RightUpLeg",
	"hip_L": "LeftUpLeg",
	"knee_R": "RightLeg",
	"knee_L": "LeftLeg",
	"ankle_R": "RightFoot",
	"ankle_L": "LeftFoot",
}


## Bones that point up in the game rig; every other bone points down.
const UP_JOINTS := ["hips", "spine", "chest", "neck", "head"]


## Rest direction of a bone in the imported skeleton.
static func _rest_dir(skel: Skeleton3D, idx: int) -> Vector3:
	var w := skel.get_bone_global_rest(idx).origin
	for i in skel.get_bone_count():
		if skel.get_bone_parent(i) == idx:
			var d := skel.get_bone_global_rest(i).origin - w
			if d.length() > 0.001:
				return d.normalized()
	var p := skel.get_bone_parent(idx)
	if p >= 0:
		var d2 := w - skel.get_bone_global_rest(p).origin
		if d2.length() > 0.001:
			return d2.normalized()
	return Vector3(0, 1, 0)


## Real motion-capture style actions from the imported FBX library. Bone
## names match, so only the track path changes.
const FBX := "res://assets/players/actions/Cricket_Batting.fbx"
const FBX_SRC := {
	"idle": "Cricket_Idle",
	"stance": "Cricket_Batting",
	"run": "Cricket_Running",
	"runup": "Cricket_Running",
	"bowl_pace": "Cricket_Bowling",
	"bowl_spin": "Cricket_Bowling",
	"throw": "Cricket_Fielding",
	"catch": "Cricket_Catch",
	"celebrate": "Cricket_Celebration",
	"keeper_crouch": "Cricket_Wicketkeeping",
	"drive": "Cricket_Batting",
	"pull": "Cricket_Batting",
	"cut": "Cricket_Batting",
	"sweep": "Cricket_Batting",
	"loft": "Cricket_Batting",
	"straight": "Cricket_Batting",
	"reverse_sweep": "Cricket_Batting",
	"defend": "Cricket_Batting",
	"hook": "Cricket_Batting",
}
## Time in the batting clip where the bat meets the ball (measured).
const CONTACT_T := 1.0
## Clips where the FBX motion is weak: the tuned game clips are used instead.
const FBX_SKIP := ["throw", "catch"]
const LOOPED := ["idle", "stance", "run", "runup", "keeper_crouch", "sit"]



## Real mocap bowling (Cosindra MotionSmith free take, UE5 Manny skeleton).
## The bone names are mapped, then the turn of each bone is moved from the
## source rest pose onto ours.
const BOWL_GLB := "res://assets/players/actions/cricket_bowl.glb"
## The Manny clip does not land on our rig yet (see docs/bowl_check.jpg).
const USE_MOCAP_BOWL := false
const MANNY_MAP := {
	"pelvis": "mixamorig_Hips_01", "spine_01": "mixamorig_Spine_02",
	"spine_03": "mixamorig_Spine1_03", "spine_05": "mixamorig_Spine2_04",
	"neck_01": "mixamorig_Neck_05", "head": "mixamorig_Head_06",
	"clavicle_l": "mixamorig_LeftShoulder_08", "upperarm_l": "mixamorig_LeftArm_09",
	"lowerarm_l": "mixamorig_LeftForeArm_010", "hand_l": "mixamorig_LeftHand_00",
	"clavicle_r": "mixamorig_RightShoulder_019", "upperarm_r": "mixamorig_RightArm_020",
	"lowerarm_r": "mixamorig_RightForeArm_021", "hand_r": "mixamorig_RightHand_022",
	"thigh_l": "mixamorig_LeftUpLeg_031", "calf_l": "mixamorig_LeftLeg_032",
	"foot_l": "mixamorig_LeftFoot_033", "ball_l": "mixamorig_LeftToeBase_034",
	"thigh_r": "mixamorig_RightUpLeg_036", "calf_r": "mixamorig_RightLeg_037",
	"foot_r": "mixamorig_RightFoot_038", "ball_r": "mixamorig_RightToeBase_039",
}


static func _add_bowl_clips(lib: AnimationLibrary, skel: Skeleton3D, skel_path: String) -> void:
	if not ResourceLoader.exists(BOWL_GLB):
		return
	var n: Node = (load(BOWL_GLB) as PackedScene).instantiate()
	var src_skel: Skeleton3D = null
	var src: AnimationPlayer = null
	for s in n.find_children("*", "Skeleton3D", true, false):
		src_skel = s
		break
	for a in n.find_children("*", "AnimationPlayer", true, false):
		src = a
		break
	if src == null or src_skel == null or src.get_animation_list().is_empty():
		n.free()
		return
	var anim: Animation = src.get_animation(src.get_animation_list()[0])
	var src_rest := {}
	for i in src_skel.get_bone_count():
		src_rest[src_skel.get_bone_name(i)] = src_skel.get_bone_rest(i).basis.get_rotation_quaternion()
	var tgt_rest := {}
	for i in skel.get_bone_count():
		tgt_rest[skel.get_bone_name(i)] = skel.get_bone_rest(i).basis.get_rotation_quaternion()
	for game_clip in ["bowl_pace", "bowl_spin"]:
		var out := Animation.new()
		out.length = anim.length
		out.loop_mode = Animation.LOOP_NONE
		for t in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var tp := String(anim.track_get_path(t))
			var cut := tp.find(":")
			if cut < 0:
				continue
			var sb := tp.substr(cut + 1)
			if not MANNY_MAP.has(sb):
				continue
			var tb: String = MANNY_MAP[sb]
			if not tgt_rest.has(tb):
				continue
			var sr: Quaternion = src_rest.get(sb, Quaternion.IDENTITY)
			var tr: Quaternion = tgt_rest[tb]
			var nt := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(nt, NodePath(skel_path + ":" + tb))
			out.track_set_interpolation_type(nt, anim.track_get_interpolation_type(t))
			for k in anim.track_get_key_count(t):
				var q: Quaternion = anim.track_get_key_value(t, k)
				out.track_insert_key(nt, anim.track_get_key_time(t, k), tr * (sr.inverse() * q))
		if lib.has_animation(game_clip):
			lib.remove_animation(game_clip)
		lib.add_animation(game_clip, out)
	n.free()

## Maps the FBX (Mixamo, suffixed) bone names onto the game model's Mixamo
## bone names, so the real mocap clips actually land on the skeleton.
const FBX_BONE_MAP := {
	"mixamorig_Hips_01": "Hips",
	"mixamorig_Spine_02": "Spine",
	"mixamorig_Spine1_03": "Spine1",
	"mixamorig_Spine2_04": "Spine2",
	"mixamorig_Neck_05": "Neck",
	"mixamorig_Head_06": "Head",
	"mixamorig_HeadTop_End_07": "Head",
	"mixamorig_LeftShoulder_08": "LeftShoulder",
	"mixamorig_LeftArm_09": "LeftArm",
	"mixamorig_LeftForeArm_010": "LeftForeArm",
	"mixamorig_LeftHand_00": "LeftHand",
	"mixamorig_RightShoulder_019": "RightShoulder",
	"mixamorig_RightArm_020": "RightArm",
	"mixamorig_RightForeArm_021": "RightForeArm",
	"mixamorig_RightHand_022": "RightHand",
	"mixamorig_LeftUpLeg_031": "LeftUpLeg",
	"mixamorig_LeftLeg_032": "LeftLeg",
	"mixamorig_LeftFoot_033": "LeftFoot",
	"mixamorig_LeftToeBase_034": "LeftToeBase",
	"mixamorig_LeftToe_End_035": "LeftToeBase",
	"mixamorig_RightUpLeg_036": "RightUpLeg",
	"mixamorig_RightLeg_037": "RightLeg",
	"mixamorig_RightFoot_038": "RightFoot",
	"mixamorig_RightToeBase_039": "RightToeBase",
	"mixamorig_RightToe_End_040": "RightToeBase",
}


static func _add_real_clips(lib: AnimationLibrary, skel: Skeleton3D, skel_path: String) -> void:
	if not ResourceLoader.exists(FBX):
		return
	var ps: PackedScene = load(FBX)
	if ps == null:
		return
	var n: Node = ps.instantiate()
	var src: AnimationPlayer = null
	for a in n.find_children("*", "AnimationPlayer", true, false):
		src = a
		break
	var src_skel: Skeleton3D = null
	for s in n.find_children("*", "Skeleton3D", true, false):
		src_skel = s
		break
	if src == null or src_skel == null:
		n.free()
		return
	# the two rigs have the same bone names but a different rest pose, so a
	# key is applied as a turn away from the source rest, onto our rest
	var src_rest := {}
	var tgt_rest := {}
	for i in src_skel.get_bone_count():
		src_rest[src_skel.get_bone_name(i)] = src_skel.get_bone_rest(i).basis.get_rotation_quaternion()
	for i in skel.get_bone_count():
		tgt_rest[skel.get_bone_name(i)] = skel.get_bone_rest(i).basis.get_rotation_quaternion()
	for game_clip in FBX_SRC:
		if game_clip in FBX_SKIP:
			continue
		var want: String = FBX_SRC[game_clip]
		var src_name := ""
		for a in src.get_animation_list():
			if a.ends_with("|" + want):
				src_name = a
				break
		if src_name == "":
			continue
		var anim: Animation = src.get_animation(src_name)
		var out := Animation.new()
		out.length = anim.length
		out.loop_mode = Animation.LOOP_LINEAR if game_clip in LOOPED else Animation.LOOP_NONE
		for t in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var tp := String(anim.track_get_path(t))
			var cut := tp.find(":")
			if cut < 0:
				continue
			var src_bone := tp.substr(cut + 1)
			# only bones we can map onto our rig are kept
			if not FBX_BONE_MAP.has(src_bone):
				continue
			var bone: String = FBX_BONE_MAP[src_bone]
			if not tgt_rest.has(bone):
				continue
			var sr: Quaternion = src_rest.get(src_bone, Quaternion.IDENTITY)
			var tr: Quaternion = tgt_rest[bone]
			var nt := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(nt, NodePath(skel_path + ":" + bone))
			out.track_set_interpolation_type(nt, anim.track_get_interpolation_type(t))
			for k in anim.track_get_key_count(t):
				var q: Quaternion = anim.track_get_key_value(t, k)
				out.track_insert_key(nt, anim.track_get_key_time(t, k), tr * (sr.inverse() * q))
		if lib.has_animation(game_clip):
			lib.remove_animation(game_clip)
		lib.add_animation(game_clip, out)
	n.free()


## Plays the clips that came with the model file, and adds the game clips the
## file does not have. The file's clips are real animation, so they are used as
## they are; they are in place (the hips stay over the feet).
static func use_model_anim(actor: Node3D, skel: Skeleton3D, src: AnimationPlayer, scale: float) -> AnimationPlayer:
	if src == null:
		return build(actor, scale, skel)
	var root_node: Node = src.get_node_or_null(src.root_node)
	if root_node == null:
		root_node = src.get_parent()
	var skel_path := String(root_node.get_path_to(skel))
	var lib: AnimationLibrary = src.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		src.add_animation_library("", lib)
	# the game expects these clips to run in a loop
	for clip in LOOPED:
		if not lib.has_animation(clip):
			continue
		var a: Animation = lib.get_animation(clip).duplicate()
		a.loop_mode = Animation.LOOP_LINEAR
		lib.remove_animation(clip)
		lib.add_animation(clip, a)
	# clips the file lacks are built on the same skeleton
	for clip in AnimationLib.CLIPS:
		if lib.has_animation(clip):
			continue
		lib.add_animation(clip, _retarget(AnimationLib._clip(clip), skel, skel_path, scale))
	# real motion-capture clips override the synthetic GLB ones, so walk,
	# keeper crouch, dive, throw and catch use real motion instead of broken poses
	_add_real_clips(lib, skel, skel_path)
	if not src.animation_finished.is_connected(AnimationLib._on_finished):
		src.animation_finished.connect(AnimationLib._on_finished.bind(src))
	return src


## Builds a full AnimationPlayer for the actor, on the imported body.
static func build(actor: Node3D, scale: float, skel: Skeleton3D) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "Anim"
	actor.add_child(ap)
	ap.root_node = NodePath("..")
	var skel_path := String(actor.get_path_to(skel))
	var lib := AnimationLibrary.new()
	for clip in AnimationLib.CLIPS:
		var src: Animation = AnimationLib._clip(clip)
		lib.add_animation(clip, _retarget(src, skel, skel_path, scale))
	ap.add_animation_library("", lib)
	_add_real_clips(lib, skel, skel_path)
	if USE_MOCAP_BOWL:
		_add_bowl_clips(lib, skel, skel_path)
	ap.animation_finished.connect(AnimationLib._on_finished.bind(ap))
	return ap


static func _bone_index(skel: Skeleton3D, joint: String) -> int:
	var bone: String = BONE.get(joint, "")
	if bone == "":
		return -1
	return skel.find_bone(bone)


static func _retarget(src: Animation, skel: Skeleton3D, skel_path: String, scale: float) -> Animation:
	var dst := Animation.new()
	dst.length = src.length
	dst.loop_mode = src.loop_mode
	for t in src.get_track_count():
		var path := String(src.track_get_path(t))
		var joint := path.get_slice("/", path.get_slice_count("/") - 1)
		var idx := _bone_index(skel, joint)
		if idx < 0:
			continue
		var rest: Transform3D = skel.get_bone_rest(idx)
		var world_rest: Transform3D = skel.get_bone_global_rest(idx)
		var b := world_rest.basis.orthonormalized()
		var type := src.track_get_type(t)
		if type == Animation.TYPE_ROTATION_3D:
			var nt := dst.add_track(type)
			dst.track_set_path(nt, NodePath(skel_path + ":" + BONE[joint]))
			dst.track_set_interpolation_type(nt, src.track_get_interpolation_type(t))
			var d0 := _rest_dir(skel, idx)
			var own_dir: Vector3 = Vector3.UP if joint in UP_JOINTS else Vector3.DOWN
			# the pose a zero rotation must give: the bone's own rest, no swing
			var base_swing := Quaternion(own_dir, d0)
			for k in src.track_get_key_count(t):
				var q: Quaternion = src.track_get_key_value(t, k)
				# swing the bone from its own rest direction to the game's direction,
				# measured from the zero pose so an unprepared bone stays standing
				var desired := (Basis(q) * own_dir).normalized()
				var swing := Quaternion(desired, d0) * base_swing.inverse()
				var world_q := (b.inverse() * Basis(swing) * b).get_rotation_quaternion()
				var local_q := rest.basis.get_rotation_quaternion() * world_q
				dst.track_insert_key(nt, src.track_get_key_time(t, k), local_q)
		# position tracks are not copied: the imported hips sit at their own
		# height, and moving them made the body float above the pitch
	return dst
