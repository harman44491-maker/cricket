extends RefCounted
class_name MatchRules
## Pure cricket rules engine: overs, wickets, extras, free hits, powerplays,
## innings and match results. No 3D code, so it can be tested alone.

var overs_per_innings: int = 20
var innings_limit: int = 2
var max_wickets: int = 10
var powerplay_overs: int = 6
var teams: Array[String] = []
var batting_first: int = 0

var innings: Array[Dictionary] = []
var innings_index: int = 0
var target: int = -1
var match_over: bool = false
var result_text: String = ""
var super_over: bool = false
var super_round: int = 0
var dls_active: bool = false
var dls_message: String = ""
const SUPER_OVER_MAX_ROUNDS := 3
const SUPER_OVER_WICKETS := 2

var striker_index: int = 0
var non_striker_index: int = 1
var next_batter_index: int = 2
var bowler_name: String = ""


## wickets: how many wickets end an innings. A practice session passes a high
## number, so the batting side can bat out the overs and work on its game.
func setup(team_a: String, team_b: String, overs: int, bat_first: int = 0, wickets: int = 10) -> void:
	teams = [team_a, team_b]
	overs_per_innings = overs
	batting_first = bat_first
	max_wickets = wickets
	innings_limit = 4 if overs >= 90 else 2
	powerplay_overs = 6 if overs >= 20 else (3 if overs >= 10 else 2)
	innings.clear()
	innings_index = 0
	target = -1
	match_over = false
	result_text = ""
	super_over = false
	super_round = 0
	dls_active = false
	dls_message = ""
	_start_innings()


func _start_innings(is_super: bool = false) -> void:
	# In a super over the team that batted second in the main match bats first.
	var offset := innings_index + (1 if is_super else 0)
	var bat_team := teams[(batting_first + offset) % 2]
	var bowl_team := teams[(batting_first + offset + 1) % 2]
	innings.append({
		"super": is_super,
		"overs_limit": 1 if is_super else overs_per_innings,
		"wicket_limit": SUPER_OVER_WICKETS if is_super else max_wickets,
		"batting_team": bat_team,
		"bowling_team": bowl_team,
		"runs": 0,
		"wickets": 0,
		"balls": 0,
		"extras": {"wide": 0, "noball": 0, "bye": 0, "legbye": 0},
		"batting": {},
		"bowling": {},
		"striker": 0,
		"non_striker": 1,
		"next_batter": 2,
		"free_hit": false,
		"fours": 0,
		"sixes": 0,
		"timeline": [],
	})
	striker_index = 0
	non_striker_index = 1
	next_batter_index = 2
	if is_super:
		target = int(innings[innings_index - 1]["runs"]) + 1
	else:
		target = -1 if innings_index == 0 else innings[0]["runs"] + 1


## Legal balls allowed in the current innings.
func overs_limit() -> int:
	return int(current().get("overs_limit", overs_per_innings))


## Wickets that end the current innings.
func wicket_limit() -> int:
	return int(current().get("wicket_limit", max_wickets))


## Rain before the chase starts: cut it to `overs` overs and set a DLS target.
## Returns a message for the HUD, or "" when a cut is not allowed.
func apply_dls_chase_overs(overs: int) -> String:
	if innings_limit != 2 or innings_index != 1:
		return ""
	var c := current()
	if int(c["balls"]) > 0:
		return ""
	var full_overs: int = overs_limit()
	if overs < 1 or overs >= full_overs:
		return ""
	var base: float = DLS.percent(mini(overs_per_innings, 50) * 6, 0)
	var r1: float = _resources_used(innings[0])
	var r2: float = DLS.percent(mini(overs, 50) * 6, 0) / base * 100.0
	c["overs_limit"] = overs
	dls_active = true
	target = DLS.revised_target(int(innings[0]["runs"]), r1, r2)
	dls_message = "DLS: %s need %d from %d overs" % [c["batting_team"], target, overs]
	return dls_message


