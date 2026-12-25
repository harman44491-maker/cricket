extends SceneTree
## Headless test of the cricket rules engine. Run:
## godot --headless --path . --script tests/rules_test.gd

var failures := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS  ", label)
	else:
		failures += 1
		print("FAIL  ", label)


func _init() -> void:
	_test_basic_innings()
	_test_extras()
	_test_wickets_and_all_out()
	_test_chase()
	_test_free_hit()
	_test_full_t20()
	_test_powerplay()
	_test_super_over()
	_test_super_over_wickets()
	print("")
	if failures == 0:
		print("RULES_TESTS_OK")
	else:
		print("RULES_TESTS_FAILED ", failures)
	quit(0 if failures == 0 else 1)


func _test_basic_innings() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 2)
	_check(r.innings.size() == 1, "innings created")
	_check(r.batting_team() == "India", "batting team set")
	var e := r.deliver({"runs": 4, "batter_runs": 4, "bowler": "Vihaan Joshi"})
	_check(r.current()["runs"] == 4, "four scored")
	_check(r.current()["balls"] == 1, "ball counted")
	_check(r.batter_stats(0)["fours"] == 1, "four recorded on batter")
	e = r.deliver({"runs": 1, "batter_runs": 1, "bowler": "Vihaan Joshi"})
	_check(r.striker_index == 1, "odd run rotates strike")
	_check(r.overs_text() == "0.2", "overs text")


func _test_extras() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 2)
	r.deliver({"extra": "wide", "bowler": "Manav Gupta"})
	_check(r.current()["runs"] == 1, "wide gives one run")
	_check(r.current()["balls"] == 0, "wide does not count as a ball")
	r.deliver({"extra": "noball", "runs": 1, "batter_runs": 1, "bowler": "Manav Gupta"})
	_check(r.current()["runs"] == 3, "no ball with run")
	_check(r.current()["free_hit"] == true, "free hit after no ball")
	_check(r.current()["balls"] == 0, "no ball does not count")
	r.deliver({"runs": 2, "extra": "bye", "bowler": "Manav Gupta"})
	_check(r.current()["extras"]["bye"] == 2, "byes recorded")
	_check(r.current()["balls"] == 1, "bye counts as a ball")
	r.deliver({"runs": 1, "extra": "legbye", "bowler": "Manav Gupta"})
	_check(r.current()["extras"]["legbye"] == 1, "leg byes recorded")


func _test_wickets_and_all_out() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 10)
	for i in 10:
		r.deliver({"wicket": true, "wicket_type": "bowled", "bowler": "Dylan Priest"})
	_check(r.innings[0]["wickets"] == 10, "ten wickets")
	_check(r.innings[0].get("ended", false), "innings ended on all out")
	_check(r.innings_index == 1, "second innings started")
	_check(r.batting_team() == "Australia", "second innings teams swapped")


func _test_chase() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 1, 0)
	# first innings 6 runs
	r.deliver({"runs": 6, "batter_runs": 6, "bowler": "X"})
	r.deliver({"wicket": true, "wicket_type": "bowled", "bowler": "X"})
	# remaining balls
	for i in 4:
		r.deliver({"runs": 0, "bowler": "X"})
	_check(r.innings_index == 1, "second innings after overs done")
	_check(r.target == 7, "target is runs plus one")
	var r2 := MatchRules.new()
	r2.setup("India", "Australia", 1, 0)
	r2.deliver({"runs": 3, "batter_runs": 3, "bowler": "X"})
	r2.deliver({"wicket": true, "wicket_type": "bowled", "bowler": "X"})
	for i in 4:
		r2.deliver({"runs": 0, "bowler": "X"})
	r2.deliver({"runs": 4, "batter_runs": 4, "bowler": "Y"})
	_check(r2.match_over, "chase ends match")


func _test_free_hit() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 5)
	r.deliver({"extra": "noball", "bowler": "X"})
	var e := r.deliver({"wicket": true, "wicket_type": "caught", "bowler": "X", "fielder": "F"})
	_check(r.current()["wickets"] == 0, "no wicket on free hit")
	_check(e.get("text", "").contains("Free hit"), "free hit message")


func _test_full_t20() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 20)
	var guard := 0
	while not r.match_over and guard < 400:
		guard += 1
		if r.current()["balls"] >= 120:
			break
		r.deliver({"runs": guard % 4, "batter_runs": guard % 4, "bowler": "Bowler" + str(guard % 5)})
	# A tie adds super over innings, so two or more is correct.
	_check(r.innings.size() >= 2, "two or more innings played")
	_check(r.match_over, "match completed")
	_check(r.result_text != "", "result text set: " + r.result_text)
	_check(r.innings[0]["balls"] == 120, "first innings had 120 legal balls")


func _test_super_over() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 1, 0)
	# India 6 runs off 6 balls
	for i in 3:
		r.deliver({"runs": 2, "batter_runs": 2, "bowler": "X"})
	for i in 3:
		r.deliver({"runs": 0, "bowler": "X"})
	_check(r.innings_index == 1, "super over prep: second innings")
	_check(r.target == 7, "super over prep: target 7")
	# Australia level the score
	for i in 3:
		r.deliver({"runs": 2, "batter_runs": 2, "bowler": "Y"})
	for i in 3:
		r.deliver({"runs": 0, "bowler": "Y"})
	_check(r.super_over, "tie starts a super over")
	_check(not r.match_over, "match not over after a tie")
	_check(bool(r.current()["super"]), "current innings is a super over")
	_check(r.batting_team() == "Australia", "team batting second bats first in super over")
	_check(r.overs_limit() == 1, "super over is one over")
	_check(r.wicket_limit() == 2, "super over has two wickets")
	# Australia make 6 in the super over
	for i in 3:
		r.deliver({"runs": 2, "batter_runs": 2, "bowler": "X"})
	for i in 3:
		r.deliver({"runs": 0, "bowler": "X"})
	_check(not r.match_over, "second super over innings still to play")
	_check(r.target == 7, "super over target is 7")
	r.deliver({"runs": 4, "batter_runs": 4, "bowler": "Y"})
	r.deliver({"runs": 4, "batter_runs": 4, "bowler": "Y"})
	_check(r.match_over, "super over chase ends the match")
	_check(r.result_text.contains("India won the Super Over"), "super over result: " + r.result_text)


func _test_super_over_wickets() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 1, 0)
	for i in 3:
		r.deliver({"runs": 2, "batter_runs": 2, "bowler": "X"})
	for i in 3:
		r.deliver({"runs": 0, "bowler": "X"})
	for i in 3:
		r.deliver({"runs": 2, "batter_runs": 2, "bowler": "Y"})
	for i in 3:
		r.deliver({"runs": 0, "bowler": "Y"})
	_check(r.super_over, "super over started for wickets test")
	r.deliver({"wicket": true, "wicket_type": "bowled", "bowler": "X"})
	r.deliver({"wicket": true, "wicket_type": "bowled", "bowler": "X"})
	var s: Dictionary = r.innings[2]
	_check(int(s["wickets"]) == 2, "two wickets in super over")
	_check(bool(s.get("ended", false)), "super over innings ends on two wickets")
	_check(r.innings.size() == 4, "second super over innings created")


func _test_powerplay() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 20)
	_check(r.is_powerplay(), "powerplay at start")
	for i in 36:
		r.deliver({"runs": 1, "batter_runs": 1, "bowler": "X"})
	_check(not r.is_powerplay(), "powerplay ends after 6 overs")
