extends Node3D
class_name PlayerActor
## A playable / AI cricketer: detailed model + animation player + movement helpers.

var rig: Node3D
var anim: AnimationPlayer
var kind: String = "fielder"
var kit: Dictionary = {}
var player_data: Dictionary = {}
var team: String = ""
var is_bowler: bool = false
var bat: Node3D
var hand: BoneAttachment3D
## bat path file: one clip per shot that moves the bat in the two hands
var bat_ap: AnimationPlayer
var bat_model: Node3D
var hand_mount: Node3D
var track_bat: Node3D
var bat_fit_pos := Vector3.ZERO

var skel_node: Skeleton3D
var feet: Array[int] = []
var speed: float = 6.0
var p_skin: Color = CharacterBuilder.M_SKIN
var facing: Vector3 = Vector3(0, 0, -1)

const GLB_PATH := "res://assets/players/player_cricket_anim.glb"
const BAT_PATH := "res://assets/players/cricket_bat.glb"
const BAT_TRACK := "res://assets/players/bat_track.glb"
const TARGET_HEIGHT := 1.85
## real bat: 0.56 m blade + 0.285 m handle
const BAT_LENGTH := 0.845


func setup(p_kind: String, p_kit: Dictionary, player: Dictionary = {}, p_scale: float = 1.0, skin: Color = CharacterBuilder.M_SKIN, detail: bool = true) -> void:
	kind = p_kind
	kit = p_kit
	player_data = player
	p_skin = skin
	name = "Player_" + str(player.get("name", p_kind)).replace(" ", "")
	var made := _build_human(p_scale)
	if made.is_empty():
		# fallback: the built-in body, if the model file is missing
		rig = CharacterBuilder.build(p_kind, p_kit, skin, p_scale, detail)
		rig.name = "root"
		add_child(rig)
		anim = AnimationLib.build(self)
		if rig.has_meta("bat"):
			bat = rig.get_meta("bat")
			bat.visible = p_kind == "batsman"
	else:
		rig = made["body"]
		anim = made["anim"]
	play("idle", 0.0)


## Human model from the imported file, sized to a real player and placed on
## the ground facing the way the game expects (-z).
func _build_human(p_scale: float) -> Dictionary:
	if not ResourceLoader.exists(GLB_PATH):
		return {}
	var ps: PackedScene = load(GLB_PATH)
	if ps == null:
		return {}
	var body: Node3D = ps.instantiate()
	body.name = "body"
	add_child(body)
	var skel: Skeleton3D = null
	for s in body.find_children("*", "Skeleton3D", true, false):
		skel = s
		break
	if skel == null:
		body.queue_free()
		return {}
	# the clips that came with the file are the real actions: keep that player
	var src_ap: AnimationPlayer = null
	for old in body.find_children("*", "AnimationPlayer", true, false):
		src_ap = old
	if src_ap:
		src_ap.stop()
	var box := _mesh_bounds(body)
	var h: float = maxf(box.size.y, 0.01)
	var f: float = TARGET_HEIGHT * p_scale / h
	body.scale = Vector3.ONE * f
	var center := box.position + box.size * 0.5
	body.position = Vector3(-center.x * f, -box.position.y * f, -center.z * f)
	body.rotation.y = PI
	skel_node = skel
	for b in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		var bi := skel.find_bone(b)
		if bi >= 0:
			feet.append(bi)
	hand = BoneAttachment3D.new()
	hand.name = "HandR"
	skel.add_child(hand)
	hand.bone_name = GlbAnim.BONE["wrist_R"]
	_apply_kit(body)
	_apply_look(body)
	_make_bat(body, f)
	var ap := GlbAnim.use_model_anim(self, skel, src_ap, f)
	ap.play("stance", 0.0)
	ap.advance(0.0)
	ap.stop()
	return {"body": body, "anim": ap}


## The bat is a model file of its own. Only a batsman holds one.
## It sits on the bat path in the six batting clips, and in the right hand in
## every other clip (run, appeal, dive ...), so it never vanishes.
func _make_bat(body: Node3D, f: float) -> void:
	if kind != "batsman":
		return
	bat_model = _load_bat_model()
	if bat_model == null:
		push_warning("bat model missing: " + BAT_PATH)
		return
	hand_mount = Node3D.new()
	hand_mount.name = "BatHand"
	hand.add_child(hand_mount)
	hand_mount.scale = Vector3.ONE / maxf(f, 0.01)
	# the wrist axis is not the grip axis, so the bat is turned in the hand
	hand_mount.rotation = Vector3(PI * 0.5, 0, 0)
	hand_mount.add_child(bat_model)
	_fit_bat(bat_model)
	bat = hand_mount
	_make_bat_track(body, f)


