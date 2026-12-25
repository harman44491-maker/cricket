extends RefCounted
class_name CricketLaws
## Pure cricket maths for a match: fielding restrictions, bowler limits, the
## innings par score used by the chase AI, and when a chase is won. No 3D code.
## In this game +x is the off side of a right-hand batter and +z is the batter's
## end, so a point on the ground is (x, z) with the pitch along z.

## The 30-yard fielding circle, metres from the middle of the pitch.
const CIRCLE_R := 27.4
## Inside this radius a fielder counts as "in the circle".
const INNER_R := 27.4


## Powerplay overs by format (the first N overs have fielding restrictions).
static func powerplay_overs(overs: int, mode: String = "") -> int:
	if mode == "ODI":
		return 10
	if overs >= 50:
		return 10
	if overs >= 20:
		return 6
	if overs >= 10:
		return 3
	if overs >= 5:
		return 2
	return 1


## Second phase of fielding restrictions, overs index (inclusive). In the ODI
## middle overs only four men may be outside the circle. -1 when the format has
## no middle-overs phase.
static func middle_phase_range(overs: int, mode: String = "") -> Dictionary:
	if mode == "ODI" or overs >= 50:
		return {"from": 10, "to": 39}
	return {"from": -1, "to": -1}


## Which restriction the given over (0-based) is under:
## "powerplay" (2 out), "middle" (4 out) or "death" / "normal" (5 out).
static func restriction_for(over_index: int, overs: int, mode: String = "") -> String:
	var pp := powerplay_overs(overs, mode)
	if over_index < pp:
		return "powerplay"
	var mid := middle_phase_range(overs, mode)
	if mid["from"] >= 0 and over_index >= int(mid["from"]) and over_index <= int(mid["to"]):
		return "middle"
	if overs >= 20 and over_index >= overs - 4:
		return "death"
	return "normal"


static func max_outside_circle(restriction: String) -> int:
	match restriction:
		"powerplay": return 2
		"middle": return 4
	return 5


## Bowler overs in an innings: no one may bowl more than a fifth of the overs,
## and a bowler cannot bowl two overs in a row.
static func max_overs_per_bowler(overs: int) -> int:
	return maxi(1, int(ceil(float(overs) / 5.0)))


## Can `name` bowl the next over? used: overs each bowler has bowled. last_over:
## who bowled the over just finished ("" at the start).
static func can_bowl(name: String, overs_bowled: Dictionary, last_over: String, limit: int) -> bool:
	if name == last_over:
		return false
	return int(overs_bowled.get(name, 0)) < limit


## Points on the ground (Vector2(x, z)) that are outside the circle.
static func count_outside(points: Array) -> int:
	var n := 0
	for p in points:
		var v: Vector2 = p
		if v.length() > CIRCLE_R + 0.01:
			n += 1
	return n


## Run a field set: how many men are outside the circle, and is that allowed?
static func field_is_legal(points: Array, restriction: String) -> bool:
	return count_outside(points) <= max_outside_circle(restriction)


## "Par" runs for the batting side: what a level contest would have scored at
## this point of the innings. The run rate climbs toward the end of a limited
## overs innings, as it does in a real T20 / ODI.
## balls: legal balls faced so far. overs: innings length.
static func par_runs(balls: int, overs: int) -> float:
	var full := overs * 6
	if full <= 0:
		return 0.0
	var u := clampf(float(balls) / float(full), 0.0, 1.0)
	var total := par_total(overs)
	# a little slower at the start, fastest at the end
	var curve := 0.78 * u + 0.22 * u * u
	if overs >= 50:
		# an ODI builds steadily and then explodes in the last ten
		curve = 0.84 * u + 0.16 * u * u * u
	return total * curve


## A par innings score for the format.
static func par_total(overs: int) -> float:
	if overs <= 2:
		return 8.5 * overs
	if overs <= 5:
		return 8.0 * overs
	if overs <= 10:
		return 7.6 * overs
	if overs <= 20:
		return 7.8 * overs
	return 6.0 * overs


## The par score used to guide the chase AI when it bats first: how many runs
## it should try to have by the end of this over.
static func ai_planned_total(overs: int, skill: float, rng: RandomNumberGenerator) -> float:
	# two equal sides average about a par total together
	var wobble := rng.randf_range(0.9, 1.1)
	return par_total(overs) * wobble * (0.92 + (skill - 0.5) * 0.14)


## Runs per over the batting side wants from here. With a target: what is
## needed, nudged by wickets in hand and balls left. Without a target: what
## keeps it level with the par score.
## Returns a run rate per over (may be above 12 in a desperate chase).
static func required_rate(runs: int, wickets: int, balls: int, overs: int, target: int) -> float:
	var balls_left := maxi(overs * 6 - balls, 1)
	if target > 0:
		var need := maxi(target - runs, 0)
		var base := float(need) * 6.0 / float(balls_left)
		# wickets in hand let the batters take more risk
		var in_hand := 10 - wickets
		if in_hand <= 3:
			base *= 1.06
		return clampf(base, 0.6, 30.0)
	# no target: keep level with par, which for a T20 is about 7.8 an over.
	# What matters is the runs still needed to reach par with the overs left,
	# not how far behind par the side is right now.
	var left_overs := float(balls_left) / 6.0
	var want := (par_total(overs) - float(runs)) / maxf(left_overs, 0.5)
	var in_hand2 := 10 - wickets
	if in_hand2 <= 3 and balls_left > 12:
		# wickets in hand gone: steady the innings
		want = minf(want, 7.0)
	return clampf(want, 4.5, 12.5)


## Is the match won at this moment? Returns the winning team name, or "".
## runs_a / runs_b are the innings totals of teams A (batting first) and B.
static func winner_after_chase(team_a: String, runs_a: int, team_b: String, runs_b: int, balls_b: int, overs_b: int, wickets_b: int, max_wickets: int) -> String:
	if runs_b > runs_a:
		return team_b
	var innings_over := balls_b >= overs_b * 6 or wickets_b >= max_wickets
	if innings_over and runs_a > runs_b:
		return team_a
	return ""


## Commentary word for a wicket in the laws' wording.
static func dismissal_text(kind: String, batter: String, bowler: String, fielder: String) -> String:
	match kind:
		"bowled": return "%s b %s" % [batter, bowler]
		"caught": return "c %s b %s" % [fielder, bowler]
		"lbw": return "lbw b %s" % bowler
		"stumped": return "st %s b %s" % [fielder, bowler]
		"runout": return "run out (%s)" % fielder
		"hitwicket": return "hit wicket b %s" % bowler
	return "%s out" % batter


## Free hit: a batter can only be out run out off a free hit.
static func dismissal_allowed(kind: String, free_hit: bool) -> bool:
	if not free_hit:
		return true
	return kind == "runout"
