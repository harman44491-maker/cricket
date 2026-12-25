extends Camera3D
class_name CameraRig
## Broadcast, batting, bowling, ball-tracking, shot, catch, run-out, boundary
## and cinematic cameras. The angles copy real cricket TV coverage, and the
## event cameras cut in close, so the viewer sees each piece of play clearly.

enum Mode { BROADCAST, BATTING, BOWLING, BALL_TRACK, SHOT, CATCH, RUNOUT, BOUNDARY, CINEMATIC }

var mode: int = Mode.BROADCAST
var ball: CricketBall
var shake_amount := 0.0
## debug: hold the camera where it is, for action pose shots
var freeze := false
var base_fov := 30.0
var smooth := 0.12
## The point the close event cameras watch: a fielder, the stumps, the rope.
var focus_pos := Vector3.ZERO
var _look := Vector3.ZERO
var _time := 0.0

const MODE_NAMES := [
	"BROADCAST", "BATTING", "BOWLING", "BALL TRACK", "SHOT",
	"CATCH", "RUN OUT", "BOUNDARY", "CINEMATIC",
]


func _ready() -> void:
	fov = base_fov
	current = true
	near = 0.08
	far = 900.0


func cycle_mode() -> int:
	mode = (mode + 1) % MODE_NAMES.size()
	return mode


func set_mode(m: int) -> void:
	mode = m


func shuffle(intensity: float = 0.5) -> void:
	shake_amount = maxf(shake_amount, intensity)


## Cut to a close camera on a point, the way a TV director cuts to the action.
func focus(m: int, point: Vector3) -> void:
	focus_pos = point
	set_mode(m)


func _ball_pos() -> Vector3:
	if ball and ball.visible:
		return ball.position
	return Vector3.ZERO


func _process(delta: float) -> void:
	if freeze:
		return
	_time += delta
	var goal_pos := global_position
	var goal_look := _look
	var goal_fov := base_fov
	var goal_smooth := smooth
	match mode:
		Mode.BROADCAST:
			# TV "straight" camera: high behind the bowler, long lens.
			# It pans with the ball instead of moving, the way a real camera does.
			var bp := _ball_pos()
			var pan := clampf(bp.x * 0.55, -7.0, 7.0)
			var push := clampf(bp.z * 0.22, -3.0, 9.0)
			goal_pos = Vector3(0.9, 7.4, -22.5)
			goal_look = Vector3(0.1 + pan, 1.1, 3.0 + push)
			goal_fov = 27.0
			goal_smooth = 0.22
		Mode.BATTING:
			# Batter's eye view, over the off shoulder so the pitch stays clear.
			goal_pos = Vector3(2.1, 2.2, 13.3)
			goal_look = Vector3(0.1, 1.0, -6.0)
			goal_fov = 50.0
			goal_smooth = 0.1
		Mode.BOWLING:
			# From the bowler's side, part way down the pitch: the batter faces
			# the camera and the ball comes toward it, like a bowler-side view.
			goal_pos = Vector3(-2.35, 2.05, 3.4)
			goal_look = Vector3(0.5, 1.15, 10.0)
			goal_fov = 44.0
			goal_smooth = 0.14
		Mode.BALL_TRACK:
			# Chase camera: stays behind the ball and leads the look a little.
			if ball and ball.active:
				var v := ball.velocity
				var back := Vector3(-v.x, 0.0, -v.z)
				if back.length() < 0.5:
					back = Vector3(0, 0, -1)
				back = back.normalized() * 4.2
				goal_pos = ball.position + back + Vector3(0, 2.0, 0)
				goal_look = ball.position + v * 0.10
				goal_fov = 40.0
				goal_smooth = 0.05
			else:
				goal_pos = Vector3(0.3, 3.2, -16.0)
				goal_look = Vector3.ZERO
				goal_fov = 40.0
		Mode.SHOT:
			# Close behind the batter at stump height: the stroke and the ball path
			# are both in the frame, the way a TV low-camera replay shows a shot.
			var bp2 := _ball_pos()
			goal_pos = Vector3(1.5, 2.4, 14.6)
			# the look point stops at 5 m, so the batter and the field stay in frame
			# while a high ball still shows near the top of the shot
			goal_look = Vector3(bp2.x, clampf(bp2.y, 0.7, 5.0), bp2.z)
			goal_fov = 42.0
			goal_smooth = 0.09
		Mode.CATCH:
			# Close on the catcher as the ball comes down.
			var to_center := Vector3(-focus_pos.x, 0.0, -focus_pos.z)
			if to_center.length() < 0.5:
				to_center = Vector3(0, 0, 1)
			to_center = to_center.normalized()
			goal_pos = focus_pos + to_center * 3.4 + Vector3(0, 2.7, 0)
			goal_look = focus_pos + Vector3(0, 1.0, 0)
			goal_fov = 38.0
			goal_smooth = 0.07
		Mode.RUNOUT:
			# Close on the stumps for the throw and the dive.
			var s := focus_pos
			goal_pos = s + Vector3(2.3, 1.25, 1.7)
			goal_look = s + Vector3(0, 0.65, 0)
			goal_fov = 44.0
			goal_smooth = 0.07
		Mode.BOUNDARY:
			# Right at the rope, close on the ball, for a four or a six.
			var near_rope: Vector3 = ball.position if ball and ball.visible else focus_pos
			var flat := Vector2(near_rope.x, near_rope.z)
			if flat.length() > 12.0:
				var rope := flat.normalized()
				goal_pos = near_rope - Vector3(rope.x, 0.0, rope.y) * 3.5 + Vector3(0, 1.6, 0)
				goal_look = near_rope
				goal_fov = 46.0
				goal_smooth = 0.06
			else:
				# wide view from the rope when there is no ball to follow
				goal_pos = Vector3(0.0, 8.0, StadiumBuilder.BOUNDARY_R + 5.0)
				goal_look = Vector3(0, 1.2, 0)
				goal_fov = 26.0
				goal_smooth = 0.16
		Mode.CINEMATIC:
			# Low sideline camera, a slow drift for replays.
			var drift := sin(_time * 0.22) * 3.0
			goal_pos = Vector3(6.5 + drift, 1.05, -2.5)
			goal_look = Vector3(0.0, 1.35, 7.0)
			goal_fov = 34.0
			goal_smooth = 0.3
	if shake_amount > 0.001:
		var wind: float = goal_fov / 40.0
		goal_pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_amount * 0.15 * wind
		shake_amount = maxf(0.0, shake_amount - delta * 2.5)
	var t := 1.0 - pow(0.001, delta / maxf(goal_smooth, 0.01))
	global_position = global_position.lerp(goal_pos, clampf(t, 0.0, 1.0))
	_look = _look.lerp(goal_look, clampf(t, 0.0, 1.0))
	if _look.distance_to(global_position) > 0.2:
		look_at(_look, Vector3.UP)
	fov = lerpf(fov, goal_fov, clampf(t, 0.0, 1.0))
