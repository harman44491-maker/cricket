extends SceneTree
## Unit tests for the batting model: timing, shot choice, edges, stumps maths.

var fails := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS  ", what)
	else:
		fails += 1
		print("FAIL  ", what)


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345

	# ---- timing -------------------------------------------------------
	_check(BattingPhysics.timing_quality(0.0, "drive") > 0.95, "perfect timing is near perfect")
	_check(BattingPhysics.timing_quality(0.12, "drive") < BattingPhysics.timing_quality(0.04, "drive"), "worse timing scores lower")
	_check(BattingPhysics.timing_quality(-0.20, "drive") > 0.0, "an early swing still makes contact")
	_check(BattingPhysics.timing_quality(0.40, "drive") == 0.0, "a swing long after the ball is a miss")
	_check(BattingPhysics.timing_quality(-0.10, "defend") > BattingPhysics.timing_quality(-0.10, "drive"), "a block forgives more")
	_check(BattingPhysics.timing_quality(0.05, "drive", 0.95) > BattingPhysics.timing_quality(0.05, "drive", 0.2), "a better batter times it better")

	# ---- suitability --------------------------------------------------
	_check(BattingPhysics.suitability("drive", 2.0, 0.0) > BattingPhysics.suitability("drive", 8.5, 0.0), "drive suits a full ball")
	_check(BattingPhysics.suitability("cut", 8.0, 0.4) > BattingPhysics.suitability("cut", 1.5, 0.0), "cut suits a short wide ball")
	_check(BattingPhysics.suitability("pull", 7.5, -0.2) > BattingPhysics.suitability("pull", 1.5, -0.2), "pull suits a short ball")
	_check(BattingPhysics.suitability("sweep", 3.0, 0.0, "spin") > BattingPhysics.suitability("sweep", 3.0, 0.0, "pace"), "sweep is a spinner's shot")
	_check(BattingPhysics.suitability("defend", 5.0, 0.0) > 0.5, "a block suits any good ball")

	# ---- edges --------------------------------------------------------
	var edge_solid := BattingPhysics.edge_chance("defend", 0.95, 1.0, 0.0)
	var edge_thin := BattingPhysics.edge_chance("drive", 0.3, 0.4, 0.35)
	_check(edge_solid < 0.03, "a solid block is nearly edge free")
	_check(edge_thin > edge_solid, "a half shot outside off edges more")
	_check(BattingPhysics.edge_chance("cut", 0.05, 0.2, 0.5) <= 0.7, "edge chance stays sane")

	# ---- strokes ------------------------------------------------------
	var v_ball := Vector3(0, -6.0, 24.0)
	var good: Dictionary = BattingPhysics.stroke("drive", 0.95, 0.0, 0.0, 0.95, v_ball, 0.8, rng)
	var poor: Dictionary = BattingPhysics.stroke("drive", 0.25, 0.0, 0.0, 0.5, v_ball, 0.8, rng)
	_check(float(good["speed"]) > float(poor["speed"]), "a middled drive is hit harder")
	_check(float(good["elev"]) < float(poor["elev"]), "a middled drive stays down")
	_check(float(good["vel"].z) < 0.0, "a drive goes down the ground, away from the batter")
	_check(absf(float(good["vel"].x)) < 25.0 and float(good["vel"].length()) < 45.0, "stroke speed stays sane")
	var lofted: Dictionary = BattingPhysics.stroke("loft", 0.9, 0.0, 0.0, 0.9, v_ball, 0.8, rng)
	_check(float(lofted["vel"].y) > 5.0, "a lofted stroke goes up")
	var block: Dictionary = BattingPhysics.stroke("defend", 0.9, 0.0, 0.0, 0.95, v_ball, 0.8, rng)
	_check(float(block["vel"].length()) < 12.0, "a block dies at the batter's feet")
	var aim_r: Dictionary = BattingPhysics.stroke("drive", 0.9, 0.0, 1.0, 0.9, v_ball, 0.8, rng)
	var aim_l: Dictionary = BattingPhysics.stroke("drive", 0.9, 0.0, -1.0, 0.9, v_ball, 0.8, rng)
	_check(float(aim_r["vel"].x) > float(aim_l["vel"].x), "aim sends the ball to the side chosen")

	# ---- an edge flies behind the wicket ------------------------------
	var ed: Dictionary = BattingPhysics.edge_flight(0.6, true, v_ball, rng)
	_check(float(ed["vel"].length()) < float(good["vel"].length()), "an edge carries less")

	# ---- the stumps ---------------------------------------------------
	var straight := BattingPhysics.would_hit_stumps(Vector3(0.0, 0.6, 9.5), Vector3(0.0, 0.0, 20.0))
	_check(bool(straight["hit"]), "a straight ball hits the stumps")
	var wide := BattingPhysics.would_hit_stumps(Vector3(0.5, 0.6, 9.5), Vector3(0.0, 0.0, 20.0))
	_check(not bool(wide["hit"]), "a wide ball misses the stumps")
	var high := BattingPhysics.would_hit_stumps(Vector3(0.0, 1.5, 9.5), Vector3(0.0, 2.0, 20.0))
	_check(not bool(high["hit"]), "a ball over the stumps misses them")

	# ---- leg before ---------------------------------------------------
	_check(bool(BattingPhysics.lbw_possible(0.0, true, true)["out"]), "hitting the stumps in line is out")
	_check(not bool(BattingPhysics.lbw_possible(-0.5, true, true)["out"]), "pitched outside leg is not out")
	_check(not bool(BattingPhysics.lbw_possible(0.0, false, true)["out"]), "missing the stumps is not out")
	_check(not bool(BattingPhysics.lbw_possible(0.6, true, false)["out"]), "no shot offered outside off is not out")

	# ---- run value ----------------------------------------------------
	_check(BattingPhysics.runs_worth(55.0, 9.0, 0.9) == 3, "a ball that beats the field is worth three")
	_check(BattingPhysics.runs_worth(22.0, 3.0, 0.8) == 1, "a push into the gap is a single")
	_check(BattingPhysics.runs_worth(4.0, 0.6, 0.9) == 0, "a block is no run")
	_check(BattingPhysics.runs_worth(30.0, 4.6, 0.7) == 2, "a ball into the deep is two")
	_check(BattingPhysics.runs_worth(30.0, 2.0, 0.1) == 0, "a mistimed shot is not a run")

	# ---- the ball's own flight ---------------------------------------
	var pr: Dictionary = BattingPhysics.predict(Vector3(0.0, 1.0, 9.5), Vector3(0.0, 8.0, -25.0))
	_check(float(pr["rest_dist"]) > 20.0, "a hit travels down the ground")
	_check(float(pr["bounce"].y) <= 0.2, "the prediction bounces off the ground")
	var flat: Dictionary = BattingPhysics.predict(Vector3(0.0, 0.5, 9.5), Vector3(0.0, 0.0, 6.0))
	_check(float(flat["rest_dist"]) < 20.0, "a gentle push stops in the ring")

	# ---- length and line names ---------------------------------------
	_check(BattingPhysics.length_name(0.9) == "yorker", "a yorker is named")
	_check(BattingPhysics.length_name(5.0) == "good", "a good length is named")
	_check(BattingPhysics.length_name(9.0) == "bouncer", "a bouncer is named")
	_check(BattingPhysics.line_name(0.0) == "middle stump", "middle stump is named")
	_check(BattingPhysics.line_name(0.5) == "outside off", "outside off is named")

	# ---- the AI's pick ------------------------------------------------
	var picks := {}
	for i in 300:
		var p: Dictionary = BattingPhysics.ai_pick_shot(2.0, 0.0, "pace", 0.8, 8.0, 1.0, rng)
		picks[String(p["shot"])] = int(picks.get(String(p["shot"]), 0)) + 1
	_check(picks.size() >= 3, "the AI varies its strokes")
	_check(int(picks.get("drive", 0)) + int(picks.get("straight", 0)) > 0, "a full ball is driven")
	var short_picks := {}
	for i in 300:
		var p2: Dictionary = BattingPhysics.ai_pick_shot(8.0, 0.2, "pace", 0.8, 8.0, 1.0, rng)
		short_picks[String(p2["shot"])] = int(short_picks.get(String(p2["shot"]), 0)) + 1
	_check(int(short_picks.get("cut", 0)) + int(short_picks.get("pull", 0)) + int(short_picks.get("hook", 0)) > int(short_picks.get("drive", 0)), "a short ball is cut or pulled")

	if fails == 0:
		print("BATTING_TESTS_OK")
		quit(0)
	else:
		print("BATTING_TESTS_FAILED ", fails)
		quit(1)
