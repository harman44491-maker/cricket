extends RefCounted
class_name AnimationLib
## Builds skeletal animation clips on the joint hierarchy from CharacterBuilder.
## Every clip is real keyframed animation, played through an AnimationPlayer.

const JOINTS := [
	"hips", "spine", "chest", "neck", "head",
	"shoulder_R", "shoulder_L", "elbow_R", "elbow_L", "wrist_R", "wrist_L",
	"hip_R", "hip_L", "knee_R", "knee_L", "ankle_R", "ankle_L",
]

const PATHS := {
	"hips": "root/hips",
	"spine": "root/hips/spine",
	"chest": "root/hips/spine/chest",
	"neck": "root/hips/spine/chest/neck",
	"head": "root/hips/spine/chest/neck/head",
	"shoulder_R": "root/hips/spine/chest/shoulder_R",
	"shoulder_L": "root/hips/spine/chest/shoulder_L",
	"elbow_R": "root/hips/spine/chest/shoulder_R/elbow_R",
	"elbow_L": "root/hips/spine/chest/shoulder_L/elbow_L",
	"wrist_R": "root/hips/spine/chest/shoulder_R/elbow_R/wrist_R",
	"wrist_L": "root/hips/spine/chest/shoulder_L/elbow_L/wrist_L",
	"hip_R": "root/hips/hip_R",
	"hip_L": "root/hips/hip_L",
	"knee_R": "root/hips/hip_R/knee_R",
	"knee_L": "root/hips/hip_L/knee_L",
	"ankle_R": "root/hips/hip_R/knee_R/ankle_R",
	"ankle_L": "root/hips/hip_L/knee_L/ankle_L",
}

const CLIPS := [
	"idle", "stance", "walk", "run", "runup", "drive", "straight", "pull", "hook",
	"cut", "sweep", "reverse_sweep", "defend", "loft", "bowl_pace", "bowl_spin",
	"dive", "catch", "throw", "celebrate", "appeal", "signal_four", "signal_six", "signal_out",
	"keeper_crouch", "clap", "sit",
]


static func build(root: Node3D) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "Anim"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	for clip in CLIPS:
		var anim: Animation = _clip(clip)
		lib.add_animation(clip, anim)
	ap.add_animation_library("", lib)
	ap.animation_finished.connect(_on_finished.bind(ap))
	return ap


static func _on_finished(_name: String, ap: AnimationPlayer) -> void:
	# one-shot clips drop back to the matching loop
	var cur := ap.current_animation
	if cur in ["drive", "straight", "pull", "hook", "cut", "sweep", "reverse_sweep", "defend", "loft"]:
		ap.play("stance", 0.16)
	elif cur in ["bowl_pace", "bowl_spin"]:
		ap.play("idle", 0.2)
	elif cur in ["celebrate", "appeal", "clap"]:
		ap.play("idle", 0.3)
	elif cur in ["dive", "catch", "throw"]:
		ap.play("idle", 0.3)
	elif cur in ["signal_four", "signal_six", "signal_out"]:
		ap.play("idle", 0.3)


## A clip must not inherit the pose of the action before it. Every synthetic
## clip therefore starts from this neutral standing pose, and the clip's own
## keys take over from there. Anything the clip never keys stays standing
## instead of freezing in the last action's pose.
static func _neutral() -> Dictionary:
	return {
		"hips": Vector3.ZERO, "spine": Vector3.ZERO, "chest": Vector3.ZERO,
		"neck": Vector3.ZERO, "head": Vector3.ZERO,
		"shoulder_R": Vector3(6, 0, 12), "shoulder_L": Vector3(6, 0, -12),
		"elbow_R": Vector3(-12, 0, 0), "elbow_L": Vector3(-12, 0, 0),
		"wrist_R": Vector3.ZERO, "wrist_L": Vector3.ZERO,
		"hip_R": Vector3.ZERO, "hip_L": Vector3.ZERO,
		"knee_R": Vector3(4, 0, 0), "knee_L": Vector3(4, 0, 0),
		"ankle_R": Vector3.ZERO, "ankle_L": Vector3.ZERO,
	}


