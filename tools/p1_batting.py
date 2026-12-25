#!/usr/bin/env python3
"""Patch 1: batting through BattingPhysics, honest dismissals, real wides.

Every replacement is asserted, so a partially applied run cannot leave the
file in a broken state.
"""
import re, sys, io

P = '/home/user/cricket/scripts/match_manager.gd'
s = io.open(P, encoding='utf-8').read()
orig = s


def sub(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND:\n' + old[:300]
    s = s.replace(old, new, count)


# ---------------------------------------------------------------- state
sub('''var last_dot := -1
''', '''var last_dot := -1

## ---- the batting model ------------------------------------------------
## the ball's numbers when it reached the bat, and the stroke that was played
var rng := RandomNumberGenerator.new()
var shot_kind := ""
var live_control := 0.5
var chosen_shot := "drive"
var swing_err := 0.0
var aim_value := 0.0
var aim_marker: MeshInstance3D
## \"pace\" or \"spin\" for the ball in flight
var delivery_kind := "pace"
## the bowler overstepped: no ball, free hit next
var overstep := false
## where this delivery pitched, so LBW can look at the line
var pitch_point := Vector3.ZERO
## a swing has been played and the ball has not reached the bat yet
var contact_pending := false
''')

# ---------------------------------------------------------------- ready
sub('''	# --fast runs the match at several times speed, for quick testing''',
    '''	# the aim marker: shows where the chosen stroke will send the ball
	aim_marker = MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.42, 0.02, 5.6)
	aim_marker.mesh = am
	var am_mat := StandardMaterial3D.new()
	am_mat.albedo_color = Color(0.35, 0.95, 0.55, 0.55)
	am_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_marker.material_override = am_mat
	aim_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_marker.visible = false
	add_child(aim_marker)
	rng.randomize()

	# --fast runs the match at several times speed, for quick testing''')

# ---------------------------------------------------------------- between balls
sub('''	swing_pressed = false
	resolved = false
	ai_swing_planned = false
	swing_shot = ""
	pending_extra = ""''',
    '''	swing_pressed = false
	resolved = false
	ai_swing_planned = false
	swing_shot = ""
	contact_pending = false
	shot_kind = ""
	pending_extra = ""
	pitch_point = Vector3.ZERO
	overstep = false
	if aim_marker:
		aim_marker.visible = false''')

# ---------------------------------------------------------------- flight
start = s.index('func _process_flight(delta: float) -> void:')
end = s.index('func _handle_bat_input() -> void:')
new_flight = '''func _process_flight(delta: float) -> void:
	flight_t += delta
	# keep the bowler from freezing once his delivery clip finishes
	if bowler_actor and is_instance_valid(bowler_actor) and bowler_actor.anim and not bowler_actor.anim.is_playing():
		bowler_actor.play("idle", 0.2)
	ball.step(delta)
	if flight_t < 0.1:
		hud.set_speed(ball.speed_kmh(), _bowl_type_name())
	# remember where the ball pitched: LBW and the length of the ball need it
	if ball.bounce_count == 1 and (pitch_point == Vector3.ZERO or ball.position.y < pitch_point.y):
		pitch_point = ball.position

	# the player's aim marker, and the shot he is about to play
	if player_batting and not resolved:
		_update_aim_marker()

	# player input: a shot key, SPACE or the left mouse button plays a stroke
	if player_batting and not resolved:
		_handle_bat_input()
		if auto_play and not swing_pressed and _time_to_bat() <= auto_bat_time:
			if auto_bat_shot == "":
				var plan := BattingPhysics.ai_pick_shot(_delivery_length(), ball.at_bat_x, delivery_kind, 0.75, -1.0, 1.0, rng)
				auto_bat_shot = String(plan["shot"])
				auto_bat_time = maxf(float(plan["err"]) + 0.10, 0.01)
			_auto_bat_press(0.0)

	# the batting AI picks its stroke the way a batter does: just before the ball
	if not player_batting and not resolved and not ai_swing_planned:
		if _time_to_bat() <= 0.30:
			_ai_plan_shot()

	# a swing whose stroke the batter mis-timed: the ball still runs on to the
	# stumps, so a swing and a miss can be bowled or leg before
	if contact_pending and ball.position.z >= BAT_Z:
		contact_pending = false
		_resolve_contact(swing_err, swing_shot, swing_aim, not player_batting)

	# the ball reached the bat line and nothing has happened yet
	if not resolved and not ball.hit_by_bat and ball.position.z >= BAT_Z:
		if swing_pressed:
			# the swing was resolved above; if it was a miss the ball runs on
			pass
		elif flight_t - _bat_arrival() > 0.02:
			_ball_passed_bat(false)

	# the ball carried on past the stumps: bowled, leg before, or the keeper
	if not resolved and not ball.hit_by_bat and ball.position.z >= 10.14:
		_ball_passed_bat(swing_pressed or ai_swing_planned)
		return

	# keeper collects a ball that has gone past him
	if ball.active and ball.position.z > 11.4:
		_keeper_takes()

	# ball died on its own
	if not ball.active and state == St.FLIGHT and not resolved:
		_keeper_takes()


func _bat_arrival() -> float:
	return flight_t + _time_to_bat()


## Seconds until the ball reaches the bat line (negative once it has gone past).
func _time_to_bat() -> float:
	var vz := ball.velocity.z
	if absf(vz) < 0.5:
		return 9.0
	return (BAT_Z - ball.position.z) / vz


## How far in front of the stumps this delivery pitched, in metres.
func _delivery_length() -> float:
	if pitch_point != Vector3.ZERO:
		return clampf(10.06 - pitch_point.z, 0.3, 11.0)
	return clampf(float(last_delivery.get("length", 5.0)), 0.3, 11.0)


## Where the bat would send the ball for the chosen stroke: an arrow on the
## ground from the batter out toward the shot's sector.
func _update_aim_marker() -> void:
	if aim_marker == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var w := maxf(get_viewport().get_visible_rect().size.x, 1.0)
	var mv := clampf((mouse.x / w - 0.5) * 2.0, -1.0, 1.0)
	if Input.is_action_pressed("move_left"):
		mv = -1.0
	if Input.is_action_pressed("move_right"):
		mv = 1.0
	aim_value = lerpf(aim_value, mv, 0.25)
	var d: Dictionary = BattingPhysics.SHOTS.get(chosen_shot, BattingPhysics.SHOTS["drive"])
	var ang := deg_to_rad(float(d["angle"]) + aim_value * float(d["arc"]))
	var dir := Vector3(sin(ang), 0.0, -cos(ang))
	aim_marker.visible = player_batting and state == St.FLIGHT
	aim_marker.global_position = Vector3(STRIKER_SPOT.x, 0.02, STRIKER_SPOT.z) + dir * 6.0
	aim_marker.rotation.y = ang


'''
s = s[:start] + new_flight + s[end:]

# ---------------------------------------------------------------- input
start = s.index('func _handle_bat_input() -> void:')
end = s.index('func _auto_bat_press(t_to_bat: float) -> void:')
new_input = '''func _handle_bat_input() -> void:
	var pressed_shot := ""
	if Input.is_action_just_pressed("shot_1"):
		pressed_shot = "drive"
	elif Input.is_action_just_pressed("shot_2"):
		pressed_shot = "straight"
	elif Input.is_action_just_pressed("shot_3"):
		pressed_shot = "pull"
	elif Input.is_action_just_pressed("shot_4"):
		pressed_shot = "cut"
	elif Input.is_action_just_pressed("shot_5"):
		pressed_shot = "sweep"
	elif Input.is_action_just_pressed("shot_6"):
		pressed_shot = "reverse_sweep"
	elif Input.is_action_just_pressed("shot_7"):
		pressed_shot = "defend"
	elif Input.is_action_just_pressed("shot_8"):
		pressed_shot = "loft"
	elif Input.is_action_just_pressed("deliver"):
		# SPACE or the left mouse button plays the stroke last chosen
		pressed_shot = chosen_shot
	if pressed_shot == "":
		return
	chosen_shot = pressed_shot
	swing_pressed = true
	swing_shot = pressed_shot
	swing_press_t = flight_t
	# the timing error is simply how long the ball still had to travel: press
	# as it arrives and the stroke is middled, press early and it is early
	swing_err = -_time_to_bat()
	if absf(aim_value) < 0.08:
		swing_aim = clampf((get_viewport().get_mouse_position().x / maxf(get_viewport().get_visible_rect().size.x, 1.0) - 0.5) * 2.0, -1.0, 1.0)
	else:
		swing_aim = aim_value
	contact_pending = true
	if aim_marker:
		aim_marker.visible = false
	_swing_clip(pressed_shot)
	AudioBank.play("whoosh", -12.0)


'''
s = s[:start] + new_input + s[end:]

# ---------------------------------------------------------------- auto press
sub('''func _auto_bat_press(t_to_bat: float) -> void:
	swing_pressed = true
	swing_press_t = flight_t
	swing_shot = auto_bat_shot
	swing_aim = randf_range(-0.7, 0.7)
	_swing_clip(auto_bat_shot)
	auto_bat_shot = ""
	auto_bat_time = randf_range(0.02, 0.15)''',
    '''func _auto_bat_press(_t_to_bat: float) -> void:
	swing_pressed = true
	swing_press_t = flight_t
	swing_shot = auto_bat_shot
	swing_aim = randf_range(-0.7, 0.7)
	swing_err = -_time_to_bat()
	contact_pending = true
	_swing_clip(auto_bat_shot)
	auto_bat_shot = ""
	auto_bat_time = randf_range(0.02, 0.15)''')

# ---------------------------------------------------------------- AI shot
start = s.index('func _ai_plan_shot() -> void:')
end = s.index('## Plays a shot clip from just before the swing peak')
new_ai = '''func _ai_plan_shot() -> void:
	ai_swing_planned = true
	var squad: Array = GameData.playing_eleven(rules.batting_team())
	var pdata: Dictionary = squad[rules.striker_index]
	var skill := float(pdata["bat"]) / 100.0
	# how hard the side needs to push: the required rate in a chase, or the
	# rate the innings wants against par
	var need := -1.0
	if rules.target > 0:
		need = CricketLaws.required_rate(int(rules.current()["runs"]), int(rules.current()["wickets"]), int(rules.current()["balls"]), rules.overs_limit(), rules.target)
	var plan := BattingPhysics.ai_pick_shot(_delivery_length(), ball.at_bat_x, delivery_kind, skill, need, 1.0, rng)
	ai_shot = String(plan["shot"])
	ai_err = float(plan["err"])
	swing_shot = ai_shot
	swing_aim = float(plan["aim"])
	swing_err = ai_err
	swing_pressed = true
	swing_press_t = flight_t
	contact_pending = true
	if debug_match:
		print("AI PLAN shot %s err %.3f need %.1f" % [ai_shot, ai_err, need])
	_swing_clip(ai_shot)


'''
s = s[:start] + new_ai + s[end:]

# ---------------------------------------------------------------- resolve contact
start = s.index('func _resolve_contact(err: float, shot_name: String, aim: float, is_ai: bool) -> void:')
end = s.index('## Point where the ball meets the bat, taken from the bat itself.')
new_resolve = '''func _resolve_contact(err: float, shot_name: String, aim: float, is_ai: bool) -> void:
	resolved = true
	var squad: Array = GameData.playing_eleven(rules.batting_team())
	var si := rules.striker_index
	var skill := 0.75
	if si >= 0 and si < squad.size():
		skill = float(squad[si]["bat"]) / 100.0
	var diff := 1.0 if is_ai else GameData.difficulty_scale()
	var q: float = BattingPhysics.timing_quality(err, shot_name, skill, diff)
	var length := _delivery_length()
	var bx := ball.at_bat_x
	var suit: float = BattingPhysics.suitability(shot_name, length, bx, delivery_kind)
	# the ball that is still 10 cm away from the bat when the stroke finishes
	# has not been hit at all
	if swing_err > 0.30 or ball.position.z < BAT_Z - 0.5:
		shot_kind = "miss"
		_missed_swing()
		contact_pending = false
		return
	if debug_match:
		print("CONTACT | err %.3f | q %.2f | suit %.2f | len %.1f (%s) | line %s | shot %s | ai %s" % [
			err, q, suit, length, BattingPhysics.length_name(length), BattingPhysics.line_name(bx), shot_name, str(is_ai)])
	var contact := _bat_contact_point()
	var edge := q > 0.0 and rng.randf() < BattingPhysics.edge_chance(shot_name, q, suit, bx)
	if q < 0.08:
		# beaten all ends up: the ball carries on past the bat
		shot_kind = "miss"
		_missed_swing()
		contact_pending = false
		if player_batting:
			hud.show_message("BEATEN!", Color(1.0, 0.6, 0.35), 1.0)
		return
	if edge:
		var ef: Dictionary = BattingPhysics.edge_flight(q, q > 0.42, ball.at_bat_vel, rng)
		ball.launch(contact, ef["vel"], true)
		shot_kind = "edge"
		live_control = q * 0.4
		AudioBank.play_bat(clampf(q, 0.1, 0.6), 0.4)
		hud.show_message("EDGED!", Color(1, 0.6, 0.3), 1.2)
		cam.shuffle(0.4)
	else:
		var st: Dictionary = BattingPhysics.stroke(shot_name, q, err, aim, suit, ball.at_bat_vel, skill, rng)
		ball.launch(contact, st["vel"], true)
		shot_kind = String(st["kind"])
		live_control = float(st["quality"])
		AudioBank.play_bat(q, q)
		var words := "MISSED"
		if q > 0.9:
			words = "PERFECT!"
		elif q > 0.75:
			words = "GREAT SHOT!"
		elif q > 0.55:
			words = "GOOD"
		elif q > 0.35:
			words = "THICK EDGE"
		elif q > 0.15:
			words = "EDGED"
		else:
			words = "SKIED!"
		hud.show_message(words, Color(1.0, 0.9, 0.4) if q > 0.6 else Color(1, 0.65, 0.4), 1.1)
		cam.shuffle(0.25 + q * 0.5)
	ball.hit_by_bat = true
	ball.bounce_count = 0
	shot_kind = shot_kind if shot_kind != "" else "clean"
	contact_pending = false
	cam.focus(CameraRig.Mode.SHOT, BAT_POS)
	# the batter sets off for the runs he thinks are there
	if not player_batting or auto_play:
		var near := _nearest_fielder_dist()
		var plan_runs: int = BattingPhysics.ai_run_plan(ball.position, ball.velocity, near, FieldingAI.CHASE_SPEED, live_control)
		run_target = plan_runs
		run_hinted = true
	else:
		run_target = 0
		run_hinted = false
	state = St.INPLAY
	state_t = 0.0
	if debug_match:
		print("  -> INPLAY | kind %s | control %.2f | runs wanted %d" % [shot_kind, live_control, run_target])


## Distance from the ball to the nearest fielder, the number the batting AI uses.
func _nearest_fielder_dist() -> float:
	var fb := Vector3(ball.position.x, 0.0, ball.position.z)
	var best := 99.0
	for f in field_actors:
		best = minf(best, f.global_position.distance_to(fb))
	if keeper_actor:
		best = minf(best, keeper_actor.global_position.distance_to(fb))
	return best


## The ball has gone past the bat without being hit: bowled, leg before, a wide
## or the keeper.offered: the batter swung at it.
func _ball_passed_bat(offered: bool) -> void:
	if resolved:
		return
	resolved = true
	var pos := Vector3(ball.at_bat_x, ball.at_bat_y, BAT_Z)
	var vel := ball.at_bat_vel
	# a ball that is too wide or too high is a wide, unless it was hit
	var too_wide := absf(ball.at_bat_x) > 0.60
	var too_high := ball.at_bat_y > 1.55
	if (too_wide or too_high) and not ball.hit_by_bat:
		_extra_ball("wide")
		return
	var would: Dictionary = BattingPhysics.would_hit_stumps(pos, vel)
	if bool(would["hit"]):
		_wicket_bowled(not offered)
		return
	# the ball struck the pads in front of the stumps: an appeal for leg before
	var pad := absf(ball.at_bat_x) < 0.34 and ball.at_bat_y < 0.62
	if pad:
		var lb: Dictionary = BattingPhysics.lbw_possible(pitch_point.x, true, offered)
		# the umpire gives most of them, and the close ones go with the bowler
		var give := 0.62 + (0.18 if absf(ball.at_bat_x) < 0.16 else 0.0)
		if bool(lb["out"]) and rng.randf() < give:
			_wicket_lbw()
			return
	_keeper_takes()


## A wide or a no ball, decided by the ball itself rather than a dice roll.
func _extra_ball(kind: String) -> void:
	ball.stop()
	resolved = true
	if kind == "wide":
		hud.show_message("WIDE", Color(1.0, 0.85, 0.4), 1.4)
		hud.set_commentary("Wide down the leg side." if ball.at_bat_x < 0.0 else "Wide outside off.")
		AudioBank.play("ui_click", -14.0)
		_finish_ball({"extra": "wide", "runs": 0, "bowler": _bowler_name()})
	else:
		hud.show_message("NO BALL", Color(1.0, 0.8, 0.4), 1.4)
		hud.set_commentary("No ball! Free hit coming up.")
		_finish_ball({"extra": "noball", "runs": 0, "bowler": _bowler_name()})


'''
s = s[:start] + new_resolve + s[end:]

# ---------------------------------------------------------------- bowled / lbw / keeper
sub('''func _wicket_bowled() -> void:
	ball.stop()
	AudioBank.play("stumps", -2.0)
	cam.shuffle(1.0)
	# runs completed before the ball bowled him still count, as in the laws
	_settle_running(true)
	_finish_ball({"wicket": true, "wicket_type": "bowled", "bowler": _bowler_name(), "runs": runs_done, "batter_runs": runs_done})''',
    '''func _wicket_bowled(left_alone: bool = false) -> void:
	ball.stop()
	AudioBank.play("stumps", -2.0)
	cam.shuffle(1.0)
	if left_alone:
		hud.set_commentary("Bowled him! He let it go and it hit the stumps.")
	# runs completed before the ball bowled him still count, as in the laws
	_settle_running(true)
	_finish_ball({"wicket": true, "wicket_type": "bowled", "bowler": _bowler_name(), "runs": runs_done, "batter_runs": runs_done})


## Leg before wicket: the ball was hitting the stumps and struck the pads.
func _wicket_lbw() -> void:
	ball.stop()
	AudioBank.play("wicket", -3.0)
	cam.shuffle(0.8)
	if umpire_actor:
		umpire_actor.play("appeal", 0.1)
	if striker_actor:
		striker_actor.play("appeal", 0.15)
	hud.show_message("LBW!", Color(1.0, 0.4, 0.3), 1.8)
	hud.set_commentary("That is plumb! Leg before wicket.")
	_settle_running(false)
	_finish_ball({"wicket": true, "wicket_type": "lbw", "bowler": _bowler_name(), "runs": runs_done, "batter_runs": runs_done})''')

start = s.index('func _keeper_takes() -> void:')
end = s.index('func _process_inplay(delta: float) -> void:')
new_keeper = '''func _keeper_takes() -> void:
	if debug_match:
		print("KEEPER TAKES | state %d | z %.2f | y %.2f | resolved %s | hit %s" % [state, ball.position.z, ball.position.y, str(resolved), str(ball.hit_by_bat)])
	# an edged ball is only caught if the keeper can actually reach it; a ball
	# flying over his head runs away for byes
	var reachable := ball.position.y < 1.75 and absf(ball.position.x) < 1.35
	if ball.hit_by_bat and shot_kind == "edge":
		if reachable:
			ball.stop()
			keeper_actor.play("catch", 0.1)
			AudioBank.play("catch", -5.0)
			_caught_by(keeper_actor)
			return
		# through the slips for runs
		ball.active = true
	if ball.hit_by_bat:
		ball.stop()
		keeper_actor.play("catch", 0.1)
		AudioBank.play("catch", -6.0)
		_settle_running(true)
		_finish_ball({"runs": runs_done, "batter_runs": runs_done, "bowler": _bowler_name()})
		return
	# the ball beat the bat and is still going: the keeper gathers it
	ball.stop()
	keeper_actor.play("catch", 0.1)
	var was_swing := swing_pressed or ai_swing_planned
	if was_swing and not resolved:
		resolved = true
	# the keeper can only miss the ball if it was very wide or very high
	var byes := 0
	if absf(ball.at_bat_x) > 0.85 or ball.at_bat_y > 1.9:
		byes = 1 + (1 if rng.randf() < 0.25 else 0)
	if byes > 0:
		hud.show_message("BYES" if not was_swing else "BYES", Color(0.8, 0.9, 1.0), 1.4)
		AudioBank.play("catch", -6.0)
		_finish_ball({"extra": "bye", "runs": byes, "bowler": _bowler_name()})
		return
	AudioBank.play("catch", -6.0)
	# a run through to the keeper counts if the batters were past the middle
	_settle_running(true)
	var res := {"runs": runs_done, "bowler": _bowler_name()}
	if pending_extra != "":
		res["extra"] = pending_extra
		res["runs"] = 0
	else:
		res["batter_runs"] = runs_done
	_finish_ball(res)


'''
s = s[:start] + new_keeper + s[end:]

# ---------------------------------------------------------------- run-up: delivery kind + overstep
sub('''func _start_runup() -> void:
	# set the delivery now, so the run-up and release match it
	var bowler_idx: int = _current_bowler_index()
	var squad: Array = GameData.playing_eleven(rules.bowling_team())
	var pdata: Dictionary = squad[bowler_idx]
	if player_batting:
		aim_line = randf_range(-0.55, 0.55)
		aim_length = randf_range(2.0, 8.6)
		bowl_type_index = _ai_pick_bowl_type(pdata, aim_length)
		release_quality = clampf(randf_range(0.55, 1.0) * _diff_ai(), 0.0, 1.0)
		if randf() < 0.03:
			pending_extra = "wide"
	last_delivery = _build_delivery(pdata)''',
    '''func _start_runup() -> void:
	# set the delivery now, so the run-up and release match it
	var bowler_idx: int = _current_bowler_index()
	var squad: Array = GameData.playing_eleven(rules.bowling_team())
	var pdata: Dictionary = squad[bowler_idx]
	if player_batting:
		# the AI bowler aims most balls at the stumps, and mixes in a wider one
		aim_line = randfn(0.0, 0.42)
		if rng.randf() < 0.18:
			aim_line = clampf(aim_line * 2.2, -1.0, 1.0)
		aim_length = randf_range(1.6, 8.8)
		bowl_type_index = _ai_pick_bowl_type(pdata, aim_length)
		release_quality = clampf(randf_range(0.55, 1.0) * _diff_ai(), 0.0, 1.0)
	# a bowler oversteps the crease now and then, which is a no ball
	overstep = rng.randf() < (0.012 + (1.0 - release_quality) * 0.05)
	last_delivery = _build_delivery(pdata)
	delivery_kind = "spin" if String(last_delivery["type"]) in ["OFF SPIN", "LEG SPIN", "GOOGLY"] else "pace"''')

# ---------------------------------------------------------------- delivery: kind + legality values
sub('''	return {
		"type": tname, "speed": speed, "length": clampf(length, 0.7, 10.5),
		"line": clampf(line, -1.3, 1.3), "swing": swing, "spin": spin,
	}''',
    '''	return {
		"type": tname, "speed": speed, "length": clampf(length, 0.7, 10.5),
		"line": clampf(line, -1.3, 1.3), "swing": swing, "spin": spin,
		"kind": "spin" if tname in ["OFF SPIN", "LEG SPIN", "GOOGLY"] else "pace",
	}''')

# ---------------------------------------------------------------- launch: pitch feel + overstep marker
sub('''	ball.swing = float(d["swing"])
	ball.spin = float(d["spin"])
	ball.launch(rel, vel, true)''',
    '''	ball.swing = float(d["swing"])
	ball.spin = float(d["spin"])
	ball.delivery_kind = String(d.get("kind", "pace"))
	# the surface the match is played on changes the bounce
	var pitch_type := String(stadium.get("pitch_type", "balanced"))
	ball.pitch_bounce = 1.04 if delivery_kind == "pace" else 0.98
	if pitch_type == "pace":
		ball.pitch_bounce *= 1.06
	elif pitch_type == "spin":
		ball.pitch_bounce *= 0.94
	ball.outfield_drag = 1.0
	ball.launch(rel, vel, true)''')

# ---------------------------------------------------------------- keep the old defs out
sub('''## angle = degrees from straight (toward the bowler), elevation = launch angle
const SHOT_DEFS := {
	"drive": {"angle": 34.0, "elev": 9.0, "speed": 30.0, "power": 1.0},
	"straight": {"angle": 4.0, "elev": 6.0, "speed": 32.0, "power": 1.05},
	"pull": {"angle": 118.0, "elev": 17.0, "speed": 30.0, "power": 1.05},
	"cut": {"angle": 78.0, "elev": 6.0, "speed": 29.0, "power": 1.0},
	"sweep": {"angle": 136.0, "elev": 9.0, "speed": 26.0, "power": 0.9},
	"reverse_sweep": {"angle": 165.0, "elev": 11.0, "speed": 26.0, "power": 0.9},
	"defend": {"angle": 2.0, "elev": -4.0, "speed": 9.0, "power": 0.5},
	"loft": {"angle": 12.0, "elev": 32.0, "speed": 33.0, "power": 1.15},
}

''', '')

io.open(P, 'w', encoding='utf-8').write(s)
print('p1 applied, %d -> %d lines' % (orig.count('\n'), s.count('\n')))
