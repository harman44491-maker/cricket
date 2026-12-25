#!/usr/bin/env python3
"""Patch 3: time-based value of a run, real field sets with powerplay rules,
keeper up or back, and bowler limits that follow the laws."""
import io

P = '/home/user/cricket/scripts/batting_physics.gd'
s = io.open(P, encoding='utf-8').read()
a = '''static func runs_worth(rest_dist: float, gather_t: float, control: float) -> int:
	var n := 0
	if rest_dist > 14.0:
		n = 1
	if rest_dist > 31.0:
		n = 2
	if rest_dist > 45.0 and gather_t > 4.2:
		n = 3
	if n == 0 and gather_t > 2.6:
		n = 1
	if control < 0.25 and n > 0:
		n -= 1
	return maxi(n, 0)'''
b = '''static func runs_worth(rest_dist: float, gather_t: float, control: float) -> int:
	# a batter needs about 2.7 s for a sharp single and 5.4 s for two, so what
	# matters is how long the field takes to get the ball back, not how far it went
	var n := 0
	if gather_t > 2.7:
		n = 1
	if gather_t > 5.4:
		n = 2
	if gather_t > 8.4 and rest_dist > 42.0:
		n = 3
	# a ball that dies at the batter's feet is never a run
	if rest_dist < 6.0:
		n = 0
	# a mistimed stroke is a risky single, not a certain one
	if control < 0.25 and n > 0:
		n -= 1
	return clampi(n, 0, 3)'''
assert a in s
s = s.replace(a, b, 1)
io.open(P, 'w', encoding='utf-8').write(s)

P = '/home/user/cricket/scripts/match_manager.gd'
s = io.open(P, encoding='utf-8').read()
orig = s