static func _clip(name: String) -> Animation:
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	# the standing base, so no joint is left behind by this clip
	_apply(a, 0.0, _neutral())
	match name:
		"idle": _idle(a)
		"stance": _stance(a)
		"walk": _walk(a, 1.0)
		"run": _run(a)
		"runup": _runup(a)
		"drive": _swing(a, "drive")
		"straight": _swing(a, "straight")
		"pull": _swing(a, "pull")
		"hook": _swing(a, "hook")
		"cut": _swing(a, "cut")
		"sweep": _swing(a, "sweep")
		"reverse_sweep": _swing(a, "reverse_sweep")
		"defend": _swing(a, "defend")
		"loft": _swing(a, "loft")
		"bowl_pace": _bowl(a, false)
		"bowl_spin": _bowl(a, true)
		"dive": _dive(a)
		"catch": _catch(a)
		"throw": _throw(a)
		"celebrate": _celebrate(a)
		"appeal": _appeal(a)
		"signal_four": _signal(a, 4)
		"signal_six": _signal(a, 6)
		"signal_out": _signal(a, 0)
		"keeper_crouch": _keeper(a)
		"clap": _clap(a)
		"sit": _sit(a)
	return a


static func _track(a: Animation, path: String) -> int:
	var idx := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(idx, NodePath(path))
	return idx


static func _pos_track(a: Animation, path: String) -> int:
	var idx := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(idx, NodePath(path))
	return idx


static func _q(deg: Vector3) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_rad(deg.x), deg_rad(deg.y), deg_rad(deg.z)))


static func deg_rad(d: float) -> float:
	return d * PI / 180.0


static func _apply(a: Animation, t: float, pose: Dictionary) -> void:
	for j in pose.keys():
		var v: Vector3 = pose[j]
		var path: String = PATHS.get(j, "root/hips")
		var idx := -1
		for i in a.get_track_count():
			if a.track_get_path(i) == NodePath(path) and a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				idx = i
				break
		if idx == -1:
			idx = _track(a, path)
			a.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
		a.track_insert_key(idx, t, _q(v))


## Hips height and a small step. The model faces -z, so a step forward is -z.
static func _hips_offset(a: Animation, t: float, off: Vector3) -> void:
	var path := "root/hips"
	var idx := -1
	for i in a.get_track_count():
		if a.track_get_path(i) == NodePath(path) and a.track_get_type(i) == Animation.TYPE_POSITION_3D:
			idx = i
			break
	if idx == -1:
		idx = _pos_track(a, path)
		a.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
	a.track_insert_key(idx, t, Vector3(off.x, 0.98 + off.y, off.z))


static func _hips_y(a: Animation, t: float, y: float) -> void:
	_hips_offset(a, t, Vector3(0, y, 0))


static func _idle(a: Animation) -> void:
	a.length = 3.2
	_apply(a, 0.0, {"spine": Vector3(0, 0, 0), "chest": Vector3(0, 0, 0), "head": Vector3(0, 0, 0),
		"shoulder_R": Vector3(4, 0, 2), "shoulder_L": Vector3(4, 0, -2), "elbow_R": Vector3(-14, 0, 0),
		"elbow_L": Vector3(-14, 0, 0), "hip_R": Vector3(-2, 0, 0), "hip_L": Vector3(2, 0, 0),
		"knee_R": Vector3(3, 0, 0), "knee_L": Vector3(3, 0, 0)})
	_apply(a, 1.6, {"spine": Vector3(-2, 0, 0), "chest": Vector3(2, 0, 0), "head": Vector3(1, 5, 0),
		"shoulder_R": Vector3(7, 0, 3), "shoulder_L": Vector3(7, 0, -3), "elbow_R": Vector3(-18, 0, 0),
		"elbow_L": Vector3(-18, 0, 0), "hip_R": Vector3(-3, 0, 0), "hip_L": Vector3(3, 0, 0),
		"knee_R": Vector3(4, 0, 0), "knee_L": Vector3(4, 0, 0)})
	_apply(a, 3.2, {"spine": Vector3(0, 0, 0), "chest": Vector3(0, 0, 0), "head": Vector3(0, 0, 0),
		"shoulder_R": Vector3(4, 0, 2), "shoulder_L": Vector3(4, 0, -2), "elbow_R": Vector3(-14, 0, 0),
		"elbow_L": Vector3(-14, 0, 0), "hip_R": Vector3(-2, 0, 0), "hip_L": Vector3(2, 0, 0),
		"knee_R": Vector3(3, 0, 0), "knee_L": Vector3(3, 0, 0)})
	_hips_y(a, 0.0, 0.0)
	_hips_y(a, 1.6, -0.008)
	_hips_y(a, 3.2, 0.0)


## Real batting ready pose: upright, slightly side-on, both hands on the bat,
## and the bat hangs straight down with the tip near the ground.
static func _batting_ready() -> Dictionary:
	return {
		"hips": Vector3(0, -12, 0), "spine": Vector3(3, 6, 0), "chest": Vector3(1, 8, 0),
		"neck": Vector3(-2, 4, 0), "head": Vector3(-1, 2, 0),
		"shoulder_R": Vector3(-52, -14, 28), "elbow_R": Vector3(-78, 0, 0), "wrist_R": Vector3(-20, 0, 0),
		"shoulder_L": Vector3(-46, 0, 52), "elbow_L": Vector3(-96, 0, 0), "wrist_L": Vector3(-18, 0, -8),
		"hip_R": Vector3(-20, 0, -4), "hip_L": Vector3(16, 0, 5),
		"knee_R": Vector3(30, 0, 0), "knee_L": Vector3(24, 0, 0),
		"ankle_R": Vector3(-4, 0, 0), "ankle_L": Vector3(-3, 0, 0),
	}


