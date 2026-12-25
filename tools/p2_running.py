#!/usr/bin/env python3
"""Patch 2: honest running, run plans from BattingPhysics.predict, and
run-outs only on a direct hit with the batter short of his ground."""
import io

P = '/home/user/cricket/scripts/match_manager.gd'
s = io.open(P, encoding='utf-8').read()
orig = s


def sub(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND:\n' + old[:400]
    s = s.replace(old, new, count)


# ---- a missed stroke leaves the ball live, so it can bowl the batter
sub('''func _resolve_contact(err: float, shot_name: String, aim: float, is_ai: bool) -> void:
	resolved = true
	var squad''', '''func _resolve_contact(err: float, shot_name: String, aim: float, is_ai: bool) -> void:
	# the ball is only "resolved" once it has actually left the bat: a swing and
	# a miss leaves it running on to the stumps
	var squad''')

sub('''	if swing_err > 0.30 or ball.position.z < BAT_Z - 0.5:
		shot_kind = "miss"
		_missed_swing()
		contact_pending = false
		return''', '''	if swing_err > 0.30 or ball.position.z < BAT_Z - 0.5:
		shot_kind = "miss"
		_missed_swing()
		contact_pending = false
		return''')

sub('''	ball.hit_by_bat = true
	ball.bounce_count = 0
	shot_kind = shot_kind if shot_kind != "" else "clean"
	contact_pending = false''', '''	ball.hit_by_bat = true
	ball.bounce_count = 0
	shot_kind = shot_kind if shot_kind != "" else "clean"
	contact_pending = false
	resolved = true''')

# ---- flight: one clean decision point, at the stumps
sub('''	# the ball reached the bat line and nothing has happened yet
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
		_keeper_takes()''', '''	# the ball carried on past the bat: bowled, leg before, or the keeper
	if not resolved and not ball.hit_by_bat and ball.position.z >= 10.10:
		_ball_passed_bat(swing_pressed or ai_swing_planned)
		return

	# keeper collects a ball that has gone past him
	if not resolved and ball.active and ball.position.z > 11.4:
		_keeper_takes()

	# ball died on its own
	if not resolved and not ball.active and state == St.FLIGHT:
		_keeper_takes()''')

# ---- run plan from the predicted rest of the ball, not from a dice roll
sub('''	# the batter sets off for the runs he thinks are there
	if not player_batting or auto_play:
		var near := _nearest_fielder_dist()
		var plan_runs: int = BattingPhysics.ai_run_plan(ball.position, ball.velocity, near, FieldingAI.CHASE_SPEED, live_control)
		run_target = plan_runs
		run_hinted = true
	else:
		run_target = 0
		run_hinted = false''', '''	# the batter sets off for the runs he thinks are there
	if not player_batting or auto_play:
		run_target = _run_plan_now()
		run_hinted = true
	else:
		run_target = 0
		run_hinted = false''')

# ---- the helpers: run plan, and the end the throw should go to
sub('''## Distance from the ball to the nearest fielder, the number the batting AI uses.''',
    '''## How many runs the batters can take: where the ball will come to rest and
## how long the nearest fielder needs to get there. 0..3.
func _run_plan_now() -> int:
	var pr: Dictionary = BattingPhysics.predict(ball.position, ball.velocity, StadiumBuilder.BOUNDARY_R)
	var rest: Vector3 = pr["rest"]
	var flat := Vector3(rest.x, 0.0, rest.z)
	var best := 999.0
	for f in field_actors:
		best = minf(best, f.global_position.distance_to(flat))
	var gather := float(pr["flight_time"]) + maxf(best - 1.5, 0.0) / FieldingAI.CHASE_SPEED
	return BattingPhysics.runs_worth(float(pr["rest_dist"]), gather, live_control)


## Distance from the ball to the nearest fielder, the number the batting AI uses.''')

# ---- running: R queues one run at a time, the AI runs to its plan
start = s.index('## A run is called by the player with the R key, or by the batting AI.')
end = s.index('func _finish_ball(res: Dictionary, batter_idx: int = -1) -> void:')
new_run = '''## A run is called by the player with the R key: each press queues one more
## run, so two presses mean an easy two. The batting AI does the same by itself.
func _request_run() -> void:
	if state != St.INPLAY and state != St.THROW:
		return
	if run_target <= runs_done:
		run_target = runs_done + 1
	if running or run_turn_t > 0.0:
		return
	_start_run_leg()


func _start_run_leg() -> void:
	if striker_actor == null or nonstriker_actor == null:
		return
	# each batter takes his own lane and runs to the far crease
	var s_to := -10.06 if striker_actor.global_position.z >= 0.0 else 10.06
	var n_to := 10.06 if nonstriker_actor.global_position.z < 0.0 else -10.06
	run_striker_to = Vector3(0.45, 0.0, s_to)
	run_nonstriker_to = Vector3(-0.45, 0.0, n_to)
	running = true
	# keep the striker's shot follow-through playing instead of cutting it
	if not striker_actor.is_playing_oneshot():
		striker_actor.play("run", 0.1)
	nonstriker_actor.play("run", 0.1)
	if debug_match:
		print("RUN REQUEST | to z %.2f / %.2f | target %d" % [run_striker_to.z, run_nonstriker_to.z, run_target])


'''
s = s[:start] + new_run + s[end:]

# ---- in play: the player queues runs, the AI runs to its plan
sub('''	# the player calls each run with the R key while the ball is live
	if player_batting and Input.is_action_just_pressed("run_between"):
		_request_run()
	# the batting AI runs to its plan, one run at a time
	if run_target > runs_done and not running and run_turn_t <= 0.0:
		_request_run()''', '''	# the player calls each run with the R key while the ball is live
	if Input.is_action_just_pressed("run_between"):
		_request_run()
	# the batters take the next run of the plan once they are ready
	if run_target > runs_done and not running and run_turn_t <= 0.0:
		_start_run_leg()''')

# ---- fielding chases use the intercept maths, and the keeper stays put
sub('''	var target := ball.predict_landing() if ball.velocity.y > 1.0 else FieldingAI.lead_point(ball.position, ball.velocity)''',
    '''	var inter: Dictionary = FieldingAI.intercept_point(Vector3.ZERO, ball.position, ball.velocity, FieldingAI.CHASE_SPEED)
	var target: Vector3 = inter["point"] if bool(inter["ok"]) else FieldingAI.lead_point(ball.position, ball.velocity)''')

# ---- collecting: no free runs, and the throw goes to the end in danger
sub('''	AudioBank.play("catch", -8.0)
	# the batting AI adds runs to the ones already taken, judged by where the
	# ball was gathered, the way a side runs on a misfield or a big hit
	if not player_batting:
		var d := ball.distance_from_origin()
		var want := 0
		if d > 46.0:
			want = 3
		elif d > 30.0:
			want = 2
		elif d > 12.0:
			want = 1
		if ball.position.z < -20.0 or d < 12.0:
			want = 0
		run_target = maxi(want, runs_done)''', '''	AudioBank.play("catch", -8.0)
	# a throw goes to the end a batter is running to; otherwise to the nearer end
	if running and run_striker_to.z < -5.0:
		target = Vector3(0.0, 0.0, -BAT_Z)
	elif running:
		target = Vector3(0.0, 0.0, BAT_Z)''')

# ---- throw landing: a direct hit, and only a short batter is out
sub('''	throw_active = false
	var hit := throw_quality > 0.5
	if hit:''', '''	throw_active = false
	var hit := rng.randf() < FieldingAI.direct_hit_chance(throw_quality, throw_dist, throw_skill)
	if hit:''')

sub('''	var short_of := man != null and man.global_position.distance_to(man_to) > 0.7
	var chance := FieldingAI.runout_chance(throw_quality, throw_dist, throw_skill)
	var runout := hit and short_of and man != null and randf() < chance''',
    '''	var short_of := man != null and man.global_position.distance_to(man_to) > 0.55
	var shortfall := 0.0
	if man != null:
		shortfall = FieldingAI.shortfall(man_to, man.global_position)
	var chance := 1.0 if (hit and short_of) else 0.0
	var runout := hit and short_of and man != null and rng.randf() < chance''')

# ---- a decided ball always reads well, in the log and on the commentary line
sub('''	var event := rules.deliver(res)''', '''	var event := rules.deliver(res)
	if String(event.get("text", "")) == "":
		match int(event.get("boundary", 0)):
			4: event["text"] = "FOUR"
			6: event["text"] = "SIX"
			_:
				var rr := int(event.get("runs", 0))
				event["text"] = "No run" if rr == 0 else ("%d run" % rr if rr == 1 else "%d runs" % rr)''')

io.open(P, 'w', encoding='utf-8').write(s)
print('p2 applied, %d -> %d lines' % (orig.count('\n'), s.count('\n')))
