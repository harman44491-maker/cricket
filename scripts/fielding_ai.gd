extends RefCounted
class_name FieldingAI
## Fielder chase and throw maths. Pure functions, so a headless test can call them.

const BACKUP_FRACTION := 0.35
## a fit fielder covers about 6.5 m/s in a chase, with a short reaction time
const CHASE_SPEED := 6.6
const REACTION := 0.22
## the keeper stands back to pace and up to the stumps to spin
const KEEPER_UP_Z := 11.1
const KEEPER_BACK_Z := 13.6


## Indices of the closest fielders, nearest first.
static func nearest_indices(positions: Array, ball_pos: Vector3, count: int = 2) -> Array:
	var pairs: Array = []
	for i in positions.size():
		var p: Vector3 = positions[i]
		pairs.append([Vector2(p.x - ball_pos.x, p.z - ball_pos.z).length(), i])
	pairs.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for k in min(count, pairs.size()):
		out.append(int(pairs[k][1]))
	return out


## Point a fielder runs to so the moving ball meets the hands, not the tail.
static func lead_point(ball_pos: Vector3, vel: Vector3, lead: float = 0.45) -> Vector3:
	return Vector3(ball_pos.x + vel.x * lead, 0.0, ball_pos.z + vel.z * lead)


## Where to run so the ball is met as soon as possible. The fielder starts at
## `from`, the ball is at `pos` with velocity `vel` (ground level, metres and
## m/s). Looks a few seconds ahead along the ball's path and picks the first
## point the fielder can reach. Returns {point, time} where time is how long
## the ball would take to get there, or -1 when it cannot be reached.
static func intercept_point(from: Vector3, pos: Vector3, vel: Vector3, speed: float = CHASE_SPEED, max_t: float = 5.0) -> Dictionary:
	var p := Vector3(pos.x, 0.0, pos.z)
	var v := Vector3(vel.x, 0.0, vel.z)
	var f := Vector3(from.x, 0.0, from.z)
	var best := {"point": p, "time": -1.0}
	var t := 0.0
	var dt := 0.08
	while t < max_t:
		var run_t := REACTION + f.distance_to(p) / maxf(speed, 1.0)
		if run_t <= t + 0.12:
			return {"point": p, "time": t}
		# the ball slows down on the grass
		var sp := v.length()
		if sp > 0.01:
			var k := maxf(0.0, sp - (0.62 + 0.035 * sp) * dt) / sp
			v *= k
		p += v * dt
		t += dt
		best = {"point": p, "time": -1.0}
		if Vector2(p.x, p.z).length() > 90.0:
			break
	# out of reach: run to where it will stop
	return best


## Time a fielder needs to gather the ball, from standing, `dist` metres away.
static func gather_time(dist: float, ball_speed: float, speed: float = CHASE_SPEED) -> float:
	var chase := REACTION + dist / maxf(speed, 1.0)
	# stopping and picking up a fast ball takes a moment longer
	var gather := 0.25 + clampf(ball_speed / 60.0, 0.0, 0.3)
	return chase + gather


## Point between ball and stumps, to cut off a throw that goes wide.
static func backup_point(ball_pos: Vector3, target: Vector3) -> Vector3:
	return target.lerp(Vector3(ball_pos.x, 0.0, ball_pos.z), BACKUP_FRACTION)


## Nearest stump end is the end to throw at.
static func throw_target(ball_pos: Vector3, ends: Array) -> Vector3:
	var best := Vector3.ZERO
	var best_d := 1e9
	for e in ends:
		var v: Vector3 = e
		var d := Vector2(v.x - ball_pos.x, v.z - ball_pos.z).length()
		if d < best_d:
			best_d = d
			best = v
	return best


## 1.0 means the throw hits the stumps. A long throw from a weak arm scores lower.
static func throw_quality(from: Vector3, target: Vector3, skill: float) -> float:
	var d := Vector2(target.x - from.x, target.z - from.z).length()
	return clampf(clampf(skill, 0.0, 1.0) + 0.17 - d / 135.0, 0.0, 1.0)