## Adds the bat path file. If it is missing, the hand grip stays.
func _make_bat_track(body: Node3D, f: float) -> bool:
	if not ResourceLoader.exists(BAT_TRACK):
		return false
	var ps: PackedScene = load(BAT_TRACK)
	if ps == null:
		return false
	var tr: Node3D = ps.instantiate()
	tr.name = "BatRig"
	body.add_child(tr)
	tr.scale = Vector3.ONE / maxf(f, 0.01)
	track_bat = tr.get_node_or_null("Bat")
	bat_ap = null
	for ap in tr.find_children("*", "AnimationPlayer", true, false):
		bat_ap = ap
		break
	if track_bat == null or bat_ap == null:
		push_warning("bat track file has no Bat node or player")
		tr.queue_free()
		return false
	# the two short clips loop, the shots do not
	for clip in ["idle", "stance"]:
		if bat_ap.has_animation(clip):
			bat_ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	return true


## Moves the bat onto the track node (true) or into the hand (false).
func _attach_bat(on_track: bool) -> void:
	var target: Node3D = track_bat if on_track else hand_mount
	if target == null:
		return
	if bat_model.get_parent() != target:
		bat_model.reparent(target, false)
	bat_model.position = Vector3.ZERO if on_track else bat_fit_pos
	bat_model.rotation.y = 0.0 if on_track else deg_to_rad(45.0)
	bat = target
	bat.visible = true


## Loads the bat file. The scene root is the model itself.
func _load_bat_model() -> Node3D:
	if not ResourceLoader.exists(BAT_PATH):
		return null
	var ps: PackedScene = load(BAT_PATH)
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.name = "BatModel"
	return n


## Sizes the bat to a real bat and puts its grip top at the mount origin.
func _fit_bat(model: Node3D) -> void:
	var box := _local_bounds(model)
	if box.size.y < 0.001:
		push_warning("bat model has no size")
		return
	var s := BAT_LENGTH / box.size.y
	model.scale = Vector3.ONE * s
	model.rotation.y = deg_to_rad(45.0)
	# the origin of the file is the grip top, so the top goes to the hand
	var center := box.position + Vector3(box.size.x * 0.5, box.size.y, box.size.z * 0.5)
	bat_fit_pos = -center * s
	model.position = bat_fit_pos


