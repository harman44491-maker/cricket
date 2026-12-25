extends RefCounted
class_name BattingPhysics
## Turns a stroke into a ball flight and says how good the contact was.
## Pure functions, so the batting numbers can be tested without the 3D game.
## Angles are degrees from straight down the ground toward the bowler;
## +angle is the off side of a right-hand batter.

const G := 9.81
const BALL_R := 0.036
const DRAG := 0.0019

## Where each stroke goes on the field, and how it is struck.
## angle: middle of the shot's own sector (+ = off side). elev: launch angle at
## perfect timing. speed: ball speed in m/s at perfect timing. arc: how far the
## aim can move it either side. hop: share of the ball's speed it keeps along
## the ground when it is rolled out (drives, cuts and sweeps along the carpet).
const SHOTS := {
	"drive": {"angle": 24.0, "elev": 3.0, "speed": 32.5, "arc": 30.0, "lofted": false},
	"straight": {"angle": 2.0, "elev": 3.5, "speed": 33.0, "arc": 9.0, "lofted": false},
	"pull": {"angle": -108.0, "elev": 8.0, "speed": 30.0, "arc": 16.0, "lofted": false},
	"hook": {"angle": -128.0, "elev": 15.0, "speed": 30.5, "arc": 12.0, "lofted": false},
	"cut": {"angle": 78.0, "elev": 2.0, "speed": 29.0, "arc": 15.0, "lofted": false},
	"sweep": {"angle": -118.0, "elev": 2.0, "speed": 26.5, "arc": 22.0, "lofted": false},
	"reverse_sweep": {"angle": 124.0, "elev": 4.0, "speed": 25.0, "arc": 22.0, "lofted": false},
	"defend": {"angle": 2.0, "elev": -6.0, "speed": 5.0, "arc": 5.0, "lofted": false},
	"loft": {"angle": 6.0, "elev": 29.0, "speed": 38.0, "arc": 26.0, "lofted": true},
}


## Timing quality 0..1 from the timing error in seconds (negative = early).
## Early swings are forgiven a little more than late ones. Timing matters for
## every stroke, even the defensive one.
static func timing_quality(err: float, shot: String, skill: float = 0.7, diff: float = 1.0) -> float:
	var scale := 1.0 + (skill - 0.5) * 0.28
	scale /= clampf(diff, 0.6, 1.6)
	if shot == "defend":
		scale *= 1.3
	var tol := (0.23 if err < 0.0 else 0.17) * scale
	return clampf(1.0 - absf(err) / tol, 0.0, 1.0)


## How well the stroke suits the ball: 1.0 when it is the right shot for that
## length, lower when the ball is too full / too short / too wide for it.
## length: metres from the batter's stumps to where it pitches.
## x: where it passes the bat, metres (+ = off side). kind: "pace" or "spin".
static func suitability(shot: String, length: float, x: float, kind: String = "pace") -> float:
	var spin := kind == "spin"
	var full := 1.0 - clampf((length - 1.6) / 6.0, 0.0, 1.0)      # 1 yorker .. 0 short
	var short := clampf((length - 5.0) / 3.6, 0.0, 1.0)           # 0 .. 1 bouncer
	var wide := clampf((x - 0.12) / 0.4, 0.0, 1.0)
	var leg := clampf((-x - 0.05) / 0.35, 0.0, 1.0)
	match shot:
		"drive", "straight":
			return clampf(0.45 + 0.55 * full - 0.1 * leg, 0.3, 1.0)
		"loft":
			return clampf(0.35 + 0.65 * full, 0.3, 1.0)
		"cut":
			return clampf(0.25 + 0.55 * clampf(short * 1.4, 0.0, 1.0) + 0.25 * wide, 0.25, 1.0)
		"pull", "hook":
			return clampf(0.3 + 0.7 * clampf((length - 3.4) / 3.2, 0.0, 1.0) - 0.25 * wide, 0.25, 1.0)
		"sweep":
			var s := 0.42 + 0.5 * full + (0.2 if spin else 0.0) - 0.3 * wide
			return clampf(s, 0.3, 1.0)
		"reverse_sweep":
			var r := 0.3 + (0.4 if spin else 0.05) + 0.3 * wide
			return clampf(r, 0.2, 1.0)
		"defend":
			return clampf(0.95 - 0.35 * short, 0.5, 1.0)
	return 0.6