## Any fielder can throw. A weak bowler is still a fair outfielder.
static func fielder_skill(bowl_rating: float) -> float:
	return clampf(0.55 + 0.35 * clampf(bowl_rating / 100.0, 0.0, 1.0), 0.0, 1.0)


## A bad throw costs one extra run.
static func overthrow_extra(quality: float) -> int:
	return 1 if quality < 0.3 else 0


## The chance that a direct throw hits the stumps when the fielder has a clear
## sight of them: good arms hit from 25 m, nobody is certain from the rope.
static func direct_hit_chance(quality: float, dist: float, skill: float) -> float:
	if quality < 0.45:
		return 0.0
	var c := 0.30 + 0.34 * (quality - 0.5) - clampf((dist - 20.0) / 30.0, 0.0, 0.6) + 0.09 * clampf(skill, 0.0, 1.0)
	return clampf(c, 0.05, 0.55)


## Only a throw that hits the stumps can run a batter out. A long, fast throw
## is the best chance, but it stays a chance, so most throws are safe.
## A run-out needs three things: the throw is on target, the batter is short of
## the crease by the time the ball arrives, and the bails come off.
static func runout_chance(quality: float, dist: float, skill: float) -> float:
	if quality < 0.5:
		return 0.0
	# a close throw is the one that catches a batter short; from the rope the
	# ball takes so long that the batter is home
	var c := 0.16 + 0.22 * (quality - 0.5) + 0.08 * clampf(skill, 0.0, 1.0) - clampf((dist - 20.0) / 30.0, 0.0, 0.3)
	return clampf(c, 0.0, 0.28)


## How far past the popping crease a batter has to be to be "in". The crease is
## 1.22 m in front of the stumps; a batter grounds bat or body behind it.
static func batter_in(stump_end: Vector3, batter_pos: Vector3, depth: float = 1.22) -> bool:
	var dz := batter_pos.z - stump_end.z
	return absf(dz) <= depth + 0.25


## How short a batter is of the crease they are running to (0 = home).
static func shortfall(stump_end: Vector3, batter_pos: Vector3, depth: float = 1.22) -> float:
	var dz := absf(batter_pos.z - stump_end.z) - depth
	return maxf(dz, 0.0)


## How far a fielder can stretch the hands. A better fielder reaches further.
static func catch_reach(skill: float) -> float:
	return clampf(1.0 + 0.5 * clampf(skill, 0.0, 1.0), 1.0, 1.6)


## A ball above the shoulders needs a jump, so the reach gets smaller as it rises.
static func catch_in_reach(dist: float, height: float, skill: float) -> bool:
	var r := catch_reach(skill)
	if height > 2.2:
		r *= clampf(1.0 - (height - 2.2) / 1.3, 0.0, 1.0)
	return dist <= r


## Every catch carries a small risk. A fast ball at full stretch is the hardest.
static func catch_drop_chance(dist: float, speed: float, skill: float) -> float:
	var reach := catch_reach(skill)
	var hard := clampf(dist / (reach * 1.5), 0.0, 1.0)
	var pace := clampf((speed - 8.0) / 26.0, 0.0, 1.0)
	var c := 0.035 + 0.22 * hard * hard + 0.3 * pace * pace - 0.14 * clampf(skill, 0.0, 1.0)
	return clampf(c, 0.01, 0.40)


## Time the ball needs to fly to the stumps. About 28 metres per second, a
## hard flat throw.
static func throw_duration(dist: float) -> float:
	return clampf(dist / 28.0, 0.25, 1.15)


## Point on the throw path. u = 0 is the hand, u = 1 is the stumps.
static func throw_flight_pos(from: Vector3, to: Vector3, u: float, arc: float = 1.5) -> Vector3:
	var t := clampf(u, 0.0, 1.0)
	var p := from.lerp(to, t)
	# a throw is a flat arc: it rises above both the hand and the stumps
	p.y += arc * sin(PI * t) * clampf(from.distance_to(to) / 30.0, 0.4, 1.2)
	return p