static func _stance(a: Animation) -> void:
	# upright stance with a small weight shift, bat straight down
	a.length = 2.4
	var base := _batting_ready()
	_apply(a, 0.0, base)
	_hips_y(a, 0.0, -0.03)
	var b := base.duplicate()
	b["chest"] = Vector3(2, 10, 0)
	b["head"] = Vector3(0, 3, 0)
	b["shoulder_R"] = Vector3(-16, -4, 5)
	_apply(a, 1.2, b)
	_hips_y(a, 1.2, -0.026)
	_apply(a, 2.4, base)
	_hips_y(a, 2.4, -0.03)


static func _walk(a: Animation, length: float, amount: float = 1.0) -> void:
	a.length = length
	var t := 0.0
	var frames := 8
	for i in frames + 1:
		t = i * (length / frames)
		var ph := float(i) / frames * TAU
		var sw := sin(ph) * 34.0 * amount
		var p := {
			"hip_R": Vector3(sw, 0, 0), "hip_L": Vector3(-sw, 0, 0),
			"knee_R": Vector3(maxf(0.0, -sin(ph)) * 55.0 * amount, 0, 0),
			"knee_L": Vector3(maxf(0.0, sin(ph)) * 55.0 * amount, 0, 0),
			"ankle_R": Vector3(-sin(ph) * 14.0, 0, 0), "ankle_L": Vector3(sin(ph) * 14.0, 0, 0),
			"shoulder_R": Vector3(-sw * 0.75, 0, 3), "shoulder_L": Vector3(sw * 0.75, 0, -3),
			"elbow_R": Vector3(-22 - maxf(0.0, sin(ph)) * 22.0, 0, 0),
			"elbow_L": Vector3(-22 - maxf(0.0, -sin(ph)) * 22.0, 0, 0),
			"spine": Vector3(3, sin(ph) * 4.0, 0), "chest": Vector3(2, -sin(ph) * 5.0, 0),
			"head": Vector3(0, sin(ph) * 2.0, 0), "neck": Vector3(0, 0, 0),
		}
		_apply(a, t, p)
		_hips_y(a, t, absf(sin(ph)) * 0.03 * amount - 0.015)


## Real sprint: forward lean, long stride, high knees, arms pumping.
static func _run(a: Animation) -> void:
	a.length = 0.62
	var frames := 10
	for i in frames + 1:
		var t := i * (a.length / frames)
		var ph := float(i) / frames * TAU
		var sw := sin(ph)
		_apply(a, t, {
			"spine": Vector3(16, 4.0 * sw, 0), "chest": Vector3(8, -6.0 * sw, 0),
			"neck": Vector3(-10, 0, 0), "head": Vector3(-8, 0, 0),
			"hip_R": Vector3(sw * 62.0, 0, 0), "hip_L": Vector3(-sw * 62.0, 0, 0),
			"knee_R": Vector3(maxf(0.0, -sw) * 115.0 + 18.0, 0, 0),
			"knee_L": Vector3(maxf(0.0, sw) * 115.0 + 18.0, 0, 0),
			"ankle_R": Vector3(-sw * 24.0, 0, 0), "ankle_L": Vector3(sw * 24.0, 0, 0),
			"shoulder_R": Vector3(-70.0 - sw * 45.0, 0, 10), "shoulder_L": Vector3(-70.0 + sw * 45.0, 0, -10),
			"elbow_R": Vector3(-85, 0, 0), "elbow_L": Vector3(-85, 0, 0),
		})
		_hips_y(a, t, absf(sw) * 0.06 - 0.03)


## Bowler's run-up: the ball arm stays low and steady, the other arm pumps.
static func _runup(a: Animation) -> void:
	a.length = 0.7
	var frames := 8
	for i in frames + 1:
		var t := i * (a.length / frames)
		var ph := float(i) / frames * TAU
		var sw := sin(ph)
		_apply(a, t, {
			"spine": Vector3(15, 0, 0), "chest": Vector3(7, 0, 0), "head": Vector3(-9, 0, 0),
			"hip_R": Vector3(sw * 58.0, 0, 0), "hip_L": Vector3(-sw * 58.0, 0, 0),
			"knee_R": Vector3(maxf(0.0, -sw) * 105.0 + 15.0, 0, 0),
			"knee_L": Vector3(maxf(0.0, sw) * 105.0 + 15.0, 0, 0),
			"ankle_R": Vector3(-sw * 18.0, 0, 0), "ankle_L": Vector3(sw * 18.0, 0, 0),
			"shoulder_R": Vector3(-20, 0, 8), "elbow_R": Vector3(-45, 0, 0),
			"shoulder_L": Vector3(-55.0 + sw * 40.0, 0, -12), "elbow_L": Vector3(-80, 0, 0),
		})
		_hips_y(a, t, absf(sw) * 0.05 - 0.02)