## Rain during the chase: play stops and the chase is re-set to `total_overs`
## overs. The lost balls are taken off the chase's resources, so the target can
## go down. Returns a message for the HUD, or "" when a cut is not allowed.
func apply_dls_cut_overs(total_overs: int) -> String:
	if innings_limit != 2 or innings_index != 1 or super_over or match_over:
		return ""
	var c := current()
	var played: int = int(c["balls"])
	if played <= 0:
		return ""
	var old_overs: int = overs_limit()
	if total_overs <= played / 6 or total_overs >= old_overs:
		return ""
	var w: int = mini(int(c["wickets"]), 9)
	var base: float = DLS.percent(mini(overs_per_innings, 50) * 6, 0)
	var alloc: int = mini(old_overs, 50) * 6
	# Resources the chase already used, then the resources left after the cut.
	var used: float = (DLS.percent(alloc, 0) - DLS.percent(maxi(alloc - played, 0), w)) / base * 100.0
	var left_after: int = maxi(total_overs * 6 - played, 0)
	var r2: float = used + DLS.percent(left_after, w) / base * 100.0
	c["overs_limit"] = total_overs
	# Remember the chase's resources so the par score stays right after a cut.
	c["dls_r2"] = r2
	dls_active = true
	target = DLS.revised_target(int(innings[0]["runs"]), _resources_used(innings[0]), r2)
	dls_message = "DLS: %s need %d from %d balls" % [c["batting_team"], maxi(target - int(c["runs"]), 0), left_after]
	# The chase can already be past the new target when the rain comes.
	if int(c["runs"]) >= target:
		c["ended"] = true
		match_over = true
		result_text = _match_result()
	return dls_message


## Par score for the chase right now. -1 when DLS is not in use.
func dls_par_now() -> int:
	if not dls_active or innings_index < 1:
		return -1
	var c := current()
	var r2: float
	if c.has("dls_r2"):
		r2 = float(c["dls_r2"])
	else:
		var base: float = DLS.percent(mini(overs_per_innings, 50) * 6, 0)
		var left_balls: int = maxi(overs_limit() * 6 - int(c["balls"]), 0)
		r2 = DLS.percent(left_balls, mini(int(c["wickets"]), 9)) / base * 100.0
	return DLS.par_score(int(innings[0]["runs"]), _resources_used(innings[0]), r2)


## Resources an innings used, as % of a full innings of the match length.
func _resources_used(inn: Dictionary) -> float:
	var base: float = DLS.percent(mini(overs_per_innings, 50) * 6, 0)
	var alloc: int = mini(int(inn.get("overs_limit", overs_per_innings)), 50) * 6
	var full: float = DLS.percent(alloc, 0)
	var left_balls: int = maxi(alloc - int(inn["balls"]), 0)
	var lost: float = DLS.percent(left_balls, mini(int(inn["wickets"]), 9))
	return (full - lost) / base * 100.0


func current() -> Dictionary:
	return innings[innings_index]


func batting_team() -> String:
	return current()["batting_team"]


func bowling_team() -> String:
	return current()["bowling_team"]


func score_text() -> String:
	var c := current()
	return "%d/%d" % [c["runs"], c["wickets"]]


func overs_text() -> String:
	var c := current()
	return "%d.%d" % [c["balls"] / 6, c["balls"] % 6]


func target_text() -> String:
	if target < 0:
		return ""
	var c := current()
	var need: int = target - int(c["runs"])
	var balls_left: int = overs_limit() * 6 - int(c["balls"])
	if need <= 0:
		return "Target reached"
	return "Need %d from %d balls" % [need, balls_left]


func is_powerplay() -> bool:
	var c := current()
	return c["balls"] < powerplay_overs * 6


func _ensure_batter(idx: int) -> Dictionary:
	var c := current()
	var key := str(idx)
	if not c["batting"].has(key):
		c["batting"][key] = {"runs": 0, "balls": 0, "fours": 0, "sixes": 0, "out": false, "how": ""}
	return c["batting"][key]