## True chance that the ball takes the outside edge. A ball outside off played
## with hard hands is the classic edge; a solid block is nearly safe.
static func edge_chance(shot: String, q: float, suit: float, x: float) -> float:
	var base := 0.035
	match shot:
		"defend": base = 0.012
		"cut", "drive", "straight", "loft": base = 0.055
		"pull", "hook": base = 0.035
		"sweep", "reverse_sweep": base = 0.03
	var p := base + (1.0 - q) * 0.22 + (1.0 - suit) * 0.3
	if x > 0.16 and shot in ["drive", "straight", "cut", "loft", "reverse_sweep"]:
		p += clampf((x - 0.16) * 0.9, 0.0, 0.28)
	if x < -0.22 and shot in ["drive", "straight"]:
		p += 0.10
	return clampf(p, 0.0, 0.7)


## The stroke as a launch. err: timing error (s). q: timing quality. aim: -1..1.
## ball_v: the ball's velocity when it meets the bat. rng: a RandomNumberGenerator
## so every stroke can be reproduced from its seed.
## Returns {vel, quality, kind} with kind one of "clean", "edge", "top", "miss".
static func stroke(shot: String, q: float, err: float, aim: float, suit: float, ball_v: Vector3, skill: float, rng: RandomNumberGenerator) -> Dictionary:
	var d: Dictionary = SHOTS.get(shot, SHOTS["drive"])
	var kind := "clean"
	var angle := float(d["angle"]) + aim * float(d["arc"])
	# timing sends the ball squarer (early) or finer / straighter (late)
	if err < 0.0:
		angle += err * 120.0 if float(d["angle"]) >= 0.0 else -err * 120.0
	else:
		angle -= err * 95.0 if float(d["angle"]) >= 0.0 else err * 95.0
	var control := q * (0.55 + 0.45 * suit)
	var elev := float(d["elev"])
	var speed := float(d["speed"])
	if shot == "defend":
		# a dead bat: the ball drops at the batter's feet
		speed = lerpf(2.0, 6.5, q)
		elev = lerpf(-3.0, -9.0, q)
		if q < 0.35:
			# a shaky defence can pop up
			elev = lerpf(-2.0, 22.0, 1.0 - q / 0.35)
			speed = lerpf(6.0, 12.0, 1.0 - q / 0.35)
			kind = "top"
	elif bool(d["lofted"]):
		# a lofted stroke needs to be middled; a poor one skies it, short and high
		speed *= 0.34 + 0.64 * pow(control, 0.55)
		elev += (1.0 - control) * 14.0 - 3.0 * maxf(control - 0.8, 0.0) * 5.0
		if control < 0.3:
			kind = "top"
	else:
		# a mistimed shot loses a lot of its power
		speed *= 0.30 + 0.70 * pow(control, 0.9)
		# well timed: along the carpet; a little off: a touch uppish; badly off:
		# skied, which is the ball that gets caught
		elev += minf(pow(1.0 - control, 2.0) * 22.0, 9.5)
		if control > 0.85:
			elev -= 2.5
		if control < 0.3:
			kind = "top"
	# pace off the bat: quicker bowlers give faster shots, a touch more power
	# for a strong batter
	speed += clampf(ball_v.length() * 0.07, 0.0, 1.4)
	speed *= 0.9 + (skill - 0.5) * 0.2
	# natural variation: no two shots are quite the same
	angle += rng.randf_range(-4.0, 4.0) * (1.4 - control)
	elev += rng.randf_range(-1.5, 1.5)
	if kind == "top":
		angle += rng.randf_range(-18.0, 18.0)
	if shot == "reverse_sweep" and not bool(d["lofted"]):
		speed *= 0.9
	elev = clampf(elev, -10.0, 48.0)
	angle = clampf(angle, -178.0, 178.0)
	var a := deg_to_rad(angle)
	var e := deg_to_rad(elev)
	var dir := Vector3(sin(a), 0.0, -cos(a))
	var vel := dir * speed * cos(e) + Vector3.UP * speed * sin(e)
	return {"vel": vel, "quality": control, "kind": kind, "angle": angle, "elev": elev, "speed": speed}