static func _swing(a: Animation, shot: String) -> void:
	# 0.0 ready, 0.28 backlift, 0.55 contact, 0.85 follow through, 1.0 ready
	a.length = 1.0
	a.loop_mode = Animation.LOOP_NONE
	# Footwork: the front foot goes to the pitch, the back foot goes deep.
	var step := Vector3(0.0, 0.0, -0.30)
	var crouch := -0.07
	match shot:
		"pull", "hook", "cut":
			step = Vector3(0.0, 0.0, 0.26)
		"sweep", "reverse_sweep":
			step = Vector3(0.0, 0.0, -0.16)
			crouch = -0.22
		"defend":
			step = Vector3(0.0, 0.0, -0.12)
			crouch = -0.12
		"straight", "loft":
			step = Vector3(0.0, 0.0, -0.26)
	var ready := _batting_ready()
	_apply(a, 0.0, ready)
	var back := ready.duplicate()
	back["chest"] = Vector3(2, 26, 0)
	back["shoulder_R"] = Vector3(-70, 20, 30)
	back["elbow_R"] = Vector3(-95, 0, 0)
	back["shoulder_L"] = Vector3(-58, -10, -24)
	back["elbow_L"] = Vector3(-80, 0, 0)
	back["hip_R"] = Vector3(-14, 0, -4)
	back["hip_L"] = Vector3(4, 0, 6)
	back["knee_R"] = Vector3(26, 0, 0)
	_hips_y(a, 0.0, -0.035)
	_apply(a, 0.3, back)

	var contact := ready.duplicate()
	var follow := ready.duplicate()
	match shot:
		"drive", "loft":
			var lift: float = 1.9 if shot == "loft" else 1.0
			contact["hips"] = Vector3(0, 6, 0)
			contact["spine"] = Vector3(2, 2, 0)
			contact["chest"] = Vector3(-2, -8, 0)
			contact["shoulder_R"] = Vector3(58 * lift, -10, 6)
			contact["elbow_R"] = Vector3(-16, 0, 0)
			contact["shoulder_L"] = Vector3(50 * lift, -8, -6)
			contact["elbow_L"] = Vector3(-20, 0, 0)
			contact["knee_R"] = Vector3(12, 0, 0)
			follow["hips"] = Vector3(0, 14, 0)
			follow["chest"] = Vector3(-4, -18, 0)
			follow["shoulder_R"] = Vector3(100 * lift, -20, 10)
			follow["elbow_R"] = Vector3(-34, 0, 0)
			follow["shoulder_L"] = Vector3(88 * lift, -16, -10)
			follow["elbow_L"] = Vector3(-40, 0, 0)
		"straight":
			contact["spine"] = Vector3(4, 0, 0)
			contact["chest"] = Vector3(0, 0, 0)
			contact["shoulder_R"] = Vector3(52, -6, 0)
			contact["elbow_R"] = Vector3(-10, 0, 0)
			contact["shoulder_L"] = Vector3(48, -4, 0)
			contact["elbow_L"] = Vector3(-14, 0, 0)
			follow["shoulder_R"] = Vector3(95, -8, 4)
			follow["shoulder_L"] = Vector3(88, -6, -4)
			follow["elbow_R"] = Vector3(-30, 0, 0)
		"pull", "hook":
			contact["hips"] = Vector3(0, 34, 0)
			contact["chest"] = Vector3(0, 30, 0)
			contact["shoulder_R"] = Vector3(30, 30, 40)
			contact["elbow_R"] = Vector3(-50, 0, 0)
			contact["shoulder_L"] = Vector3(20, 20, -30)
			contact["elbow_L"] = Vector3(-60, 0, 0)
			follow["hips"] = Vector3(0, 58, 0)
			follow["chest"] = Vector3(0, 46, 0)
			follow["shoulder_R"] = Vector3(40, 40, 60)
			follow["shoulder_L"] = Vector3(30, 30, -50)
		"cut":
			contact["hips"] = Vector3(0, -48, 0)
			contact["chest"] = Vector3(0, -30, 0)
			contact["shoulder_R"] = Vector3(24, -46, 56)
			contact["elbow_R"] = Vector3(-30, 0, 0)
			contact["shoulder_L"] = Vector3(16, -30, -40)
			follow["hips"] = Vector3(0, -64, 0)
			follow["chest"] = Vector3(0, -46, 0)
			follow["shoulder_R"] = Vector3(36, -60, 66)
		"sweep", "reverse_sweep":
			var dir: float = -1.0 if shot == "sweep" else 1.0
			contact["hips"] = Vector3(8, -40 * dir, 0)
			contact["spine"] = Vector3(18, 0, 0)
			contact["chest"] = Vector3(14, -30 * dir, 0)
			contact["shoulder_R"] = Vector3(24, -20 * dir, 40 * dir)
			contact["elbow_R"] = Vector3(-24, 0, 0)
			contact["shoulder_L"] = Vector3(18, -14 * dir, -20 * dir)
			contact["knee_R"] = Vector3(46, 0, 0)
			contact["knee_L"] = Vector3(40, 0, 0)
			follow["hips"] = Vector3(10, -70 * dir, 0)
			follow["chest"] = Vector3(10, -50 * dir, 0)
			follow["shoulder_R"] = Vector3(34, -60 * dir, 56 * dir)
			follow["knee_R"] = Vector3(52, 0, 0)
		"defend":
			contact["chest"] = Vector3(8, 4, 0)
			contact["shoulder_R"] = Vector3(4, 6, 10)
			contact["elbow_R"] = Vector3(-84, 0, 0)
			contact["shoulder_L"] = Vector3(2, -4, -10)
			contact["elbow_L"] = Vector3(-80, 0, 0)
			contact["knee_R"] = Vector3(20, 0, 0)
			follow = contact.duplicate()
			follow["shoulder_R"] = Vector3(8, 6, 10)
	_apply(a, 0.55, contact)
	_apply(a, 0.8, follow)
	# a real batter lands the front foot, shifts weight, and holds the finish
	_hips_offset(a, 0.3, Vector3(step.x * 0.85, crouch, step.z * 0.85))
	_hips_offset(a, 0.55, Vector3(step.x, -0.025, step.z))
	_hips_offset(a, 0.8, Vector3(step.x * 0.9, -0.02, step.z * 0.9))
	_apply(a, 1.0, ready)
	_hips_y(a, 1.0, -0.035)