func _ensure_bowler(name: String) -> Dictionary:
	var c := current()
	if not c["bowling"].has(name):
		c["bowling"][name] = {"balls": 0, "runs": 0, "wickets": 0, "maidens": 0}
	return c["bowling"][name]


## Deliver one ball.
## result keys: runs (runs scored by running, excluding extras), extra ("", "wide", "noball", "bye", "legbye"),
## wicket (bool), wicket_type ("bowled","caught","lbw","runout","stumped","hitwicket"),
## fielder (name), bowler (name), batter_runs (runs credited to batter for boundaries)
func deliver(result: Dictionary) -> Dictionary:
	var c := current()
	var extra: String = result.get("extra", "")
	var runs: int = int(result.get("runs", 0))
	var wicket: bool = result.get("wicket", false)
	var wicket_type: String = result.get("wicket_type", "")
	var bname: String = result.get("bowler", bowler_name)
	bowler_name = bname
	var bowler := _ensure_bowler(bname)
	# a run-out can dismiss either end's batter, so the caller may name one
	var bat_idx: int = int(result.get("batter_idx", striker_index))
	var striker := _ensure_batter(striker_index)
	var legal := extra != "wide" and extra != "noball"
	var free_hit_was: bool = c["free_hit"]
	var total := 0
	var event := {"runs": 0, "wicket": false, "text": "", "extra": extra, "boundary": 0, "batter": String(result.get("batter", ""))}

	if extra == "wide":
		c["runs"] += 1
		c["extras"]["wide"] += 1
		bowler["runs"] += 1
		total = 1
		event["runs"] = 1
		event["text"] = "Wide"
		c["free_hit"] = false
	elif extra == "noball":
		# runs off the bat on a no ball are the batter's runs; the no ball
		# itself is the one extra
		var nb_bat: int = int(result.get("batter_runs", runs))
		c["runs"] += 1 + nb_bat
		c["extras"]["noball"] += 1
		bowler["runs"] += 1 + nb_bat
		striker["runs"] += nb_bat
		if nb_bat == 4:
			striker["fours"] += 1
			c["fours"] += 1
			event["boundary"] = 4
		elif nb_bat == 6:
			striker["sixes"] += 1
			c["sixes"] += 1
			event["boundary"] = 6
		total = 1 + nb_bat
		event["runs"] = total
		event["text"] = "No ball"
		c["free_hit"] = true
	elif extra == "bye":
		c["runs"] += runs
		c["extras"]["bye"] += runs
		striker["balls"] += 1
		bowler["balls"] += 1
		total = runs
		event["runs"] = total
		event["text"] = "Byes" if runs > 0 else ""
		c["free_hit"] = false
	elif extra == "legbye":
		c["runs"] += runs
		c["extras"]["legbye"] += runs
		striker["balls"] += 1
		bowler["balls"] += 1
		total = runs
		event["runs"] = total
		event["text"] = "Leg byes" if runs > 0 else ""
		c["free_hit"] = false
	else:
		# normal delivery, batter runs + boundary credit
		var bat_runs: int = int(result.get("batter_runs", runs))
		c["runs"] += bat_runs
		bowler["runs"] += bat_runs
		striker["runs"] += bat_runs
		striker["balls"] += 1
		bowler["balls"] += 1
		total = bat_runs
		event["runs"] = bat_runs
		if bat_runs == 4:
			striker["fours"] += 1
			c["fours"] += 1
			event["boundary"] = 4
		elif bat_runs == 6:
			striker["sixes"] += 1
			c["sixes"] += 1
			event["boundary"] = 6
		c["free_hit"] = false

	if legal:
		c["balls"] += 1

	# wicket handling (free hit blocks most dismissals)
	var wicket_counts := true
	if c["wickets"] >= wicket_limit():
		# the innings is already over: nothing more can fall
		wicket = false
	if free_hit_was and wicket_type != "runout":
		wicket = false
		wicket_counts = false
		event["text"] = "Free hit - not out"

	if wicket:
		var dismissed_form := "b %s" % bname
		if wicket_type == "caught":
			dismissed_form = "c %s b %s" % [result.get("fielder", "fielder"), bname]
			bowler["wickets"] += 1
		elif wicket_type == "bowled":
			dismissed_form = "b %s" % bname
			bowler["wickets"] += 1
		elif wicket_type == "lbw":
			dismissed_form = "lbw b %s" % bname
			bowler["wickets"] += 1
		elif wicket_type == "stumped":
			dismissed_form = "st %s b %s" % [result.get("fielder", "keeper"), bname]
			bowler["wickets"] += 1
		elif wicket_type == "runout":
			dismissed_form = "run out (%s)" % str(result.get("fielder", "fielder"))
		var out_batter := _ensure_batter(bat_idx)
		out_batter["out"] = true
		out_batter["how"] = dismissed_form
		c["wickets"] += 1
		event["wicket"] = true
		event["text"] = _wicket_text(wicket_type)
		event["batter_idx"] = bat_idx
		if c["wickets"] < wicket_limit():
			# the new batter replaces the dismissed one at the same end
			if bat_idx == non_striker_index:
				non_striker_index = next_batter_index
			else:
				striker_index = next_batter_index
			next_batter_index += 1
			_ensure_batter(striker_index)
			_ensure_batter(non_striker_index)
		# free hit clears after any legal ball
		c["free_hit"] = false

	# strike rotation on odd runs
	if total % 2 == 1 and not wicket:
		_swap_strike()
	if wicket and c["wickets"] < wicket_limit():
		pass

	# over completion
	var over_done: bool = legal and int(c["balls"]) % 6 == 0 and int(c["balls"]) > 0
	if over_done:
		_swap_strike()
		c["free_hit"] = false
		# maiden
		if bowler["balls"] % 6 == 0:
			pass

	event["score"] = "%d/%d" % [c["runs"], c["wickets"]]
	event["overs"] = overs_text()
	event["free_hit"] = c["free_hit"]
	event["over_done"] = over_done
	c["timeline"].append(event)

	# innings end checks
	var ended := false
	if c["wickets"] >= wicket_limit():
		ended = true
	elif c["balls"] >= overs_limit() * 6:
		ended = true
	elif target > 0 and c["runs"] >= target:
		ended = true
	event["innings_end"] = ended
	if ended:
		event["result"] = _finish_innings()
	return event