## Size of the model in its own units, not in the scaled body's units.
func _local_bounds(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv: Transform3D = model.global_transform.affine_inverse()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var b: AABB = (inv * m.global_transform) * m.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


## Only the batsman wears the helmet. Skin and hair get a per-player tint, so
## the eleven players do not look the same.
func _apply_look(body: Node3D) -> void:
	var is_bat := kind == "batsman"
	var h := float(abs(str(player_data.get("name", "")).hash()) % 42) / 100.0
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		match str(m.name):
			"Helmet", "Pad_Left", "Pad_Right", "Gear_Gloves":
				m.visible = is_bat
			"Player_Body":
				var skin_tint := Color(
					p_skin.r / CharacterBuilder.M_SKIN.r,
					p_skin.g / CharacterBuilder.M_SKIN.g,
					p_skin.b / CharacterBuilder.M_SKIN.b)
				_tint_mesh(m, skin_tint, 0.72)
			"Player_Hair":
				var hair := 0.78 + h * 0.6
				_tint_mesh(m, Color(hair, hair * 0.98, hair * 0.95), 0.62)


## Puts a colour tint over a mesh and keeps its texture.
func _tint_mesh(m: MeshInstance3D, tint: Color, rough: float) -> void:
	var sh: Shader = load("res://shaders/skin_tint.gdshader")
	if sh == null:
		return
	var tex: Texture2D = null
	var old = m.get_active_material(0)
	if old is BaseMaterial3D and old.albedo_texture != null:
		tex = old.albedo_texture
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if tex != null:
		sm.set_shader_parameter("tex", tex)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("roughness_value", rough)
	m.set_surface_override_material(0, sm)


## Team colours on the imported body: shirt and pants change, skin stays.
func _apply_kit(body: Node3D) -> void:
	var sh: Shader = load("res://shaders/kit_tint.gdshader")
	if sh == null:
		return
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		# skin, hair, pads and shoes keep their own look; only the kit is tinted
		if not m.name.begins_with("Kit"):
			continue
		var tex: Texture2D = null
		var old = m.get_active_material(0)
		if old is BaseMaterial3D and old.albedo_texture != null:
			tex = old.albedo_texture
		var sm := ShaderMaterial.new()
		sm.shader = sh
		if tex != null:
			sm.set_shader_parameter("tex", tex)
		sm.set_shader_parameter("shirt", kit.get("shirt", Color(0.12, 0.32, 0.72)))
		sm.set_shader_parameter("pants", kit.get("pants", Color(0.1, 0.22, 0.5)))
		sm.set_shader_parameter("trim", kit.get("trim", Color(0.98, 0.55, 0.12)))
		m.set_surface_override_material(0, sm)


func _mesh_bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var b: AABB = m.global_transform * m.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


## Keeps the lowest foot on the ground: the imported clips lift the body.
func _process(_d: float) -> void:
	_keep_bat_in_sync()
	if skel_node == null or feet.is_empty() or rig == null:
		return
	var low := INF
	for b in feet:
		var p: Vector3 = skel_node.global_transform * skel_node.get_bone_global_pose(b).origin
		low = minf(low, p.y)
	if low == INF:
		return
	var ground := global_position.y
	var fix := ground - low
	if absf(fix) < 0.004:
		return
	rig.position.y = lerpf(rig.position.y, rig.position.y + fix, 0.5)


func play(clip: String, blend: float = 0.18) -> void:
	if anim == null:
		return
	if anim.current_animation == clip and anim.is_playing():
		return
	# the real running clip is a slow jog; speed it up so the stride matches a
	# sprint between the wickets. other clips play at normal speed.
	if clip in ["run", "runup"]:
		anim.speed_scale = 5.0
	else:
		anim.speed_scale = 1.0
	anim.play(clip, blend)
	# the bat follows its own path file, with the same blend and speed
	if bat_ap != null:
		if bat_ap.has_animation(clip):
			_attach_bat(true)
			bat_ap.speed_scale = anim.speed_scale
			bat_ap.play(clip, blend)
		else:
			bat_ap.stop()
			_attach_bat(false)


## The bat track must stay on the same time as the body animation.
func _keep_bat_in_sync() -> void:
	if bat_ap == null or anim == null:
		return
	if bat_ap.current_animation == "":
		return
	if bat_ap.current_animation != anim.current_animation:
		return
	bat_ap.seek(anim.current_animation_position, true)


func current_clip() -> String:
	return anim.current_animation if anim else ""


func is_playing_oneshot() -> bool:
	if anim == null:
		return false
	var looped := ["idle", "stance", "walk", "run", "runup", "keeper_crouch", "sit"]
	return anim.is_playing() and not (anim.current_animation in looped)


## The right wrist node: the hand that holds the ball or the bat.
func hand_r() -> Node3D:
	if hand:
		return hand
	if rig and rig.has_meta("hand_r"):
		return rig.get_meta("hand_r")
	return null


func set_bat_visible(v: bool) -> void:
	if bat:
		bat.visible = v


func face_point(target: Vector3, instant: bool = false) -> void:
	var d := target - global_position
	d.y = 0
	if d.length() < 0.01:
		return
	facing = d.normalized()
	var target_yaw := atan2(facing.x, facing.z)
	if instant:
		rotation.y = target_yaw
	else:
		rotation.y = lerp_angle(rotation.y, target_yaw, 0.25)


func walk_to(target: Vector3, delta: float, run: bool = false, avoid_radius: float = 0.0, pace: float = -1.0) -> bool:
	var to := target - global_position
	to.y = 0
	var dist := to.length()
	if dist < 0.12:
		return true
	var dir := to / dist
	# pace > 0 overrides the default, so running between the wickets can be a
	# realistic sprint (~6 m/s) instead of the fast fielding chase speed
	var spd := pace if pace > 0.0 else speed * (2.0 if run else 1.0)
	global_position += dir * minf(spd * delta, dist)
	# the imported model is turned PI, so the yaw is shifted by PI to face the move
	var target_yaw := atan2(dir.x, dir.z) + PI
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 9.0))
	if anim and not is_playing_oneshot():
		play("run" if run else "walk", 0.2)
	return false


func idle() -> void:
	if anim and not is_playing_oneshot():
		play("idle", 0.25)


func celebrate() -> void:
	play("celebrate", 0.15)


func recharge_animation() -> void:
	play("idle", 0.3)