## Right-arm over the wicket: side-on, arm high, jump, land and release.
static func _bowl(a: Animation, spin: bool) -> void:
	a.length = 1.6
	a.loop_mode = Animation.LOOP_NONE
	var pre := {
		"hips": Vector3(0, 24, 0), "spine": Vector3(6, 10, 0), "chest": Vector3(4, 16, 0),
		"head": Vector3(2, -30, 0),
		"shoulder_R": Vector3(-30, -10, 6), "elbow_R": Vector3(-55, 0, 0),
		"shoulder_L": Vector3(-35, 0, -18), "elbow_L": Vector3(-95, 0, 0),
		"hip_R": Vector3(-16, 0, 0), "hip_L": Vector3(10, 0, 0),
		"knee_R": Vector3(24, 0, 0), "knee_L": Vector3(10, 0, 0),
	}
	_apply(a, 0.0, pre)
	_hips_y(a, 0.0, -0.02)
	var top := pre.duplicate()
	top["shoulder_R"] = Vector3(-170 if not spin else -135, 0, 14)
	top["elbow_R"] = Vector3(-15, 0, 0)
	top["spine"] = Vector3(-2, 8, 0)
	top["chest"] = Vector3(0, 12, 0)
	top["shoulder_L"] = Vector3(-155, 0, -14)
	top["elbow_L"] = Vector3(-6, 0, 0)
	_apply(a, 0.42, top)
	var release := pre.duplicate()
	release["hips"] = Vector3(0, -6, 0)
	release["spine"] = Vector3(12, -4, 0)
	release["chest"] = Vector3(8, -8, 0)
	release["shoulder_R"] = Vector3(10 if not spin else 30, 0, 4)
	release["elbow_R"] = Vector3(-10, 0, 0)
	release["shoulder_L"] = Vector3(20, 0, -20)
	release["knee_R"] = Vector3(8, 0, 0)
	_apply(a, 0.66, release)
	# the bowler jumps into the delivery stride and lands past the crease
	_hips_offset(a, 0.42, Vector3(0.0, 0.06, -0.12))
	_hips_offset(a, 0.66, Vector3(0.0, -0.06, -0.26))
	var follow := release.duplicate()
	follow["shoulder_R"] = Vector3(60, -30, -20)
	follow["chest"] = Vector3(14, -22, 0)
	follow["hips"] = Vector3(0, -24, 0)
	_apply(a, 0.95, follow)
	_hips_offset(a, 0.95, Vector3(0.0, -0.03, -0.4))
	_apply(a, 1.6, pre)
	_hips_y(a, 1.6, -0.02)