func _wicket_text(kind: String) -> String:
	match kind:
		"bowled": return "BOWLED!"
		"caught": return "CAUGHT!"
		"lbw": return "LBW!"
		"stumped": return "STUMPED!"
		"runout": return "RUN OUT!"
		_: return "OUT!"


func _swap_strike() -> void:
	var t := striker_index
	striker_index = non_striker_index
	non_striker_index = t


func _finish_innings() -> String:
	var c := current()
	c["ended"] = true
	# c["runs"] holds every ball of this innings, so the scorecard always adds
	# up to the total: team total = batters' runs + extras
	var batters_total := 0
	for k in c["batting"].keys():
		batters_total += int(c["batting"][k]["runs"])
	var ex_total := 0
	for k in c["extras"].keys():
		ex_total += int(c["extras"][k])
	# a scorecard that does not add up would be a bug, so it is reported in the
	# debug log rather than allowed to break the innings
	if batters_total + ex_total != int(c["runs"]):
		print("SCORECARD MISMATCH batters=%d extras=%d total=%d" % [batters_total, ex_total, int(c["runs"])])
	var legal_counted := 0
	for e in c["timeline"]:
		if str(e.get("extra", "")) not in ["wide", "noball"]:
			legal_counted += 1
	if legal_counted != int(c["balls"]):
		print("BALL COUNT MISMATCH counted=%d recorded=%d" % [legal_counted, int(c["balls"])])
	var txt := "%s %d/%d (%s ov)" % [c["batting_team"], c["runs"], c["wickets"], overs_text()]
	if super_round == 0:
		if innings_index + 1 >= innings_limit:
			# Main match complete. A tie in limited overs goes to a super over.
			if innings_limit == 2 and _main_match_tied():
				_start_super_over()
			else:
				match_over = true
				result_text = _match_result()
			return txt
	else:
		var round_end: int = innings_limit + 2 * super_round
		if innings_index + 1 >= round_end:
			# Both super over innings are done.
			if _super_round_tied():
				if super_round < SUPER_OVER_MAX_ROUNDS:
					super_round += 1
					innings_index += 1
					_start_innings(true)
				else:
					match_over = true
					result_text = _match_result()
			else:
				match_over = true
				result_text = _match_result()
			return txt
	# More innings to play (next super over innings, or regular next innings).
	innings_index += 1
	if super_over:
		_start_innings(true)
	else:
		_start_innings(false)
	if match_over:
		result_text = _match_result()
	return txt


