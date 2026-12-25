extends SceneTree
## Unit tests for the laws: fielding restrictions, bowler limits, par scores,
## the required rate, and who wins a chase.

var fails := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS  ", what)
	else:
		fails += 1
		print("FAIL  ", what)


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7

	# ---- powerplay ----------------------------------------------------
	_check(CricketLaws.powerplay_overs(50) == 10, "an ODI has a ten over powerplay")
	_check(CricketLaws.powerplay_overs(20) == 6, "a T20 has a six over powerplay")
	_check(CricketLaws.powerplay_overs(10) == 3, "a ten over match has three")
	_check(CricketLaws.powerplay_overs(5) == 2, "a five over match has two")
	_check(CricketLaws.powerplay_overs(1) == 1, "a one over match has one")
	_check(CricketLaws.restriction_for(0, 20) == "powerplay", "over one is a powerplay over")
	_check(CricketLaws.restriction_for(10, 20) != "powerplay", "over eleven is not")
	_check(CricketLaws.restriction_for(18, 20) == "death", "the last overs are the death")
	_check(CricketLaws.restriction_for(15, 50) == "middle", "an ODI middle over allows four out")
	_check(CricketLaws.max_outside_circle("powerplay") == 2, "two out in the powerplay")
	_check(CricketLaws.max_outside_circle("middle") == 4, "four out in the middle")
	_check(CricketLaws.max_outside_circle("death") == 5, "five out at the death")

	# ---- is a field legal? -------------------------------------------
	var ring: Array = []
	for i in 9:
		ring.append(Vector2(cos(i * 0.7) * 20.0, sin(i * 0.7) * 20.0))
	_check(CricketLaws.count_outside(ring) == 0, "a ring inside the circle has nobody out")
	_check(CricketLaws.field_is_legal(ring, "powerplay"), "a ring is legal in the powerplay")
	var deep: Array = []
	for i in 9:
		deep.append(Vector2(cos(i * 0.7) * 50.0, sin(i * 0.7) * 50.0))
	_check(CricketLaws.count_outside(deep) == 9, "nine on the rope")
	_check(not CricketLaws.field_is_legal(deep, "powerplay"), "nine out is illegal in the powerplay")
	_check(not CricketLaws.field_is_legal(deep, "death"), "nine out is always illegal")

	# ---- every preset becomes legal under every restriction -----------
	for key in FieldingAI.PRESET_ORDER:
		for restr in ["powerplay", "middle", "death", "normal"]:
			var spots: Array = FieldingAI.legalise(key, restr)
			var pts: Array = []
			for s in spots:
				var p := FieldingAI.spot_pos(s)
				pts.append(Vector2(p.x, p.z))
			_check(CricketLaws.field_is_legal(pts, restr), "preset %s is legal under %s" % [key, restr])
		_check(FieldingAI.PRESETS[key]["spots"].size() == 9, "preset %s has nine fielders" % key)

	# ---- bowlers ------------------------------------------------------
	_check(CricketLaws.max_overs_per_bowler(20) == 4, "a bowler gets four overs in a T20")
	_check(CricketLaws.max_overs_per_bowler(50) == 10, "a bowler gets ten in an ODI")
	_check(CricketLaws.max_overs_per_bowler(5) == 1, "a bowler gets one in a five over match")
	var used := {"Ashwin": 4, "Bumrah": 2}
	_check(not CricketLaws.can_bowl("Ashwin", used, "Bumrah", 4), "a bowler at his limit cannot bowl")
	_check(CricketLaws.can_bowl("Bumrah", used, "Ashwin", 4), "a bowler under his limit can bowl")
	_check(not CricketLaws.can_bowl("Bumrah", used, "Bumrah", 4), "nobody bowls two overs in a row")

	# ---- par and the required rate ------------------------------------
	_check(CricketLaws.par_total(20) > 130.0 and CricketLaws.par_total(20) < 180.0, "a T20 par total is realistic")
	_check(CricketLaws.par_runs(120, 20) > CricketLaws.par_runs(6, 20), "the par score climbs through the innings")
	var chase_rate := CricketLaws.required_rate(60, 2, 60, 20, 150)
	_check(chase_rate > 8.0 and chase_rate < 10.0, "the required rate in a chase is right")
	var walked := CricketLaws.required_rate(150, 2, 60, 20, 150)
	_check(walked < 1.0, "nothing is needed once the target is passed")
	var par_rate := CricketLaws.required_rate(0, 0, 0, 20, 0)
	_check(par_rate > 6.0 and par_rate < 10.0, "batting first targets a par rate")
	var planned := CricketLaws.ai_planned_total(20, 0.7, rng)
	_check(planned > 120.0 and planned < 190.0, "the AI's planned total is sane")

	# ---- the result ---------------------------------------------------
	_check(CricketLaws.winner_after_chase("India", 150, "Australia", 151, 100, 20, 5, 10) == "Australia", "the chasing side wins if it passes the target")
	_check(CricketLaws.winner_after_chase("India", 150, "Australia", 120, 120, 20, 5, 10) == "India", "the side batting first wins if the chase falls short")
	_check(CricketLaws.winner_after_chase("India", 150, "Australia", 120, 80, 20, 5, 10) == "", "no result while the chase is alive")

	# ---- the wording of a dismissal -----------------------------------
	_check(CricketLaws.dismissal_text("bowled", "Aarav", "Bumrah", "") == "Aarav b Bumrah", "a bowled reads properly")
	_check(CricketLaws.dismissal_text("caught", "Aarav", "Bumrah", "Kohli") == "c Kohli b Bumrah", "a catch reads properly")
	_check(CricketLaws.dismissal_text("runout", "Aarav", "", "Jadeja") == "run out (Jadeja)", "a run out reads properly")

	# ---- free hits ----------------------------------------------------
	_check(CricketLaws.dismissal_allowed("caught", true) == false, "no catch on a free hit")
	_check(CricketLaws.dismissal_allowed("bowled", true) == false, "no bowled on a free hit")
	_check(CricketLaws.dismissal_allowed("runout", true) == true, "a run out stands on a free hit")
	_check(CricketLaws.dismissal_allowed("bowled", false) == true, "bowled stands off a free hit")

	if fails == 0:
		print("LAWS_TESTS_OK")
		quit(0)
	else:
		print("LAWS_TESTS_FAILED ", fails)
		quit(1)