static func _dive(a: Animation) -> void:
	a.length = 1.2
	a.loop_mode = Animation.LOOP_NONE
	_apply(a, 0.0, {"hips": Vector3(0, 0, 0), "spine": Vector3(10, 0, 0), "chest": Vector3(6, 0, 0),
		"hip_R": Vector3(20, 0, 0), "hip_L": Vector3(20, 0, 0), "knee_R": Vector3(40, 0, 0), "knee_L": Vector3(40, 0, 0)})
	_hips_y(a, 0.0, -0.15)
	_apply(a, 0.35, {"hips": Vector3(80, 0, 0), "spine": Vector3(10, 0, 0), "chest": Vector3(10, 0, 0),
		"shoulder_R": Vector3(150, 0, 20), "shoulder_L": Vector3(140, 0, -20),
		"hip_R": Vector3(-16, 0, 0), "hip_L": Vector3(-10, 0, 0), "knee_R": Vector3(10, 0, 0), "knee_L": Vector3(16, 0, 0),
		"head": Vector3(-20, 0, 0)})
	_hips_y(a, 0.35, -0.42)
	_apply(a, 0.8, {"hips": Vector3(86, 0, 0), "spine": Vector3(2, 0, 0), "chest": Vector3(2, 0, 0),
		"shoulder_R": Vector3(160, 0, 24), "shoulder_L": Vector3(150, 0, -24),
		"hip_R": Vector3(-10, 0, 0), "hip_L": Vector3(-6, 0, 0), "head": Vector3(-26, 0, 0)})
	_hips_y(a, 0.8, -0.46)
	_apply(a, 1.2, {"hips": Vector3(0, 0, 0), "spine": Vector3(10, 0, 0), "shoulder_R": Vector3(20, 0, 0),
		"shoulder_L": Vector3(20, 0, 0), "hip_R": Vector3(10, 0, 0), "hip_L": Vector3(10, 0, 0),
		"knee_R": Vector3(20, 0, 0), "knee_L": Vector3(20, 0, 0)})
	_hips_y(a, 1.2, -0.1)


static func _catch(a: Animation) -> void:
	a.length = 0.9
	a.loop_mode = Animation.LOOP_NONE
	_apply(a, 0.0, {"hips": Vector3(0, 0, 0), "spine": Vector3(8, 0, 0), "chest": Vector3(4, 0, 0),
		"shoulder_R": Vector3(40, 0, 20), "shoulder_L": Vector3(40, 0, -20)})
	_apply(a, 0.4, {"spine": Vector3(-6, 0, 0), "chest": Vector3(-4, 0, 0),
		"shoulder_R": Vector3(150, 0, 30), "elbow_R": Vector3(-20, 0, 0),
		"shoulder_L": Vector3(150, 0, -30), "elbow_L": Vector3(-20, 0, 0),
		"head": Vector3(-14, 0, 0), "knee_R": Vector3(18, 0, 0), "knee_L": Vector3(18, 0, 0)})
	# leave the ground for a high catch
	_hips_y(a, 0.4, 0.14)
	_apply(a, 0.9, {"shoulder_R": Vector3(60, 0, 20), "shoulder_L": Vector3(60, 0, -20),
		"elbow_R": Vector3(-70, 0, 0), "elbow_L": Vector3(-70, 0, 0)})
	_hips_y(a, 0.9, -0.02)


static func _throw(a: Animation) -> void:
	a.length = 0.9
	a.loop_mode = Animation.LOOP_NONE
	_apply(a, 0.0, {"hips": Vector3(0, -20, 0), "chest": Vector3(0, -20, 0),
		"shoulder_R": Vector3(-120, 0, 10), "elbow_R": Vector3(-80, 0, 0),
		"shoulder_L": Vector3(60, 0, -20), "hip_R": Vector3(-14, 0, 0), "hip_L": Vector3(10, 0, 0)})
	_apply(a, 0.45, {"hips": Vector3(0, 16, 0), "chest": Vector3(0, 22, 0),
		"shoulder_R": Vector3(90, 0, 0), "elbow_R": Vector3(-10, 0, 0),
		"shoulder_L": Vector3(30, 0, -30), "hip_R": Vector3(14, 0, 0), "hip_L": Vector3(-10, 0, 0)})
	_hips_y(a, 0.0, -0.03)
	_hips_y(a, 0.45, -0.08)
	_apply(a, 0.9, {"shoulder_R": Vector3(30, 0, 20), "elbow_R": Vector3(-40, 0, 0)})


