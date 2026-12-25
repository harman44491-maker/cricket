#!/usr/bin/env python3
"""Patch 3b: one actor per player on the fielding side, so the bowler can
change every over and the field can be reset around him."""
import io

P = '/home/user/cricket/scripts/match_manager.gd'
s = io.open(P, encoding='utf-8').read()
orig = s


def sub(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND:\n' + old[:400]
    s = s.replace(old, new, count)


# ---- remove the last_over bookkeeping from p3 and track the over instead
sub('''	# remember the over just bowled, so the next one cannot be the same bowler
	var _was_over := bool(last_over.get("over_done", false))
	last_over = rules.last_event if rules.last_event is Dictionary else {}
''', '')

sub('''	var event := rules.deliver(res)
	if String(event.get("text", "")) == "":''', '''	var event := rules.deliver(res)
	# the over is over: note who bowled it, so he cannot bowl the next one
	if bool(event.get("over_done", false)):
		var bn := _bowler_name()
		bowler_overs[bn] = int(bowler_overs.get(bn, 0)) + 1
		last_over_bowler = bn
	if String(event.get("text", "")) == "":''')

# ---- state
sub('''var bowler_overs: Dictionary = {}
var last_over_bowler := ""''', '''var bowler_overs: Dictionary = {}
var last_over_bowler := ""
## the bowler of the over being bowled, and the keeper of the fielding side
var over_bowler_idx := -1
var keeper_idx := -1''')

# ---- one actor per player on the fielding side
start = s.index('func _build_bowling_side(team: String, squad: Array) -> void:')
end = s.index('func _choose_bowler_index(squad: Array) -> int:')
new_build = '''func _build_bowling_side(team: String, squad: Array) -> void:
	keeper_idx = _keeper_index(squad)
	if keeper_idx == -1:
		keeper_idx = 6
	bowl_actors.clear()
	# every one of the eleven is on the field, so the bowler can change over
	for i in squad.size():
		var kind := "fielder"
		if i == keeper_idx:
			kind = "keeper"
		var a := _make_actor(kind, team, squad[i], i)
		a.set_meta("fname", String(squad[i]["name"]))
		a.set_meta("idx", i)
		bowl_actors[i] = a
	keeper_actor = bowl_actors[keeper_idx]
	keeper_actor.global_position = KEEPER_SPOT
	keeper_actor.rotation.y = 0.0
	keeper_actor.play("keeper_crouch", 0.2)
	_set_over_bowler(_choose_bowler_index(squad))
	_set_field_positions()


## Makes player `idx` the bowler for this over: he walks to his mark and the
## other nine take the field.
func _set_over_bowler(idx: int) -> void:
	over_bowler_idx = idx
	bowler_actor = bowl_actors.get(idx)
	field_actors.clear()
	for k in bowl_actors.keys():
		if int(k) == idx or int(k) == keeper_idx:
			continue
		field_actors.append(bowl_actors[k])
	if bowler_actor:
		bowler_actor.global_position = BOWLER_START
		bowler_actor.rotation.y = PI
		bowler_actor.play("idle", 0.2)
	set_keeper()
	# a change of bowler reshapes the field
	var over_index: int = 0
	if rules:
		over_index = int(rules.current()["balls"]) / 6
	restriction = CricketLaws.restriction_for(over_index, overs_limit, mode_name)


'''
s = s[:start] + new_build + s[end:]

# ---- the current bowler comes from the over, not from the last ball
sub('''func _current_bowler_index() -> int:
	var last: String = rules.bowler_name
	if last != "":
		var squad: Array = GameData.playing_eleven(rules.bowling_team())
		for i in squad.size():
			if squad[i]["name"] == last:
				return i
	return _choose_bowler_index(GameData.playing_eleven(rules.bowling_team()))''',
    '''func _current_bowler_index() -> int:
	if over_bowler_idx >= 0:
		return over_bowler_idx
	return _choose_bowler_index(GameData.playing_eleven(rules.bowling_team()))''')

# ---- a new over: a new bowler, and the field reset for him
sub('''	_place_batsmen(false)
	_place_keeper()
	_set_field_positions()
	ball.reset_ball(BOWLER_CREASE)''',
    '''	_place_batsmen(false)
	# a new over means a new bowler under the laws
	var squad_bowl: Array = GameData.playing_eleven(rules.bowling_team())
	var balls_now := int(rules.current()["balls"])
	if over_bowler_idx < 0 or (balls_now % 6 == 0 and balls_now > 0):
		var want := _choose_bowler_index(squad_bowl)
		if want != over_bowler_idx:
			_set_over_bowler(want)
	_set_field_positions()
	_place_keeper()
	ball.reset_ball(BOWLER_CREASE)''')

io.open(P, 'w', encoding='utf-8').write(s)
print('p3b applied, %d -> %d lines' % (orig.count('\n'), s.count('\n')))
