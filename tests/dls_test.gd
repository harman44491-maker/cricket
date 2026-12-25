extends SceneTree
## Headless test of the DLS (rain rule) helper and its use in the match rules.
## Run: godot --headless --path . --script tests/dls_test.gd

var failures := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS  ", label)
	else:
		failures += 1
		print("FAIL  ", label)


func _init() -> void:
	_test_table()
	_test_icc_example()
	_test_rules_reduction()
	_test_mid_cut()
	print("")
	if failures == 0:
		print("DLS_TESTS_OK")
	else:
		print("DLS_TESTS_FAILED ", failures)
	quit(0 if failures == 0 else 1)


func _test_table() -> void:
	_check(is_equal_approx(DLS.percent(0, 0), 0.0), "no balls left, no wickets = 0")
	_check(is_equal_approx(DLS.percent(300, 0), 100.0), "50 overs left, no wickets = 100")
	_check(is_equal_approx(DLS.percent(120, 0), 56.6), "20 overs left, no wickets = 56.6")
	_check(is_equal_approx(DLS.percent(228, 1), 82.0), "38 overs left, 1 wicket = 82.0")
	_check(is_equal_approx(DLS.percent(168, 1), 68.8), "28 overs left, 1 wicket = 68.8")
	_check(is_equal_approx(DLS.percent(294, 0), 99.1), "49 overs left, no wickets = 99.1")
	_check(is_equal_approx(DLS.percent(297, 0), 99.55), "half an over is interpolated")
	_check(is_equal_approx(DLS.scaled(300, 0, 300), 100.0), "full 50 overs = 100")
	_check(is_equal_approx(DLS.scaled(120, 0, 120), 100.0), "full 20 overs = 100")


func _test_icc_example() -> void:
	# ICC worked example: 250 in 50 overs. The chase stops at 40/1 with 38 overs
	# left (82.0) and restarts with 28 overs left (68.8). R2 = 100 - 13.2 = 86.8.
	var r2 := 100.0 - (82.0 - 68.8)
	_check(DLS.par_score(250, 100.0, r2) == 217, "ICC example par score 217")
	_check(DLS.revised_target(250, 100.0, r2) == 218, "ICC example target 218")
	# No lost resources means the plain target.
	_check(DLS.revised_target(250, 100.0, 100.0) == 251, "no interruption keeps 251")


func _test_rules_reduction() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 20, 0)
	_check(r.apply_dls_chase_overs(12) == "", "no rain cut before the first innings")
	# India make 150 in 20 overs.
	for i in 25:
		r.deliver({"runs": 6, "batter_runs": 6, "bowler": "X"})
	for i in 95:
		r.deliver({"runs": 0, "bowler": "X"})
	_check(int(r.innings[0]["runs"]) == 150, "first innings 150")
	_check(r.innings_index == 1, "chase started")
	# Rain: the chase is cut from 20 overs to 12 overs.
	var msg := r.apply_dls_chase_overs(12)
	_check(msg != "", "rain cut accepted: " + msg)
	_check(int(r.current()["overs_limit"]) == 12, "chase now has 12 overs")
	_check(r.dls_active, "DLS is active")
	# R2 = 37.6 / 56.6 * 100 = 66.4 %, so par is 99 and the target is 100.
	_check(r.target == 100, "DLS target is 100, got " + str(r.target))
	_check(r.dls_par_now() == 99, "DLS par at the start is 99, got " + str(r.dls_par_now()))
	_check(r.target_text().contains("100"), "target text shows the DLS target")
	# Australia chase it down.
	for i in 17:
		r.deliver({"runs": 6, "batter_runs": 6, "bowler": "Y"})
	_check(r.match_over, "chase ends the match")
	_check(r.result_text.contains("Australia won"), "result after DLS chase: " + r.result_text)
	# A full-length innings is not changed.
	var r2 := MatchRules.new()
	r2.setup("India", "Australia", 20, 0)
	for i in 25:
		r2.deliver({"runs": 6, "batter_runs": 6, "bowler": "X"})
	for i in 95:
		r2.deliver({"runs": 0, "bowler": "X"})
	_check(r2.apply_dls_chase_overs(20) == "", "cut to the same length is refused")


func _test_mid_cut() -> void:
	var r := MatchRules.new()
	r.setup("India", "Australia", 20, 0)
	# India make 150 in 20 overs, so r1 = 100.
	for i in 25:
		r.deliver({"runs": 6, "batter_runs": 6, "bowler": "X"})
	for i in 95:
		r.deliver({"runs": 0, "bowler": "X"})
	_check(r.apply_dls_cut_overs(12) == "", "mid cut refused before a ball of the chase")
	# Australia 40/1 after 11 balls, then rain stops play.
	for i in 5:
		r.deliver({"runs": 6, "batter_runs": 6, "bowler": "Y"})
	for i in 4:
		r.deliver({"runs": 1, "batter_runs": 1, "bowler": "Y"})
	r.deliver({"runs": 6, "batter_runs": 6, "bowler": "Y"})
	r.deliver({"runs": 0, "bowler": "Y", "wicket": true, "wicket_type": "bowled"})
	_check(int(r.current()["balls"]) == 11, "chase has 11 balls bowled, got " + str(r.current()["balls"]))
	_check(int(r.current()["wickets"]) == 1, "chase has 1 wicket down")
	_check(r.apply_dls_cut_overs(20) == "", "mid cut to the same length is refused")
	_check(r.apply_dls_cut_overs(1) == "", "mid cut below the overs bowled is refused")
	# Used = (56.6 - 51.1) / 56.6 = 9.8 %. 61 balls left with 1 wicket = 32.0.
	# R2 = 9.8 + 32.0 / 56.6 * 100 = 66.4 %, so par is 99 and the target is 100.
	var msg := r.apply_dls_cut_overs(12)
	_check(msg != "", "mid rain cut accepted: " + msg)
	_check(int(r.current()["overs_limit"]) == 12, "chase now has 12 overs")
	_check(r.target == 100, "mid cut target is 100, got " + str(r.target))
	_check(r.dls_par_now() == 99, "mid cut par is 99, got " + str(r.dls_par_now()))
	_check(r.dls_active, "DLS stays active after the mid cut")
	# The chase now ends after 12 overs, not 20.
	for i in 120:
		if r.match_over:
			break
		r.deliver({"runs": 0, "bowler": "Y"})
	_check(r.match_over, "match ends on the cut overs")
	_check(r.result_text.contains("(DLS)"), "mid cut result mentions DLS: " + r.result_text)
	_check(r.result_text.contains("India won"), "the side batting first wins: " + r.result_text)
	# A second cut in the same match is allowed but must use the shorter innings.
	var r3 := MatchRules.new()
	r3.setup("India", "Australia", 20, 0)
	for i in 25:
		r3.deliver({"runs": 6, "batter_runs": 6, "bowler": "X"})
	for i in 95:
		r3.deliver({"runs": 0, "bowler": "X"})
	for i in 12:
		r3.deliver({"runs": 0, "bowler": "Y"})
	r3.apply_dls_cut_overs(12)
	for i in 12:
		r3.deliver({"runs": 0, "bowler": "Y"})
	_check(r3.apply_dls_cut_overs(8) != "", "a second, shorter cut is accepted")
	_check(int(r3.current()["overs_limit"]) == 8, "chase now has 8 overs")
	_check(r3.target < 150, "the DLS target is below the plain 151, got " + str(r3.target))