# ---------------------------------------------------------------- field settings

## Field settings in use, as (angle, radius) around the ground. angle is degrees
## from straight down the ground toward the bowler; +angle is the off side of a
## right-hand batter. Nine fielders; the keeper and the bowler are separate.
## Names follow cricket usage.
const PRESETS := {
	"attacking": {
		"label": "Attacking field",
		"note": "Catchers close in. Best with a new ball and a quick bowler.",
		"spots": [
			{"name": "Slip", "angle": 172.0, "radius": 13.0},
			{"name": "Gully", "angle": 152.0, "radius": 17.0},
			{"name": "Point", "angle": 104.0, "radius": 20.0},
			{"name": "Cover", "angle": 62.0, "radius": 25.0},
			{"name": "Mid Off", "angle": 16.0, "radius": 23.0},
			{"name": "Mid On", "angle": -14.0, "radius": 23.0},
			{"name": "Midwicket", "angle": -66.0, "radius": 25.0},
			{"name": "Square Leg", "angle": -104.0, "radius": 24.0},
			{"name": "Fine Leg", "angle": -143.0, "radius": 48.0},
		],
	},
	"balanced": {
		"label": "Balanced field",
		"note": "A ring of fielders inside the circle with two on the fence.",
		"spots": [
			{"name": "Slip", "angle": 174.0, "radius": 15.0},
			{"name": "Third Man", "angle": 145.0, "radius": 50.0},
			{"name": "Point", "angle": 104.0, "radius": 26.0},
			{"name": "Cover", "angle": 64.0, "radius": 26.0},
			{"name": "Mid Off", "angle": 16.0, "radius": 24.0},
			{"name": "Mid On", "angle": -14.0, "radius": 24.0},
			{"name": "Midwicket", "angle": -68.0, "radius": 27.0},
			{"name": "Square Leg", "angle": -106.0, "radius": 28.0},
			{"name": "Fine Leg", "angle": -142.0, "radius": 50.0},
		],
	},
	"defensive": {
		"label": "Defensive field",
		"note": "Riders on the boundary. Saves fours, gives away singles.",
		"spots": [
			{"name": "Third Man", "angle": 146.0, "radius": 54.0},
			{"name": "Deep Point", "angle": 104.0, "radius": 55.0},
			{"name": "Deep Cover", "angle": 58.0, "radius": 55.0},
			{"name": "Long Off", "angle": 22.0, "radius": 54.0},
			{"name": "Long On", "angle": -22.0, "radius": 54.0},
			{"name": "Deep Midwicket", "angle": -62.0, "radius": 55.0},
			{"name": "Deep Square Leg", "angle": -104.0, "radius": 55.0},
			{"name": "Fine Leg", "angle": -143.0, "radius": 53.0},
			{"name": "Extra Cover", "angle": 44.0, "radius": 27.0},
		],
	},
	"spin_attacking": {
		"label": "Spin - attacking",
		"note": "Close catchers round the bat for the spinners.",
		"spots": [
			{"name": "Slip", "angle": 172.0, "radius": 13.0},
			{"name": "Silly Point", "angle": 128.0, "radius": 15.0},
			{"name": "Point", "angle": 98.0, "radius": 22.0},
			{"name": "Cover", "angle": 60.0, "radius": 26.0},
			{"name": "Mid Off", "angle": 14.0, "radius": 24.0},
			{"name": "Mid On", "angle": -12.0, "radius": 22.0},
			{"name": "Short Leg", "angle": -112.0, "radius": 13.0},
			{"name": "Deep Midwicket", "angle": -66.0, "radius": 54.0},
			{"name": "Deep Square Leg", "angle": -102.0, "radius": 54.0},
		],
	},
	"spin_defensive": {
		"label": "Spin - defensive",
		"note": "Men back on the leg-side fence to the spin.",
		"spots": [
			{"name": "Deep Point", "angle": 102.0, "radius": 54.0},
			{"name": "Deep Cover", "angle": 56.0, "radius": 55.0},
			{"name": "Long Off", "angle": 20.0, "radius": 54.0},
			{"name": "Long On", "angle": -22.0, "radius": 54.0},
			{"name": "Deep Midwicket", "angle": -60.0, "radius": 55.0},
			{"name": "Deep Square Leg", "angle": -100.0, "radius": 55.0},
			{"name": "Deep Fine Leg", "angle": -140.0, "radius": 54.0},
			{"name": "Point", "angle": 96.0, "radius": 25.0},
			{"name": "Midwicket", "angle": -56.0, "radius": 26.0},
		],
	},
	"powerplay": {
		"label": "Powerplay field",
		"note": "Only two men are allowed outside the circle.",
		"spots": [
			{"name": "Slip", "angle": 173.0, "radius": 15.0},
			{"name": "Point", "angle": 104.0, "radius": 25.0},
			{"name": "Cover", "angle": 66.0, "radius": 26.0},
			{"name": "Mid Off", "angle": 16.0, "radius": 24.0},
			{"name": "Mid On", "angle": -14.0, "radius": 24.0},
			{"name": "Midwicket", "angle": -66.0, "radius": 26.0},
			{"name": "Square Leg", "angle": -104.0, "radius": 25.0},
			{"name": "Fine Leg", "angle": -140.0, "radius": 50.0},
			{"name": "Third Man", "angle": 143.0, "radius": 50.0},
		],
	},
}