static func _celebrate(a: Animation) -> void:
	a.length = 2.4
	_apply(a, 0.0, {"hips": Vector3(0, 0, 0), "spine": Vector3(4, 0, 0),
		"shoulder_R": Vector3(10, 0, 20), "shoulder_L": Vector3(10, 0, -20)})
	_apply(a, 0.25, {"spine": Vector3(-8, 0, 0), "chest": Vector3(-6, 0, 0),
		"shoulder_R": Vector3(170, 0, 20), "elbow_R": Vector3(-10, 0, 0),
		"shoulder_L": Vector3(170, 0, -24), "elbow_L": Vector3(-10, 0, 0),
		"head": Vector3(-20, 0, 0)})
	_hips_y(a, 0.25, 0.1)
	_apply(a, 0.5, {"spine": Vector3(-4, 0, 0), "shoulder_R": Vector3(150, 0, 20),
		"shoulder_L": Vector3(150, 0, -20), "head": Vector3(-12, 0, 0)})
	_hips_y(a, 0.5, 0.0)
	_apply(a, 0.9, {"spine": Vector3(-8, 0, 0), "shoulder_R": Vector3(175, 0, 20),
		"shoulder_L": Vector3(175, 0, -24), "head": Vector3(-20, 0, 0)})
	_hips_y(a, 0.9, 0.12)
	_apply(a, 1.5, {"spine": Vector3(2, 0, 0), "shoulder_R": Vector3(60, 0, 20),
		"shoulder_L": Vector3(60, 0, -20)})
	_hips_y(a, 1.5, 0.0)
	_apply(a, 2.4, {"spine": Vector3(4, 0, 0), "shoulder_R": Vector3(10, 0, 20),
		"shoulder_L": Vector3(10, 0, -20)})


static func _appeal(a: Animation) -> void:
	a.length = 1.6
	_apply(a, 0.0, {"spine": Vector3(0, 0, 0), "shoulder_R": Vector3(10, 0, 20),
		"shoulder_L": Vector3(10, 0, -20), "head": Vector3(0, 0, 0)})
	_apply(a, 0.3, {"spine": Vector3(14, 0, 0), "chest": Vector3(10, 0, 0), "head": Vector3(-20, 0, 0),
		"shoulder_R": Vector3(140, 0, 26), "shoulder_L": Vector3(140, 0, -26),
		"elbow_R": Vector3(-20, 0, 0), "elbow_L": Vector3(-20, 0, 0)})
	_hips_y(a, 0.3, 0.02)
	_apply(a, 1.2, {"spine": Vector3(16, 0, 0), "chest": Vector3(12, 0, 0), "head": Vector3(-24, 0, 0),
		"shoulder_R": Vector3(150, 0, 26), "shoulder_L": Vector3(150, 0, -26)})
	_apply(a, 1.6, {"shoulder_R": Vector3(10, 0, 20), "shoulder_L": Vector3(10, 0, -20)})


static func _signal(a: Animation, runs: int) -> void:
	if runs == 0:
		# out: the right arm goes up with the finger, the left stays down
		a.length = 1.6
		a.loop_mode = Animation.LOOP_NONE
		_apply(a, 0.0, {"shoulder_R": Vector3(10, 0, 20), "shoulder_L": Vector3(10, 0, -20)})
		_apply(a, 0.3, {"spine": Vector3(-4, 0, 0), "shoulder_R": Vector3(172, 0, 12),
			"elbow_R": Vector3(-8, 0, 0), "head": Vector3(-12, 0, 0)})
		_apply(a, 1.2, {"spine": Vector3(-4, 0, 0), "shoulder_R": Vector3(176, 0, 12),
			"elbow_R": Vector3(-4, 0, 0), "head": Vector3(-12, 0, 0)})
		_apply(a, 1.6, {"shoulder_R": Vector3(10, 0, 20), "head": Vector3(0, 0, 0)})
		return
	a.length = 1.4
	_apply(a, 0.0, {"shoulder_R": Vector3(10, 0, 20), "shoulder_L": Vector3(10, 0, -20)})
	if runs == 4:
		# both arms out to the side, sweeping
		_apply(a, 0.25, {"shoulder_R": Vector3(0, 0, 80), "shoulder_L": Vector3(0, 0, -80),
			"elbow_R": Vector3(0, 0, 0), "elbow_L": Vector3(0, 0, 0)})
		_apply(a, 0.9, {"shoulder_R": Vector3(0, 0, 85), "shoulder_L": Vector3(0, 0, -85)})
	else:
		# both arms straight up
		_apply(a, 0.25, {"shoulder_R": Vector3(170, 0, 16), "shoulder_L": Vector3(170, 0, -16)})
		_apply(a, 0.9, {"shoulder_R": Vector3(175, 0, 18), "shoulder_L": Vector3(175, 0, -18)})
	_apply(a, 1.4, {"shoulder_R": Vector3(10, 0, 20), "shoulder_L": Vector3(10, 0, -20)})


