extends SceneTree
## Headless check of the fielder chase and throw maths.

var fails := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS  ", what)
	else:
		fails += 1
		print("FAIL  ", what)


func _init() -> void:
	var positions := [Vector3(20, 0, 0), Vector3(40, 0, 0), Vector3(5, 0, 3)]
	var ball := Vector3(0, 0, 0)
	var order := FieldingAI.nearest_indices(positions, ball, 2)
	_check(order.size() == 2, "two chasers are picked")
	_check(int(order[0]) == 2, "closest fielder runs first")
	_check(int(order[1]) == 0, "second closest fielder is cover")

	var lead := FieldingAI.lead_point(Vector3(10, 1, 0), Vector3(6, 0, 0), 0.5)
	_check(lead.x > 10.0 and is_equal_approx(lead.x, 13.0), "lead point is ahead of the ball")
	_check(is_zero_approx(lead.y), "lead point is on the ground")

	var backup := FieldingAI.backup_point(Vector3(20, 0, 0), Vector3(0, 0, 10))
	_check(backup.x > 0.0 and backup.x < 20.0 and backup.z > 0.0 and backup.z < 10.0, "backup fielder stands between ball and stumps")

	var ends := [Vector3(0, 0, 9.5), Vector3(0, 0, -9.5)]
	var near := FieldingAI.throw_target(Vector3(6, 0, 20), ends)
	_check(is_equal_approx(near.z, 9.5), "throw goes to the near stumps")
	var far := FieldingAI.throw_target(Vector3(6, 0, -20), ends)
	_check(is_equal_approx(far.z, -9.5), "throw goes to the far stumps when that end is nearer")

	var close_q := FieldingAI.throw_quality(Vector3(0, 0, 8.0), Vector3(0, 0, 9.5), 0.8)
	var far_q := FieldingAI.throw_quality(Vector3(0, 0, 60.0), Vector3(0, 0, 9.5), 0.8)
	_check(close_q > far_q, "a short throw is more accurate than a long one")
	_check(close_q <= 1.0 and far_q >= 0.0, "throw quality stays between 0 and 1")
	var weak_q := FieldingAI.throw_quality(Vector3(0, 0, 40.0), Vector3(0, 0, 9.5), 0.3)
	var strong_q := FieldingAI.throw_quality(Vector3(0, 0, 40.0), Vector3(0, 0, 9.5), 0.9)
	_check(strong_q > weak_q, "a strong arm throws better")

	_check(FieldingAI.overthrow_extra(0.9) == 0, "a good throw costs no extra run")
	_check(FieldingAI.overthrow_extra(0.2) == 1, "a bad throw costs one extra run")

	_check(FieldingAI.fielder_skill(0.0) > 0.5, "a weak bowler can still throw")
	_check(FieldingAI.fielder_skill(100.0) > FieldingAI.fielder_skill(0.0), "a better arm throws better")
	_check(FieldingAI.fielder_skill(100.0) <= 1.0, "fielder skill stays at or below 1")

	_check(FieldingAI.catch_reach(0.2) < FieldingAI.catch_reach(0.9), "a better fielder reaches further")
	_check(FieldingAI.catch_in_reach(1.0, 1.2, 0.8), "a ball at chest height in front is catchable")
	_check(not FieldingAI.catch_in_reach(3.0, 1.2, 0.8), "a ball three metres away is out of reach")
	_check(not FieldingAI.catch_in_reach(1.2, 3.4, 0.8), "a ball over the head is out of reach")
	_check(FieldingAI.catch_drop_chance(0.2, 10.0, 0.9) < 0.1, "an easy catch is nearly always held")
	_check(FieldingAI.catch_drop_chance(1.5, 34.0, 0.4) > FieldingAI.catch_drop_chance(0.2, 12.0, 0.9), "a hard fast chance is dropped more often")
	_check(FieldingAI.catch_drop_chance(1.5, 34.0, 0.4) <= 0.4, "drop chance stays capped")

	_check(FieldingAI.runout_chance(0.4, 30.0, 0.7) == 0.0, "a throw wide of the stumps cannot run a batter out")
	_check(FieldingAI.runout_chance(0.9, 30.0, 0.7) > 0.0, "a throw on the stumps can run a batter out")
	_check(FieldingAI.runout_chance(0.9, 15.0, 0.7) > FieldingAI.runout_chance(0.9, 45.0, 0.7), "a long throw is a harder run-out than a close one")
	_check(FieldingAI.runout_chance(1.0, 80.0, 1.0) <= 0.45, "run-out chance stays capped")

	var short_t := FieldingAI.throw_duration(5.0)
	var long_t := FieldingAI.throw_duration(50.0)
	_check(long_t > short_t, "a long throw takes more time")
	_check(short_t >= 0.25 and long_t <= 1.2, "throw time stays in range")

	var start := Vector3(10, 1.5, 20)
	var end := Vector3(0, 0.5, 9.5)
	var p0 := FieldingAI.throw_flight_pos(start, end, 0.0)
	var p1 := FieldingAI.throw_flight_pos(start, end, 1.0)
	var mid := FieldingAI.throw_flight_pos(start, end, 0.5)
	_check(p0.is_equal_approx(start), "throw starts at the hand")
	_check(p1.is_equal_approx(end), "throw ends at the stumps")
	_check(mid.y > start.y and mid.y > end.y, "throw ball is in the air in the middle")
	_check(mid.distance_to(start) > 1.0 and mid.distance_to(end) > 1.0, "throw ball is between hand and stumps")

	if fails == 0:
		print("FIELDING_TESTS_OK")
		quit(0)
	else:
		print("FIELDING_TESTS_FAILED ", fails)
		quit(1)