## An edge: the ball flies off behind the wicket, fine or thick, and carries
## less pace than a clean hit. q: timing quality (a faint edge is slower).
static func edge_flight(q: float, thick: bool, ball_v: Vector3, rng: RandomNumberGenerator) -> Dictionary:
	var angle := 150.0 + rng.randf_range(-12.0, 34.0)
	var speed := clampf(ball_v.length() * (0.42 if thick else 0.26) + 3.0 + q * 3.0, 4.0, 22.0)
	var elev := 0.0
	if thick:
		elev = rng.randf_range(4.0, 24.0)
	else:
		elev = rng.randf_range(1.0, 9.0)
	var a := deg_to_rad(angle)
	var e := deg_to_rad(elev)
	var dir := Vector3(sin(a), 0.0, -cos(a))
	var vel := dir * speed * cos(e) + Vector3.UP * speed * sin(e)
	return {"vel": vel, "angle": angle, "elev": elev, "speed": speed}


## LBW check from the laws: pitched in line or outside off (not outside leg),
## would hit the stumps. pitch_x is where it pitched in metres (+ = off side).
static func lbw_possible(pitch_x: float, would_hit_stumps: bool, offered_shot: bool) -> Dictionary:
	if not would_hit_stumps:
		return {"out": false, "why": "missing the stumps"}
	if pitch_x < -0.30:
		return {"out": false, "why": "pitched outside leg"}
	if not offered_shot and pitch_x > 0.45:
		return {"out": false, "why": "pitched outside off and no shot offered"}
	return {"out": true, "why": "hitting the stumps"}


## Would a ball passing `pos` with velocity `vel` hit the stumps, 0.56 m behind
## the bat line? The stumps are 0.228 m wide and 0.71 m high.
static func would_hit_stumps(pos: Vector3, vel: Vector3) -> Dictionary:
	var dt := (10.06 - pos.z) / maxf(vel.z, 0.01)
	if dt < 0.0:
		return {"hit": false, "x": 9.0, "y": 9.0}
	var x := pos.x + vel.x * dt
	var y := pos.y + vel.y * dt - 0.5 * G * dt * dt
	# a ball that has not bounced by then may still bounce first
	if y < BALL_R and vel.y - G * dt < 0.0:
		var t_up := maxf(vel.y, 0.0) / G
		var t_down := dt - t_up
		y = BALL_R + 0.5 * G * t_down * t_down if t_down > 0.0 else y
	var hit := absf(x) < 0.125 and y < 0.72 and y > 0.0
	return {"hit": hit, "x": x, "y": y}


## Where the ball lands and where it would finish rolling, given the launch.
## Uses the same gravity and drag as CricketBall, and a typical outfield.
## Returns {bounce: Vector3, land_dist, rest: Vector3, rest_dist, flight_time}.
static func predict(pos: Vector3, vel: Vector3, boundary_r: float = 66.0, ground_speed: float = 2.05) -> Dictionary:
	var p := pos
	var v := vel
	var t := 0.0
	var bounced := false
	var bounce := pos
	var bounces := 0
	var dt := 0.02
	while t < 14.0:
		t += dt
		v.y -= G * dt
		var sp := v.length()
		if sp > 0.1:
			v -= v.normalized() * DRAG * sp * dt
		p += v * dt
		if p.y <= BALL_R:
			p.y = BALL_R
			if not bounced:
				bounced = true
				bounce = p
			if v.y < -0.35:
				v.y = -v.y * 0.36
				v.x *= (0.72 if Vector2(p.x, p.z).length() > 11.0 else 0.8)
				v.z *= (0.72 if Vector2(p.x, p.z).length() > 11.0 else 0.8)
				bounces += 1
			else:
				v.y = 0.0
				# rolling: friction as in CricketBall (0.62 + 0.035 v)
				var hs := Vector2(v.x, v.z).length()
				if hs < 0.45:
					break
				var loss := (ground_speed + 0.06 * hs) * dt
				var k := maxf(0.0, hs - loss) / hs
				v.x *= k
				v.z *= k
		if Vector2(p.x, p.z).length() > boundary_r + 4.0:
			break
		if v.length() < 0.5 and bounced:
			break
	return {
		"bounce": bounce, "land_dist": Vector2(bounce.x, bounce.z).length(),
		"rest": p, "rest_dist": Vector2(p.x, p.z).length(),
		"bounced": bounced, "bounces": bounces,
	}


## Runs the batters would go for from a ball that comes to rest `rest_dist`
## metres from the middle of the ground, when a fielder can gather it after
## `gather_t` seconds. 0..3.
static func runs_worth(rest_dist: float, gather_t: float, control: float) -> int:
	# a batter needs about 2.7 s for a sharp single and 5.4 s for two, so what
	# matters is how long the field takes to get the ball back, not how far it went
	var n := 0
	if gather_t > 1.7:
		n = 1
	if gather_t > 4.3:
		n = 2
	if gather_t > 7.0 and rest_dist > 42.0:
		n = 3
	# a ball that dies at the batter's feet is never a run
	if rest_dist < 6.0:
		n = 0
	# a mistimed stroke is a risky single, not a certain one
	if control < 0.25 and n > 0:
		n -= 1
	return clampi(n, 0, 3)


