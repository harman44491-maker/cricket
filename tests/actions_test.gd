extends SceneTree
## Audits every animation clip a player can play: does the clip exist on the
## actor, does it run, is it looped or one-shot as the game expects, and does
## the bat follow its own path for the batting strokes.
##
## Run: Godot --headless --path . --script tests/actions_test.gd

var fails := 0
var checks := 0

const LOOPED := ["idle", "stance", "walk", "run", "runup", "keeper_crouch", "sit"]
const ONESHOT := [
	"drive", "straight", "pull", "hook", "cut", "sweep", "reverse_sweep", "defend", "loft",
	"bowl_pace", "bowl_spin", "dive", "catch", "throw",
	"celebrate", "appeal", "signal_four", "signal_six", "clap",
]


func _check(ok: bool, what: String) -> void:
	checks += 1
	if ok:
		print("PASS  ", what)
	else:
		fails += 1
		print("FAIL  ", what)


func _make(kind: String) -> PlayerActor:
	var a := PlayerActor.new()
	get_root().add_child(a)
	var pdata := {"name": "Test " + kind, "bat": 78, "bowl": 76, "role": kind}
	# autoloads are absent in --script mode, so the kit is spelled out here
	var kit := {
		"shirt": Color(0.15, 0.3, 0.7), "trim": Color(0.95, 0.7, 0.15),
		"pants": Color(0.12, 0.25, 0.6), "accent": Color(0.95, 0.7, 0.15),
		"sleeve": Color(0.15, 0.3, 0.7), "collar": Color(0.95, 0.7, 0.15),
		"cap": Color(0.15, 0.3, 0.7), "code": "TEST", "gradient": 0.0,
	}
	a.setup(kind, kit, pdata, 1.0, Color(0.72, 0.55, 0.42), true, "coloured")
	return a


func _init() -> void:
	SeedRandom()
	var kinds := ["batsman", "bowler", "fielder", "keeper", "umpire"]
	var actors := {}
	for k in kinds:
		var a := _make(k)
		actors[k] = a
		_check(a.anim != null, "%s has an animation player" % k)
	# every clip the library promises must exist on every actor
	var clip_list := AnimationLib.CLIPS.duplicate()
	print("CLIP LIST (%d): %s" % [clip_list.size(), ", ".join(clip_list)])
	for k in kinds:
		var a: PlayerActor = actors[k]
		var missing: Array = []
		for clip in clip_list:
			if not a.anim.has_animation(clip):
				missing.append(clip)
		_check(missing.is_empty(), "%s has all %d clips%s" % [
			k, clip_list.size(), "" if missing.is_empty() else " (missing: " + ", ".join(missing) + ")"])
	# playing each clip must actually start it and keep a sane length
	for k in kinds:
		var a: PlayerActor = actors[k]
		for clip in clip_list:
			if not a.anim.has_animation(clip):
				continue
			var len_s: float = a.anim.get_animation(clip).length
			_check(len_s > 0.05, "%s clip %s has a real length (%.2fs)" % [k, clip, len_s])
			a.play(clip, 0.0)
			_check(a.current_clip() == clip, "%s plays %s" % [k, clip])
	# loops vs one-shots
	for clip in LOOPED:
		for k in ["batsman", "fielder"]:
			var a: PlayerActor = actors[k]
			if not a.anim.has_animation(clip):
				continue
			var mode: int = a.anim.get_animation(clip).loop_mode
			_check(mode != Animation.LOOP_NONE, "%s: %s loops" % [k, clip])
	# is_playing_oneshot is what the fielders use to avoid cutting an action
	var bat: PlayerActor = actors["batsman"]
	bat.play("idle", 0.0)
	_check(not bat.is_playing_oneshot(), "idle is treated as a loop (not a one-shot)")
	bat.play("drive", 0.0)
	_check(bat.is_playing_oneshot(), "a stroke is treated as a one-shot")
	bat.play("run", 0.0)
	_check(not bat.is_playing_oneshot(), "run is treated as a loop")
	# the bat path: only the batsman carries the separate bat animation
	var ap: AnimationPlayer = bat.bat_ap
	_check(ap != null, "batsman has a bat path player")
	if ap != null:
		var swings := ["drive", "straight", "pull", "hook", "cut", "sweep", "reverse_sweep", "defend", "loft"]
		var miss: Array = []
		for s in swings:
			if not ap.has_animation(s):
				miss.append(s)
		_check(miss.is_empty(), "bat follows every stroke%s" % ("" if miss.is_empty() else " (missing: " + ", ".join(miss) + ")"))
		for s in swings:
			bat.play(s, 0.0)
			_check(ap.current_animation == s, "bat path runs for %s" % s)
		# in a non-batting clip the bat returns to the hand
		bat.play("run", 0.0)
		_check(ap.current_animation == "", "bat path stops when the batter runs")
	var f: PlayerActor = actors["fielder"]
	_check(f.bat_ap == null or f.bat_ap.current_animation == "", "no bat animation outside the batsman")
	# the extra actions new in this pass
	_check(bat.anim.has_animation("signal_out"), "umpire signal_out clip exists")
	var ump: PlayerActor = actors["umpire"]
	ump.play("signal_out", 0.0)
	_check(ump.current_clip() == "signal_out", "umpire plays signal_out")
	print("ACTIONS: %d checks, %d failed" % [checks, fails])
	print("ACTIONS_TESTS_OK" if fails == 0 else "ACTIONS_TESTS_FAILED")
	for k in kinds:
		var a: PlayerActor = actors[k]
		a.queue_free()
	quit()


func SeedRandom() -> void:
	seed(12345)
