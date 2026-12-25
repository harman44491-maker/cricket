extends RefCounted
class_name FieldingAI
## Fielder chase and throw maths. Pure functions, so a headless test can call them.

const BACKUP_FRACTION := 0.35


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
	return clampf(clampf(skill, 0.0, 1.0) + 0.15 - d / 120.0, 0.0, 1.0)


## Any fielder can throw. A weak bowler is still a fair outfielder.
static func fielder_skill(bowl_rating: float) -> float:
	return clampf(0.55 + 0.35 * clampf(bowl_rating / 100.0, 0.0, 1.0), 0.0, 1.0)


## A bad throw costs one extra run.
static func overthrow_extra(quality: float) -> int:
	return 1 if quality < 0.35 else 0


## Only a throw that hits the stumps can run a batter out. A long, fast throw
## is the best chance, but it stays a chance, so most throws are safe.
static func runout_chance(quality: float, dist: float, skill: float) -> float:
	if quality < 0.5:
		return 0.0
	var c := 0.05 + 0.3 * (quality - 0.5) + dist / 250.0 + 0.1 * clampf(skill, 0.0, 1.0)
	return clampf(c, 0.0, 0.45)


## How far a fielder can stretch the hands. A better fielder reaches further.
static func catch_reach(skill: float) -> float:
	return clampf(0.9 + 0.5 * clampf(skill, 0.0, 1.0), 0.9, 1.5)


## A ball above the shoulders needs a jump, so the reach gets smaller as it rises.
static func catch_in_reach(dist: float, height: float, skill: float) -> bool:
	var r := catch_reach(skill)
	if height > 2.1:
		r *= clampf(1.0 - (height - 2.1) / 1.2, 0.0, 1.0)
	return dist <= r


## Every catch carries a small risk. A fast ball at full stretch is the hardest.
static func catch_drop_chance(dist: float, speed: float, skill: float) -> float:
	var reach := catch_reach(skill)
	var hard := clampf(dist / (reach * 1.6), 0.0, 1.0)
	var pace := clampf(speed / 35.0, 0.0, 1.0)
	var c := 0.03 + 0.25 * hard + 0.25 * pace - 0.2 * clampf(skill, 0.0, 1.0)
	return clampf(c, 0.0, 0.4)


## Time the ball needs to fly to the stumps. About 26 metres per second.
static func throw_duration(dist: float) -> float:
	return clampf(dist / 26.0, 0.25, 1.2)


## Point on the throw path. u = 0 is the hand, u = 1 is the stumps.
static func throw_flight_pos(from: Vector3, to: Vector3, u: float, arc: float = 1.2) -> Vector3:
	var t := clampf(u, 0.0, 1.0)
	var p := from.lerp(to, t)
	p.y += arc * sin(PI * t)
	return p