# ---------------------------------------------------------------- helpers

## A ball pitched `length` metres from the batter's stumps.
static func length_name(length: float) -> String:
	if length < 1.3:
		return "yorker"
	if length < 3.4:
		return "full"
	if length < 5.6:
		return "good"
	if length < 7.7:
		return "short"
	return "bouncer"


## Line as the umpire sees it: x at the stumps in metres (+x = off side).
static func line_name(x: float) -> String:
	if x < -0.34:
		return "leg side"
	if x < -0.09:
		return "leg stump"
	if x <= 0.09:
		return "middle stump"
	if x <= 0.27:
		return "off stump"
	return "outside off"


## Direction on the ground for an angle in degrees from straight toward the
## bowler; +angle is the off side.
static func dir_from_angle(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(sin(a), 0.0, -cos(a))


## A small selector for the batting AI (and for "auto" play). Picks the shot
## that suits the ball, a little off the ideal so the AI is not perfect.
## need_rate: runs per over the batting side wants from here. aggro 0..1.
## Returns {shot, err (timing error in seconds), aim}.
static func ai_pick_shot(length: float, x: float, kind: String, skill: float, need_rate: float, diff: float, rng: RandomNumberGenerator, settle: float = 1.0) -> Dictionary:
	var aggro := 0.25
	if need_rate >= 0.0:
		aggro = clampf((need_rate - 6.0) / 7.0, 0.0, 1.0)
	var weights := {}
	var names := ["defend", "drive", "straight", "pull", "hook", "cut", "sweep", "reverse_sweep", "loft"]
	for n in names:
		var s := suitability(n, length, x, kind)
		var w := pow(s, 3.0)
		match n:
			"defend":
				# a block is the safe shot: it is used when nothing else is on,
				# and a batter who has just come in plays it more than anyone
				w *= (0.46 - aggro * 0.32) * (1.20 - s * 0.30) * (1.0 + (1.0 - settle) * 1.5)
			"loft":
				# nobody opens with a big one: the aerial shot needs a look first
				w *= (0.16 + aggro * 1.30) * (0.30 + 0.70 * settle)
			"drive", "straight":
				w *= (1.55 + aggro * 0.75) * (0.78 + 0.22 * settle)
			"pull", "hook", "cut", "sweep", "reverse_sweep":
				w *= 1.15 + aggro * 0.5
		if n == "hook":
			w *= 0.4
		if n == "reverse_sweep":
			w *= 0.3
		weights[n] = w
	var total := 0.0
	for n in names:
		total += float(weights[n])
	var pick := "defend"
	var roll := rng.randf() * total
	for n in names:
		roll -= float(weights[n])
		if roll <= 0.0:
			pick = n
			break
	# a batter still feeling his way in mistimes more than a set one
	var sigma := clampf(0.125 - skill * 0.055, 0.03, 0.13) * (1.0 + (1.0 - settle) * 0.55) / clampf(diff, 0.6, 1.6)
	var err := rng.randfn(0.0, sigma)
	var aim := rng.randf_range(-0.7, 0.7)
	return {"shot": pick, "err": err, "aim": aim}


## Runs a batter should try for from a ball, knowing where it was hit and how
## fast a fielder gets there: an estimate the batting AI makes the moment the
## ball leaves the bat. Returns 0..3.
static func ai_run_plan(pos: Vector3, vel: Vector3, field_dist: float, fielder_speed: float, control: float) -> int:
	var pr := predict(pos, vel)
	var land: Vector3 = pr["bounce"]
	var flight_t := sqrt(maxf(2.0 * maxf(pos.y, 0.0) / G, 0.0))
	# a ball that drops near a fielder is a quick single at best
	var t_field := flight_t + maxf(field_dist - 2.0, 0.0) / maxf(fielder_speed, 1.0)
	var dist := float(pr["rest_dist"])
	if t_field > 5.2 and dist > 40.0:
		return 3
	if t_field > 3.6 and dist > 24.0:
		return 2
	if t_field > 1.5 or dist > 14.0:
		return 1
	if control > 0.9 and t_field > 1.0:
		return 1
	return 0