def sub(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND:\n' + old[:400]
    s = s.replace(old, new, count)


# ---------------------------------------------------------------- state
sub('''## a swing has been played and the ball has not reached the bat yet
var contact_pending := false''', '''## a swing has been played and the ball has not reached the bat yet
var contact_pending := false
## the field: which preset is set, and the restriction it must obey
var field_key := "balanced"
var restriction := "powerplay"
var keeper_up := false
var bowler_overs: Dictionary = {}
var last_over_bowler := ""
var last_over: Dictionary = {}
var overs_limit := 10
var mode_name := "Quick Match"''')

# ---------------------------------------------------------------- field sets
sub('''func _set_field_positions() -> void:
	var i := 0
	for f in field_actors:
		var home: Vector3 = f.get_meta("home", Vector3.ZERO)
		f.global_position = home
		f.rotation.y = 0.0
		f.play("idle", 0.2)
		i += 1''',
    '''## Sets the field for the over about to be bowled: the bowling side's choice,
## made legal for the fielding restriction in force (powerplay, middle, death).
func _set_field_positions() -> void:
	if field_actors.is_empty():
		return
	var spinner := _current_bowler_is_spin()
	var over_index: int = int(rules.current()["balls"]) / 6
	restriction = CricketLaws.restriction_for(over_index, overs_limit, mode_name)
	# how hard the batting side is coming on: 0 calm, 1 desperate
	var pressure := 0.3
	var c: Dictionary = rules.current()
	var rr := 0.0
	if int(c["balls"]) > 0:
		rr = float(c["runs"]) * 6.0 / float(c["balls"])
	var need := crrate()
	if need > 0.0:
		pressure = clampf(need / 12.0, 0.0, 1.0)
	else:
		pressure = clampf(rr / 14.0, 0.0, 1.0)
	field_key = FieldingAI.suggest(spinner, restriction, pressure)
	var spots: Array = FieldingAI.legalise(field_key, restriction)
	for i in field_actors.size():
		var f: PlayerActor = field_actors[i]
		var spot: Dictionary = spots[i % spots.size()]
		var pos := FieldingAI.spot_pos(spot)
		f.global_position = pos
		f.rotation.y = PI
		f.set_meta("home", pos)
		f.set_meta("spot_name", String(spot["name"]))
		f.play("idle", 0.15)
	set_keeper()
	if debug_match:
		print("FIELD %s (%s) %s | %d outside the circle" % [field_key, restriction, FieldingAI.PRESETS[field_key]["label"], FieldingAI.outside_circle(field_key)])


## The keeper stands up to the spinners and back to the quick bowlers, as a real
## keeper does, so the field and the chances look right.
func set_keeper() -> void:
	if keeper_actor == null:
		return
	keeper_up = _current_bowler_is_spin()
	var z := FieldingAI.KEEPER_UP_Z if keeper_up else FieldingAI.KEEPER_BACK_Z
	keeper_actor.global_position = Vector3(0.1, 0.0, z)
	keeper_actor.rotation.y = 0.0
	keeper_actor.play("keeper_crouch", 0.15)


func _current_bowler_is_spin() -> bool:
	var squad: Array = GameData.playing_eleven(rules.bowling_team())
	var idx := _current_bowler_index()
	if idx >= 0 and idx < squad.size():
		return String(squad[idx]["role"]) == "spin"
	return false


## Runs per over the chasing side still needs (0 when not chasing).
func crrate() -> float:
	if rules == null:
		return 0.0
	if rules.target <= 0:
		return 0.0
	var c: Dictionary = rules.current()
	return CricketLaws.required_rate(int(c["runs"]), int(c["wickets"]), int(c["balls"]), overs_limit, rules.target)''')

# ---------------------------------------------------------------- bowler choice
sub('''func _choose_bowler_index(squad: Array) -> int:
	var candidates: Array = []
	for i in squad.size():
		if float(squad[i]["bowl"]) >= 55.0:
			candidates.append(i)
	if candidates.is_empty():
		candidates = [7, 8, 9, 10]
	var last: String = hud.bowler_label.text if hud else ""
	var pick: int = int(candidates[randi() % candidates.size()])
	# avoid the same bowler in consecutive overs
	if rules.current()["balls"] > 0 and rules.current()["balls"] % 6 == 0 and last != "":
		for i in candidates:
			if squad[i]["name"] != last:
				pick = int(i)
				break
	return pick''',
    '''## Picks the next bowler under the laws: nobody bowls two overs in a row and
## nobody bowls more than a fifth of the innings.
func _choose_bowler_index(squad: Array) -> int:
	var limit := CricketLaws.max_overs_per_bowler(overs_limit)
	var candidates: Array = []
	for i in squad.size():
		if i == _keeper_index(squad):
			continue
		if float(squad[i]["bowl"]) < 45.0:
			continue
		if CricketLaws.can_bowl(String(squad[i]["name"]), bowler_overs, last_over_bowler, limit):
			candidates.append(i)
	if candidates.is_empty():
		# every bowler is at his limit: the laws would not allow it, so relax
		for i in squad.size():
			if i != _keeper_index(squad) and float(squad[i]["bowl"]) >= 40.0:
				candidates.append(i)
	if candidates.is_empty():
		candidates = [7, 8, 9, 10]
	# a bowler in form (skill) is more likely to get the next over
	var pick: int = int(candidates[randi() % candidates.size()])
	var best := float(squad[pick]["bowl"])
	for i in candidates:
		if float(squad[i]["bowl"]) > best + 12.0 and rng.randf() < 0.5:
			pick = int(i)
			best = float(squad[i]["bowl"])
	return pick


func _keeper_index(squad: Array) -> int:
	for i in squad.size():
		if String(squad[i]["role"]) == "keeper":
			return i
	return -1''')

# ---------------------------------------------------------------- track overs bowled
sub('''func _finish_ball(res: Dictionary, batter_idx: int = -1) -> void:
	if state == St.DEAD:
		return
	if dead_ball:
		return
	dead_ball = true''',
    '''func _finish_ball(res: Dictionary, batter_idx: int = -1) -> void:
	if state == St.DEAD:
		return
	if dead_ball:
		return
	dead_ball = true
	# remember the over just bowled, so the next one cannot be the same bowler
	var _was_over := bool(last_over.get("over_done", false))
	last_over = rules.last_event if rules.last_event is Dictionary else {}''')

io.open(P, 'w', encoding='utf-8').write(s)
print('p3 applied, %d -> %d lines' % (orig.count('\n'), s.count('\n')))