func _main_match_tied() -> bool:
	return innings.size() >= 2 and int(innings[0]["runs"]) == int(innings[1]["runs"])


func _super_round_tied() -> bool:
	if innings.size() < 2:
		return false
	var a: Dictionary = innings[innings.size() - 2]
	var b: Dictionary = innings[innings.size() - 1]
	return int(a["runs"]) == int(b["runs"])


func _start_super_over() -> void:
	super_round = 1
	super_over = true
	innings_index += 1
	_start_innings(true)


func _match_result() -> String:
	if super_round > 0:
		var sa: Dictionary = innings[innings.size() - 2]
		var sb: Dictionary = innings[innings.size() - 1]
		if int(sb["runs"]) > int(sa["runs"]):
			return "%s won the Super Over (%d to %d)" % [sb["batting_team"], sb["runs"], sa["runs"]]
		if int(sa["runs"]) > int(sb["runs"]):
			return "%s won the Super Over (%d to %d)" % [sa["batting_team"], sa["runs"], sb["runs"]]
		return "Match tied even after %d super overs" % super_round
	if innings.size() < 2:
		var only := innings[0]
		return "%s won" % only["batting_team"]
	if innings_limit == 4 and innings.size() >= 4:
		var t_a: int = int(innings[0]["runs"]) + int(innings[2]["runs"])
		var t_b: int = int(innings[1]["runs"]) + int(innings[3]["runs"])
		if t_a == t_b:
			return "Test match drawn"
		var win_team: String = innings[0]["batting_team"] if t_a > t_b else innings[1]["batting_team"]
		return "%s won on aggregate (%d to %d)" % [win_team, maxi(t_a, t_b), mini(t_a, t_b)]
	var first := innings[0]
	var second := innings[1]
	# Under DLS the chase can win with fewer runs than the first innings made.
	var chase_reached: bool = dls_active and target > 0 and int(second["runs"]) >= target
	if chase_reached and int(second["runs"]) <= int(first["runs"]):
		return "%s won by %d wickets (DLS)" % [second["batting_team"], wicket_limit() - int(second["wickets"])]
	if second["runs"] > first["runs"]:
		var suffix := " (DLS)" if dls_active else ""
		return "%s won by %d wickets%s" % [second["batting_team"], max_wickets - second["wickets"], suffix]
	elif first["runs"] > second["runs"]:
		var suffix2 := " (DLS)" if dls_active else ""
		return "%s won by %d runs%s" % [first["batting_team"], first["runs"] - second["runs"], suffix2]
	return "Match tied"


func batter_stats(idx: int) -> Dictionary:
	var c := current()
	return c["batting"].get(str(idx), {"runs": 0, "balls": 0, "fours": 0, "sixes": 0, "out": false, "how": ""})


func bowler_stats(name: String) -> Dictionary:
	var c := current()
	return c["bowling"].get(name, {"balls": 0, "runs": 0, "wickets": 0, "maidens": 0})


func current_over_balls() -> Array:
	var c := current()
	var out := []
	var start: int = c["timeline"].size()
	for i in range(start - 1, -1, -1):
		var e: Dictionary = c["timeline"][i]
		out.push_front(e)
		if e.get("over_done", false):
			break
		if out.size() > 8:
			break
	return out
