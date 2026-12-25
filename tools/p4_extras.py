#!/usr/bin/env python3
"""Patch 4: real wides, no balls, free hits, byes and leg byes."""
import io

P = '/home/user/cricket/scripts/match_manager.gd'
s = io.open(P, encoding='utf-8').read()
orig = s


def sub(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND:\n' + old[:400]
    s = s.replace(old, new, count)


# ---- state
sub('''## the bowler overstepped: no ball, free hit next
var overstep := false''', '''## the bowler overstepped: no ball, free hit next
var overstep := false
var no_ball := false''')

sub('''	pitch_point = Vector3.ZERO
	overstep = false''', '''	pitch_point = Vector3.ZERO
	overstep = false
	no_ball = false''')

# ---- the bowler's line is a real line, in metres, not a hair off the stumps
sub('''	var z_b := 10.06 - clampf(length, 0.6, 10.6)
	var x_b := clampf(line, -1.3, 1.3) * 0.40''',
    '''	var z_b := 10.06 - clampf(length, 0.6, 10.6)
	# a line of -1 is a metre down the leg side, +1 a metre outside off
	var x_b := clampf(line, -1.4, 1.4) * 0.62''')

# ---- the overstep is decided at the crease
sub('''	ball.launch(rel, vel, true)
	ball.rotation = Vector3.ZERO
	if pending_extra == "wide":
		ball.position.x += 0.55 * signf(line if line != 0.0 else 1.0)''',
    '''	ball.launch(rel, vel, true)
	ball.rotation = Vector3.ZERO
	no_ball = overstep or pending_extra == "noball"
	if no_ball:
		pending_extra = ""
	if pending_extra == "wide":
		ball.position.x += 0.55 * signf(line if line != 0.0 else 1.0)''')

# ---- the laws on a no ball and a free hit
sub('''	var event := rules.deliver(res)''',
    '''	# on a no ball, and on the free hit that follows it, only a run out stands
	var free_hit_now := bool(rules.current()["free_hit"])
	if bool(res.get("wicket", false)) and String(res.get("wicket_type", "")) != "runout":
		if no_ball or free_hit_now:
			if debug_match:
				print("NOT OUT: %s not allowed on a %s" % [res.get("wicket_type", ""), "no ball" if no_ball else "free hit"])
			res["wicket"] = false
			res.erase("wicket_type")
			res["wicket_denied"] = true
	if no_ball and String(res.get("extra", "")) == "":
		res["extra"] = "noball"
		res["runs"] = int(res.get("runs", 0))
	var event := rules.deliver(res)''')

# ---- byes and leg byes when the ball beats everyone
sub('''	# the keeper can only miss the ball if it was very wide or very high
	var byes := 0
	if absf(ball.at_bat_x) > 0.85 or ball.at_bat_y > 1.9:
		byes = 1 + (1 if rng.randf() < 0.25 else 0)''',
    '''	# the keeper can miss a ball that is very wide or very high
	var byes := 0
	if absf(ball.at_bat_x) > 0.52 or ball.at_bat_y > 1.5:
		if rng.randf() < 0.22:
			byes = 1 + (1 if rng.randf() < 0.2 else 0)''')

sub('''	_keeper_takes()


## A wide or a no ball, decided by the ball itself rather than a dice roll.''',
    '''	if pad:
		# the ball rolled off the pads: leg byes
		if rng.randf() < 0.28:
			hud.show_message("LEG BYES", Color(0.85, 0.9, 1.0), 1.3)
			ball.stop()
			resolved = true
			_finish_ball({"extra": "legbye", "runs": 1, "bowler": _bowler_name()})
			return
	_keeper_takes()


## A wide or a no ball, decided by the ball itself rather than a dice roll.''')

io.open(P, 'w', encoding='utf-8').write(s)
print('p4 applied, %d -> %d lines' % (orig.count('\n'), s.count('\n')))
