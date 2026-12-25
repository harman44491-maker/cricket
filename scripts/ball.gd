extends Node3D
class_name CricketBall
## Deterministic ball: gravity, air drag, swing/spin, pitch bounce and stop.
## Manual integration keeps the batting timing readable and repeatable.

const RADIUS := 0.036
const GRAVITY := 9.81

var velocity := Vector3.ZERO
var active := false
var grounded := false
var bounce_count := 0
var launch_origin := Vector3.ZERO
var last_bounce := Vector3.ZERO
var spin := 0.0
var swing := 0.0
var hit_by_bat := false
var caught := false
var max_speed := 0.0
var travel_start := Vector3.ZERO

var mesh: MeshInstance3D
var trail: MeshInstance3D
var _trail_mat: StandardMaterial3D


func _ready() -> void:
	var m := SphereMesh.new()
	m.radius = RADIUS
	m.height = RADIUS * 2.0
	m.radial_segments = 24
	m.rings = 12
	mesh = MeshInstance3D.new()
	mesh.mesh = m
	# slightly larger on screen so the ball is clearly seen as a ball,
	# not confused with the bat; physics still uses RADIUS
	mesh.scale = Vector3.ONE * 1.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.08, 0.07)
	mat.roughness = 0.32
	mat.metallic = 0.05
	mat.rim_enabled = true
	mat.rim = 0.4
	mesh.material_override = mat
	add_child(mesh)
	# seam
	var seam := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = RADIUS * 0.985
	torus.outer_radius = RADIUS * 1.005
	torus.rings = 24
	torus.ring_segments = 6
	seam.mesh = torus
	var seam_mat := StandardMaterial3D.new()
	seam_mat.albedo_color = Color(0.92, 0.9, 0.85)
	seam_mat.roughness = 0.7
	seam.material_override = seam_mat
	seam.rotation_degrees = Vector3(20, 0, 15)
	mesh.add_child(seam)
	# motion trail
	trail = MeshInstance3D.new()
	var ribbon := RibbonTrailMesh.new()
	ribbon.size = 0.05
	ribbon.sections = 8
	ribbon.section_segments = 4
	ribbon.section_length = 0.09
	var trail_curve := Curve.new()
	trail_curve.add_point(Vector2(0.0, 1.0))
	trail_curve.add_point(Vector2(1.0, 0.2))
	ribbon.curve = trail_curve
	trail.mesh = ribbon
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.albedo_color = Color(1.0, 0.85, 0.4, 0.0)
	trail.material_override = _trail_mat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	visible = false


func reset_ball(at: Vector3 = Vector3(0.35, 0.08, -6.0)) -> void:
	position = at
	velocity = Vector3.ZERO
	active = false
	grounded = false
	bounce_count = 0
	hit_by_bat = false
	caught = false
	max_speed = 0.0
	visible = false
	_trail_mat.albedo_color.a = 0.0


func launch(from: Vector3, vel: Vector3, with_trail: bool = true) -> void:
	position = from
	velocity = vel
	active = true
	grounded = false
	bounce_count = 0
	hit_by_bat = false
	caught = false
	visible = true
	max_speed = vel.length()
	travel_start = from
	launch_origin = from
	if with_trail:
		_trail_mat.albedo_color.a = 0.55
	else:
		_trail_mat.albedo_color.a = 0.0


func stop() -> void:
	active = false
	velocity = Vector3.ZERO
	_trail_mat.albedo_color.a = 0.0


func speed_kmh() -> float:
	return velocity.length() * 3.6


func step(delta: float) -> void:
	if not active:
		return
	var steps := 3
	var dt := delta / steps
	for i in steps:
		_step(dt)
		if not active:
			break
	# seam spin visual
	mesh.rotate_x(-spin * dt * 2.0)
	# point the trail behind the ball, along its velocity
	if trail and velocity.length() > 0.5:
		trail.global_transform = Transform3D(Basis.looking_at(-velocity.normalized(), Vector3.UP), global_position)


func _step(dt: float) -> void:
	# forces: gravity, drag, swing (lateral), spin drift after bounce
	velocity.y -= GRAVITY * dt
	var drag := 0.0019 * velocity.length()
	velocity -= velocity.normalized() * drag * dt if velocity.length() > 0.1 else Vector3.ZERO
	if swing != 0.0:
		velocity.x += swing * dt
	position += velocity * dt

	# ground / pitch bounce
	if position.y <= RADIUS:
		position.y = RADIUS
		if velocity.y < -0.35:
			if bounce_count == 0:
				last_bounce = position
				AudioBank.play("ball_bounce", -6.0 + clampf(velocity.length(), 0.0, 20.0) * 0.25)
			velocity.y = -velocity.y * (0.56 if before_boundary() else 0.42)
			velocity.x *= 0.94
			velocity.z *= 0.96
			bounce_count += 1
			grounded = true
			if absf(velocity.y) < 0.4:
				velocity.y = 0.0
		else:
			velocity.y = 0.0
			grounded = true
			velocity.x *= 0.985
			velocity.z *= 0.985

	# stop rolling
	if grounded and velocity.length() < 0.45:
		velocity = Vector3(0, 0.0, 0)
		active = false
		_trail_mat.albedo_color.a = 0.0

	if position.y < -2.0:
		active = false


func before_boundary() -> bool:
	return Vector2(position.x, position.z).length() < StadiumBuilder.BOUNDARY_R


func distance_from_origin() -> float:
	return Vector2(position.x, position.z).length()


func predict_landing() -> Vector3:
	# simple ballistic prediction for fielder AI
	var p := position
	var v := velocity
	var y := p.y
	var t := 0.0
	while y > RADIUS and t < 6.0:
		t += 0.05
		v.y -= GRAVITY * 0.05
		y += v.y * 0.05
		p += v * 0.05
	return p