const PRESET_ORDER := ["powerplay", "attacking", "balanced", "defensive", "spin_attacking", "spin_defensive"]


## Ground position of a fielding spot.
static func spot_pos(spot: Dictionary) -> Vector3:
	var a := deg_to_rad(float(spot["angle"]))
	var r := float(spot["radius"])
	return Vector3(sin(a) * r, 0.0, -cos(a) * r)


## Number of the nine fielders standing outside the circle in a preset.
static func outside_circle(key: String) -> int:
	var n := 0
	for s in PRESETS[key]["spots"]:
		if float(s["radius"]) > CricketLaws.CIRCLE_R + 0.01:
			n += 1
	return n


## Makes a preset obey the fielding restriction: if it has too many men
## outside, the furthest ones walk in to the circle. Returns new spots.
static func legalise(key: String, restriction: String) -> Array:
	var limit := CricketLaws.max_outside_circle(restriction)
	var spots: Array = []
	for s in PRESETS[key]["spots"]:
		spots.append(s.duplicate())
	var outside: Array = []
	for i in spots.size():
		if float(spots[i]["radius"]) > CricketLaws.CIRCLE_R + 0.01:
			outside.append([float(spots[i]["radius"]), i])
	outside.sort_custom(func(a, b): return a[0] > b[0])
	while outside.size() > limit:
		var i: int = int(outside.pop_front()[1])
		spots[i]["radius"] = CricketLaws.CIRCLE_R - 1.5
		spots[i]["name"] = _inner_name(float(spots[i]["angle"]), String(spots[i]["name"]))
	return spots


## Name of a fielder who has walked in to the ring.
static func _inner_name(angle: float, old: String) -> String:
	if angle > 130.0:
		return "Backward Point"
	if angle > 80.0:
		return "Point"
	if angle > 35.0:
		return "Cover"
	if angle > 0.0:
		return "Mid Off"
	if angle > -40.0:
		return "Mid On"
	if angle > -88.0:
		return "Midwicket"
	if angle > -125.0:
		return "Square Leg"
	return "Short Fine Leg"


## The field the bowling AI (or the default) should set for this situation.
## spinner: the bowler is a spinner. restriction: CricketLaws.restriction_for().
## pressure: 0..1 how hard the batting side is coming on.
static func suggest(spinner: bool, restriction: String, pressure: float) -> String:
	if restriction == "powerplay":
		return "powerplay"
	if spinner:
		if pressure > 0.6 or restriction == "death":
			return "spin_defensive"
		return "spin_attacking"
	if pressure > 0.6 or restriction == "death":
		return "defensive"
	if restriction == "middle" and pressure < 0.25:
		return "attacking"
	return "balanced"