static func _keeper(a: Animation) -> void:
	a.length = 2.0
	_apply(a, 0.0, {"hips": Vector3(10, 0, 0), "spine": Vector3(16, 0, 0), "chest": Vector3(10, 0, 0),
		"head": Vector3(-10, 0, 0), "hip_R": Vector3(50, 0, 6), "hip_L": Vector3(50, 0, -6),
		"knee_R": Vector3(85, 0, 0), "knee_L": Vector3(85, 0, 0), "ankle_R": Vector3(-30, 0, 0), "ankle_L": Vector3(-30, 0, 0),
		"shoulder_R": Vector3(50, 0, 18), "elbow_R": Vector3(-40, 0, 0),
		"shoulder_L": Vector3(50, 0, -18), "elbow_L": Vector3(-40, 0, 0)})
	_hips_y(a, 0.0, -0.34)
	_apply(a, 1.0, {"hips": Vector3(12, 0, 0), "spine": Vector3(18, 0, 0), "chest": Vector3(12, 0, 0),
		"head": Vector3(-12, 0, 0), "hip_R": Vector3(52, 0, 6), "hip_L": Vector3(52, 0, -6),
		"knee_R": Vector3(88, 0, 0), "knee_L": Vector3(88, 0, 0), "ankle_R": Vector3(-32, 0, 0), "ankle_L": Vector3(-32, 0, 0),
		"shoulder_R": Vector3(54, 0, 18), "elbow_R": Vector3(-44, 0, 0),
		"shoulder_L": Vector3(54, 0, -18), "elbow_L": Vector3(-44, 0, 0)})
	_hips_y(a, 1.0, -0.36)
	_apply(a, 2.0, {"hips": Vector3(10, 0, 0), "spine": Vector3(16, 0, 0), "chest": Vector3(10, 0, 0),
		"head": Vector3(-10, 0, 0), "hip_R": Vector3(50, 0, 6), "hip_L": Vector3(50, 0, -6),
		"knee_R": Vector3(85, 0, 0), "knee_L": Vector3(85, 0, 0), "ankle_R": Vector3(-30, 0, 0), "ankle_L": Vector3(-30, 0, 0),
		"shoulder_R": Vector3(50, 0, 18), "elbow_R": Vector3(-40, 0, 0),
		"shoulder_L": Vector3(50, 0, -18), "elbow_L": Vector3(-40, 0, 0)})
	_hips_y(a, 2.0, -0.34)


static func _clap(a: Animation) -> void:
	a.length = 1.0
	_apply(a, 0.0, {"shoulder_R": Vector3(70, 0, 20), "shoulder_L": Vector3(70, 0, -20),
		"elbow_R": Vector3(-80, 0, 0), "elbow_L": Vector3(-80, 0, 0)})
	_apply(a, 0.2, {"shoulder_R": Vector3(80, 0, 8), "shoulder_L": Vector3(80, 0, -8),
		"elbow_R": Vector3(-100, 0, 0), "elbow_L": Vector3(-100, 0, 0)})
	_apply(a, 0.5, {"shoulder_R": Vector3(70, 0, 20), "shoulder_L": Vector3(70, 0, -20),
		"elbow_R": Vector3(-80, 0, 0), "elbow_L": Vector3(-80, 0, 0)})
	_apply(a, 0.7, {"shoulder_R": Vector3(80, 0, 8), "shoulder_L": Vector3(80, 0, -8),
		"elbow_R": Vector3(-100, 0, 0), "elbow_L": Vector3(-100, 0, 0)})
	_apply(a, 1.0, {"shoulder_R": Vector3(70, 0, 20), "shoulder_L": Vector3(70, 0, -20),
		"elbow_R": Vector3(-80, 0, 0), "elbow_L": Vector3(-80, 0, 0)})


static func _sit(a: Animation) -> void:
	a.length = 1.0
	_apply(a, 0.0, {"hips": Vector3(0, 0, 0), "hip_R": Vector3(80, 0, 0), "hip_L": Vector3(80, 0, 0),
		"knee_R": Vector3(80, 0, 0), "knee_L": Vector3(80, 0, 0),
		"shoulder_R": Vector3(65, 0, 20), "elbow_R": Vector3(-40, 0, 0),
		"shoulder_L": Vector3(65, 0, -20), "elbow_L": Vector3(-40, 0, 0), "spine": Vector3(6, 0, 0)})
	_hips_y(a, 0.0, -0.44)
