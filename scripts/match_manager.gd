extends Node3D
class_name MatchManager
## The playable match: bowling, batting, fielding AI, cameras, rules and HUD.

enum St { INTRO, AIM, RUNUP, RELEASE, FLIGHT, INPLAY, DEAD, BREAK, SUMMARY, THROW }

const BAT_Z := 9.5
const BAT_POS := Vector3(0.55, 0.86, 9.55)
const STRIKER_SPOT := Vector3(0.55, 0.0, 10.06)
const NONSTRIKER_SPOT := Vector3(-0.55, 0.0, -10.06)
const BOWLER_START := Vector3(-0.45, 0.0, -15.6)
const BOWLER_CREASE := Vector3(-0.42, 0.0, -11.35)
const KEEPER_SPOT := Vector3(0.0, 0.0, 13.4)
const UMPIRE_SPOT := Vector3(0.0, 0.0, -12.6)

## angle = degrees from straight (toward the bowler), elevation = launch angle
const SHOT_DEFS := {
	"drive": {"angle": 34.0, "elev": 9.0, "speed": 30.0, "power": 1.0},
	"straight": {"angle": 4.0, "elev": 6.0, "speed": 32.0, "power": 1.05},
	"pull": {"angle": 118.0, "elev": 17.0, "speed": 30.0, "power": 1.05},
	"cut": {"angle": 78.0, "elev": 6.0, "speed": 29.0, "power": 1.0},
	"sweep": {"angle": 136.0, "elev": 9.0, "speed": 26.0, "power": 0.9},
	"reverse_sweep": {"angle": 165.0, "elev": 11.0, "speed": 26.0, "power": 0.9},
	"defend": {"angle": 2.0, "elev": -4.0, "speed": 9.0, "power": 0.5},
	"loft": {"angle": 12.0, "elev": 32.0, "speed": 33.0, "power": 1.15},
}

## x/z of the nine fielders, as an angle and radius around the ground centre
const FIELD_SPOTS := [
	{"name": "Long Off", "angle": 40.0, "radius": 50.0},
	{"name": "Long On", "angle": -42.0, "radius": 50.0},
	{"name": "Cover", "angle": 70.0, "radius": 32.0},
	{"name": "Mid Off", "angle": 14.0, "radius": 28.0},
	{"name": "Mid On", "angle": -16.0, "radius": 28.0},
	{"name": "Midwicket", "angle": -70.0, "radius": 32.0},
	{"name": "Point", "angle": 100.0, "radius": 32.0},
	{"name": "Third Man", "angle": 142.0, "radius": 48.0},
	{"name": "Fine Leg", "angle": -142.0, "radius": 48.0},
]

const SKINS := [
	Color(0.78, 0.58, 0.42), Color(0.62, 0.42, 0.28), Color(0.86, 0.68, 0.53),
	Color(0.5, 0.33, 0.22), Color(0.72, 0.52, 0.36), Color(0.9, 0.75, 0.62),
]

var cfg: Dictionary = {}
var rules: MatchRules
var stadium: Dictionary = {}
var ball: CricketBall
var cam: CameraRig
var hud: MatchHUD
var state: int = St.INTRO
var state_t := 0.0
var paused := false
var player_batting := true
var player_team := "India"
var opp_team := "Australia"

var striker_actor: PlayerActor
var nonstriker_actor: PlayerActor
var bowler_actor: PlayerActor
var keeper_actor: PlayerActor
var umpire_actor: PlayerActor
var field_actors: Array = []
var bat_actors: Dictionary = {}
## the out batter runs off, the new batter walks in from the pavilion
var walk_off_actor: PlayerActor
var walk_in_actor: PlayerActor
const PAVILION_ENTRY := Vector3(2.8, 0.0, 15.6)
var bowl_actors: Dictionary = {}

var flight_t := 0.0
var arrival_t := -1.0
var swing_pressed := false
var swing_press_t := 0.0
var swing_shot := ""
var swing_aim := 0.0
var resolved := false
var ai_swing_planned := false
var ai_shot := ""
var ai_err := 0.0
var last_delivery: Dictionary = {}
var pending_extra := ""
var boundary_checked := false
var inplay_runs := 0
var fielder_throw_timer := 0.0
var throw_active := false
var throw_t := 0.0
var throw_dur := 0.5
var throw_from := Vector3.ZERO
var throw_to := Vector3.ZERO
var throw_quality := 0.0
var throw_name := ""
var throw_dist := 0.0
var throw_skill := 0.0
var throw_actor: PlayerActor
var throw_delay := 0.0
var throw_started := false
var dead_result: Dictionary = {}
var ball_live := false
## Running between the wickets, the way a real match scores it: a run counts
## only when both batters cross, so the player calls each run with the R key.
var runs_done := 0
var running := false
var run_target := -1
var run_striker_to := Vector3.ZERO
var run_nonstriker_to := Vector3.ZERO
var run_turn_t := 0.0
var run_hinted := false
var last_dismissed_idx := -1
## where the next delivery will pitch, shown while the bowler sets his line
var pitch_mark: MeshInstance3D
var over_balls: Array = []
var batter_name_table: Dictionary = {}
## Dot balls stay short so the voice does not run on.
var dot_pool := [
	"Dot ball.",
	"No run.",
	"Good ball.",
	"Defended.",
	"Kept out.",
]
var last_dot := -1

var power_meter := 0.0
var aim_line := 0.0
var aim_length := 5.0
var bowl_type_index := 0
var release_quality := 1.0
var meter_time := 0.0
var career_applied := false
var ai_ball_wait := 0.0
var debug_match := false
var auto_play := false
var auto_bat_shot := ""
var auto_bat_time := 0.1
var capture := false
var cap_timer := 0.0
var cap_index := 0
## debug: grab one frame at a four or a six, then quit
var cap_boundary := false
var cap_four := false
var cap_actions := false
var boundary_cap_t := -1.0
var mid_rain_done := false
var force_rain := false


func _ready() -> void:
	debug_match = "--debug-match" in OS.get_cmdline_user_args()
	auto_play = "--auto-play" in OS.get_cmdline_user_args()
	capture = "--capture" in OS.get_cmdline_user_args()
	cap_boundary = "--capture-boundary" in OS.get_cmdline_user_args()
	cap_four = "--capture-four" in OS.get_cmdline_user_args()
	cap_actions = "--capture-actions" in OS.get_cmdline_user_args()
	if cap_boundary or cap_four or cap_actions:
		capture = true
	force_rain = "--debug-rain" in OS.get_cmdline_user_args()
	cfg = GameData.pending_match if not GameData.pending_match.is_empty() else {}
	if cfg.is_empty():
		cfg = {
			"player_team": "India", "opp_team": "Australia", "mode": "Quick Match",
			"overs": 10, "stadium": 0, "weather": "Clear", "time_of_day": "Day",
			"player_bats_first": true, "difficulty": "Pro",
		}
	player_team = cfg.get("player_team", "India")
	opp_team = cfg.get("opp_team", "Australia")
	player_batting = bool(cfg.get("player_bats_first", true))
	var overs: int = int(cfg.get("overs", 10))
	var st: Dictionary = GameData.STADIUMS[int(cfg.get("stadium", 0)) % GameData.STADIUMS.size()]
	var scfg := {
		"pitch": st["pitch"],
		"capacity": min(int(st["capacity"]), 42000 if GameData.settings["graphics"] == "High" else 90000),
		"crowd": bool(GameData.settings["crowd"]),
		"weather": cfg.get("weather", GameData.settings["weather"]),
		"time_of_day": cfg.get("time_of_day", GameData.settings["time_of_day"]),
		"shadows": bool(GameData.settings["shadows"]),
		"graphics": String(GameData.settings["graphics"]),
	}
	stadium = StadiumBuilder.build(self, scfg)
	_apply_graphics()

	ball = CricketBall.new()
	ball.name = "Ball"
	add_child(ball)
	ball.reset_ball(BOWLER_CREASE)

	cam = CameraRig.new()
	add_child(cam)
	cam.ball = ball
	cam.global_position = Vector3(0.4, 7.0, -24.0)
	cam.set_mode(CameraRig.Mode.BROADCAST)

	# the pitch marker: shows where the next delivery will bounce while the
	# bowler sets his line and length, like a normal cricket game
	pitch_mark = MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.30
	pm.bottom_radius = 0.30
	pm.height = 0.012
	pitch_mark.mesh = pm
	var pm_mat := StandardMaterial3D.new()
	pm_mat.albedo_color = Color(1.0, 0.4, 0.15, 0.9)
	pm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pitch_mark.material_override = pm_mat
	pitch_mark.visible = false
	pitch_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pitch_mark)

	# --fast runs the match at several times speed, for quick testing
	if "--fast" in OS.get_cmdline_user_args():
		Engine.time_scale = 6.0

	hud = MatchHUD.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	hud.pause_resumed.connect(_on_resume)
	hud.pause_quit.connect(_quit_to_menu)
	hud.rematch_requested.connect(_restart)
	hud.summary_continue.connect(_quit_to_menu)

	rules = MatchRules.new()
	if player_batting:
		rules.setup(player_team, opp_team, overs, 0)
	else:
		rules.setup(opp_team, player_team, overs, 0)
	player_batting = rules.batting_team() == player_team

	_setup_innings(true)
	hud.set_batting_mode(player_batting)
	hud.set_name_table(batter_name_table)
	state = St.INTRO
	state_t = 0.0
	AudioBank.crowd_level(-14.0)
	AudioBank.play("cheer", -6.0)


# ---------------------------------------------------------------- setup

func _clear_actors() -> void:
	for a in [striker_actor, nonstriker_actor, bowler_actor, keeper_actor, umpire_actor]:
		if a and is_instance_valid(a):
			a.queue_free()
	for a in field_actors:
		if a and is_instance_valid(a):
			a.queue_free()
	field_actors.clear()
	bat_actors.clear()
	bowl_actors.clear()
	walk_off_actor = null
	walk_in_actor = null
	striker_actor = null
	nonstriker_actor = null
	bowler_actor = null
	keeper_actor = null
	umpire_actor = null


func _make_actor(kind: String, team: String, pdata: Dictionary, idx: int) -> PlayerActor:
	var a := PlayerActor.new()
	var kit: Dictionary = GameData.team_kit(team).duplicate()
	var pindex := int(abs(pdata["name"].hash()) % SKINS.size())
	add_child(a)
	var detail := kind in ["batsman", "keeper", "bowler"] and String(GameData.settings["graphics"]) != "Low"
	# every player gets a slightly different build, so the team is not copies
	var build := 0.96 + float(abs(pdata["name"].hash() / 7) % 9) * 0.01
	a.setup(kind, kit, pdata, build, SKINS[pindex], detail)
	# a walk is about 4.4 m/s, a sprint is about twice that, as on a real field
	a.speed = 4.4 + float(pdata.get("bat", 60)) * 0.008
	return a


func _setup_innings(first: bool = false) -> void:
	_clear_actors()
	player_batting = rules.batting_team() == player_team
	var bat_team := rules.batting_team()
	var bowl_team := rules.bowling_team()
	var bat_squad: Array = GameData.playing_eleven(bat_team)
	var bowl_squad: Array = GameData.playing_eleven(bowl_team)

	# batters
	var key_a := rules.striker_index
	var key_b := rules.non_striker_index
	striker_actor = _make_actor("batsman", bat_team, bat_squad[key_a], key_a)
	bat_actors[key_a] = striker_actor
	nonstriker_actor = _make_actor("batsman", bat_team, bat_squad[key_b], key_b)
	bat_actors[key_b] = nonstriker_actor
	striker_actor.visible = true
	striker_actor.set_bat_visible(true)
	nonstriker_actor.set_bat_visible(true)

	_build_bowling_side(bowl_team, bowl_squad)

	# umpires
	umpire_actor = PlayerActor.new()
	add_child(umpire_actor)
	umpire_actor.setup("umpire", GameData.team_kit(bowl_team), {"name": "Umpire"}, 1.0, CharacterBuilder.M_SKIN, false)
	umpire_actor.global_position = UMPIRE_SPOT
	umpire_actor.rotation.y = PI

	var nt: Array = []
	var table: Array = []
	for p in bat_squad:
		table.append(p["name"])
	batter_name_table[rules.innings_index] = table
	hud.set_name_table(batter_name_table)

	_place_batsmen(true)
	_set_field_positions()
	_place_keeper()
	_update_hud()
	hud.set_commentary("")
	hud.set_meter(0.0, "", "", 0.0, 1.0, false)
	_setcam_for_phase()


func _build_bowling_side(team: String, squad: Array) -> void:
	var keeper_idx := -1
	for i in squad.size():
		if String(squad[i]["role"]) == "keeper":
			keeper_idx = i
			break
	if keeper_idx == -1:
		keeper_idx = 6
	keeper_actor = _make_actor("keeper", team, squad[keeper_idx], keeper_idx)
	keeper_actor.global_position = KEEPER_SPOT
	keeper_actor.rotation.y = 0.0
	bowl_actors[keeper_idx] = keeper_actor

	var bowler_idx := _choose_bowler_index(squad)
	bowler_actor = _make_actor("bowler", team, squad[bowler_idx], bowler_idx)
	bowl_actors[bowler_idx] = bowler_actor
	bowler_actor.global_position = BOWLER_START
	bowler_actor.rotation.y = PI
	bowler_actor.play("idle", 0.0)

	var used := 0
	for i in squad.size():
		if i == keeper_idx:
			continue
		if i == bowler_idx:
			continue
		if used >= 9:
			break
		var f := _make_actor("fielder", team, squad[i], i)
		var spot: Dictionary = FIELD_SPOTS[used % FIELD_SPOTS.size()]
		var pos := _spot_pos(spot)
		f.global_position = pos
		f.rotation.y = 0.0
		f.set_meta("home", pos)
		f.set_meta("fname", squad[i]["name"])
		field_actors.append(f)
		used += 1


func _choose_bowler_index(squad: Array) -> int:
	var candidates: Array = []
	for i in squad.size():
		if float(squad[i]["bowl"]) >= 55.0:
			candidates.append(i)
	if candidates.is_empty():
		candidates = [7, 8, 9, 10]
	var last: String = hud.bowler_label.text if hud else ""
	var pick: int = int(candidates[randi() % candidates.size()])
	# avoid the same bowler in consecutive overs
	if rules.current()["balls"] > 0 and rules.current()["balls"] % 6 == 0 and last != "":
		for i in candidates:
			if squad[i]["name"] != last:
				pick = int(i)
				break
	return pick


func _spot_pos(spot: Dictionary) -> Vector3:
	var a := deg_to_rad(float(spot["angle"]))
	var r := float(spot["radius"])
	return Vector3(sin(a) * r, 0.0, -cos(a) * r)


func _place_batsmen(instant: bool) -> void:
	if striker_actor == null or nonstriker_actor == null:
		return
	# a new batter walks in from the pavilion instead of popping into place
	if striker_actor != walk_in_actor:
		striker_actor.global_position = Vector3(STRIKER_SPOT.x, 0, STRIKER_SPOT.z)
	striker_actor.rotation.y = 0.0
	striker_actor.set_bat_visible(true)
	if striker_actor != walk_in_actor:
		striker_actor.play("stance", 0.15)

	nonstriker_actor.global_position = Vector3(NONSTRIKER_SPOT.x, 0, NONSTRIKER_SPOT.z)
	nonstriker_actor.rotation.y = PI
	nonstriker_actor.set_bat_visible(true)
	nonstriker_actor.play("idle", 0.15)


func _place_keeper() -> void:
	if keeper_actor:
		keeper_actor.global_position = KEEPER_SPOT
		keeper_actor.rotation.y = 0.0
		keeper_actor.play("keeper_crouch", 0.2)


func _set_field_positions() -> void:
	var i := 0
	for f in field_actors:
		var home: Vector3 = f.get_meta("home", Vector3.ZERO)
		f.global_position = home
		f.rotation.y = 0.0
		f.play("idle", 0.2)
		i += 1


func _sync_batting_actors() -> void:
	var bat_squad: Array = GameData.playing_eleven(rules.batting_team())
	var s_idx := rules.striker_index
	var n_idx := rules.non_striker_index
	if not bat_actors.has(s_idx):
		var a := _make_actor("batsman", rules.batting_team(), bat_squad[s_idx], s_idx)
		a.global_position = PAVILION_ENTRY
		bat_actors[s_idx] = a
		walk_in_actor = a
	if not bat_actors.has(n_idx):
		var b := _make_actor("batsman", rules.batting_team(), bat_squad[n_idx], n_idx)
		b.global_position = NONSTRIKER_SPOT
		bat_actors[n_idx] = b
	striker_actor = bat_actors[s_idx]
	nonstriker_actor = bat_actors[n_idx]
	# hide other batters
	for k in bat_actors.keys():
		var act: PlayerActor = bat_actors[k]
		if act and is_instance_valid(act):
			act.visible = (k == s_idx or k == n_idx)
			if act.visible:
				act.global_position = STRIKER_SPOT if k == s_idx else NONSTRIKER_SPOT
				act.rotation.y = 0.0 if k == s_idx else PI


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
	elif event.is_action_pressed("switch_camera"):
		cam.mode = cam.cycle_mode()
		hud.set_camera_name(CameraRig.MODE_NAMES[cam.mode])


func _toggle_pause() -> void:
	paused = not paused
	hud.toggle_pause()


func _on_resume() -> void:
	paused = false


func _apply_graphics() -> void:
	var gfx := String(GameData.settings["graphics"])
	var scale := 1.0
	match gfx:
		"Low": scale = 0.72
		"Medium": scale = 0.86
		"High": scale = 1.0
		"Ultra": scale = 1.0
	get_window().content_scale_factor = scale
	if gfx in ["Low", "Medium"]:
		get_window().msaa_3d = Viewport.MSAA_DISABLED


func _quit_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _restart() -> void:
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- main loop

func _physics_process(delta: float) -> void:
	if paused:
		return
	state_t += delta
	match state:
		St.INTRO:
			if cam.mode != CameraRig.Mode.BROADCAST:
				cam.set_mode(CameraRig.Mode.BROADCAST)
			if walk_in_actor and is_instance_valid(walk_in_actor):
				var arrived := walk_in_actor.walk_to(Vector3(STRIKER_SPOT.x, 0.0, STRIKER_SPOT.z), delta, true)
				if not arrived and state_t < 4.0:
					return
				walk_in_actor.global_position = Vector3(STRIKER_SPOT.x, 0.0, STRIKER_SPOT.z)
				walk_in_actor.rotation.y = 0.0
				walk_in_actor.play("stance", 0.2)
				walk_in_actor = null
				state_t = 1.7
			if state_t > 1.6:
				_begin_between()
		St.AIM:
			_process_aim(delta)
		St.RUNUP:
			_process_runup(delta)
		St.RELEASE:
			_process_release(delta)
		St.FLIGHT:
			_process_flight(delta)
		St.INPLAY:
			_process_inplay(delta)
		St.THROW:
			_process_throw(delta)
		St.DEAD:
			_process_dead(delta)
		St.BREAK:
			if state_t > 4.0:
				_setup_innings(false)
				_begin_between()
		St.SUMMARY:
			pass
	# keep the camera label in sync with the actual mode
	hud.set_camera_name(CameraRig.MODE_NAMES[cam.mode])


## Debug: save one frame of an action, so the pose can be checked.
func _action_shot(tag: String) -> void:
	if not cap_actions:
		return
	# a close side-on camera for the action, so the pose can be judged
	cam.freeze = true
	cam.fov = 40.0
	match tag:
		"runup", "release":
			cam.global_position = Vector3(-6.5, 2.3, -7.5)
			cam.look_at(Vector3(-0.4, 1.5, -11.0), Vector3.UP)
		"contact":
			cam.global_position = Vector3(5.4, 2.1, 7.2)
			cam.look_at(Vector3(0.55, 1.1, 9.7), Vector3.UP)
		_:
			var focus := ball.position
			cam.global_position = focus + Vector3(4.0, 2.4, 4.0)
			cam.look_at(focus, Vector3.UP)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png("user://act_%s.png" % tag)
		print("ACTION SHOT ", tag, " cam=", CameraRig.MODE_NAMES[cam.mode])


func _begin_between() -> void:
	if rules.match_over:
		_show_summary()
		return
	player_batting = rules.batting_team() == player_team
	hud.set_batting_mode(player_batting)
	_sync_batting_actors()
	_place_batsmen(false)
	_place_keeper()
	_set_field_positions()
	ball.reset_ball(BOWLER_CREASE)
	swing_pressed = false
	resolved = false
	ai_swing_planned = false
	swing_shot = ""
	pending_extra = ""
	boundary_checked = false
	fielder_throw_timer = 0.0
	runs_done = 0
	running = false
	run_target = -1
	run_turn_t = 0.0
	run_hinted = false
	last_dismissed_idx = -1
	if pitch_mark:
		pitch_mark.visible = false
	arrival_t = -1.0
	last_delivery.clear()
	bowler_actor.global_position = BOWLER_START
	bowler_actor.rotation.y = PI
	bowler_actor.play("idle", 0.2)
	_update_hud()
	hud.set_commentary("")
	hud.set_meter(0.0, "", "", 0.0, 1.0, false)
	_setcam_for_phase()
	if walk_in_actor and is_instance_valid(walk_in_actor):
		# let the new batter walk to the crease before the next ball
		walk_in_actor.global_position = PAVILION_ENTRY
		walk_in_actor.rotation.y = PI
		walk_in_actor.play("run", 0.2)
		state = St.INTRO
		state_t = 0.0
		return
	if player_batting:
		state = St.RUNUP
		state_t = 0.0
		_start_runup()
	else:
		state = St.AIM
		state_t = 0.0
		meter_time = 0.0
		hud.show_message("SET THE DELIVERY", Color(0.7, 0.9, 1.0), 1.2)
		hud.set_meter(0.5, "RELEASE TIMING", "A/D line   W/S length   1-0 type   SPACE bowl", 0.38, 0.62, true)


func _process(delta: float) -> void:
	if not capture:
		return
	if cap_actions:
		return
	if cap_boundary or cap_four:
		if boundary_cap_t >= 0.0:
			boundary_cap_t += delta
			if boundary_cap_t >= 0.8:
				var shot := get_viewport().get_texture().get_image()
				if shot:
					shot.save_png("user://boundary_cap.png")
					print("BOUNDARY CAPTURE mode=", CameraRig.MODE_NAMES[cam.mode], " ball=", ball.position)
				get_tree().quit(0)
		return
	cap_timer += delta
	if cap_timer >= 1.6 and cap_index < 14:
		cap_timer = 0.0
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("user://cap_%02d.png" % cap_index)
			print("CAPTURE ", cap_index, " fps=", Engine.get_frames_per_second(), " state=", state, " cam=", CameraRig.MODE_NAMES[cam.mode])
			cap_index += 1
			# cycle the cameras, so a capture run shows every view
			cam.set_mode(cap_index % CameraRig.MODE_NAMES.size())
			if cap_index >= 14:
				get_tree().quit(0)


func _process_aim(delta: float) -> void:
	_hold_ball_in_hand()
	meter_time += delta
	var input_line := 0.0
	if Input.is_action_pressed("move_left"):
		input_line -= 1.0
	if Input.is_action_pressed("move_right"):
		input_line += 1.0
	aim_line = clampf(aim_line + input_line * delta * 0.9, -1.0, 1.0)
	var len_in := 0.0
	if Input.is_action_pressed("move_up"):
		len_in += 1.0
	if Input.is_action_pressed("move_down"):
		len_in -= 1.0
	aim_length = clampf(aim_length + len_in * delta * 3.0, 0.6, 10.5)
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
	for i in keys.size():
		if Input.is_key_pressed(keys[i]):
			bowl_type_index = i
	power_meter = 0.5 + 0.5 * sin(meter_time * 3.6)
	hud.set_meter(power_meter, "RELEASE TIMING  |  " + _bowl_type_name(), "%s  |  line %d%%  length %.1f m  |  SPACE to bowl" % [
		_bowl_type_name(), int((aim_line + 1.0) * 50.0), aim_length], 0.38, 0.62, true)
	# move the pitch marker to where the ball will bounce
	if pitch_mark:
		var mz := 10.06 - clampf(aim_length, 0.6, 10.6)
		if bowl_type_index == 7:
			mz = 10.06 - minf(aim_length, 1.2)
		elif bowl_type_index == 8:
			mz = 10.06 - maxf(aim_length, 9.2)
		pitch_mark.position = Vector3(clampf(aim_line, -1.3, 1.3) * 0.40, 0.015, mz)
		pitch_mark.visible = true
	var want_bowl := Input.is_action_just_pressed("deliver")
	if auto_play and state_t > 1.0 and not want_bowl:
		power_meter = randf_range(0.3, 0.7)
		want_bowl = true
	if want_bowl:
		release_quality = clampf(1.0 - absf(power_meter - 0.5) * 2.2, 0.0, 1.0)
		if release_quality < 0.25:
			pending_extra = "wide" if randf() < 0.55 else "noball"
		if pitch_mark:
			pitch_mark.visible = false
		state = St.RUNUP
		state_t = 0.0
		hud.show_message("BOWLING...", Color(1, 0.9, 0.5), 1.0)
		_start_runup()


func _bowl_type_name() -> String:
	var names := ["FAST", "MEDIUM", "SWING", "REVERSE SWING", "OFF SPIN", "LEG SPIN", "GOOGLY", "YORKER", "BOUNCER", "SLOWER BALL"]
	return names[bowl_type_index]


func _start_runup() -> void:
	# set the delivery now, so the run-up and release match it
	var bowler_idx: int = _current_bowler_index()
	var squad: Array = GameData.playing_eleven(rules.bowling_team())
	var pdata: Dictionary = squad[bowler_idx]
	if player_batting:
		aim_line = randf_range(-0.55, 0.55)
		aim_length = randf_range(2.0, 8.6)
		bowl_type_index = _ai_pick_bowl_type(pdata, aim_length)
		release_quality = clampf(randf_range(0.55, 1.0) * _diff_ai(), 0.0, 1.0)
		if randf() < 0.03:
			pending_extra = "wide"
	last_delivery = _build_delivery(pdata)
	hud.set_bowler(pdata["name"], 0.0)
	hud.set_speed(0.0, _bowl_type_name())


func _ai_pick_bowl_type(pdata: Dictionary, length: float) -> int:
	var spin := String(pdata["role"]) == "spin"
	if spin:
		return [4, 5, 6][randi() % 3]
	if length > 8.0:
		return 8
	if length < 1.8:
		return 7
	return [0, 0, 1, 2, 9][randi() % 5]


func _process_runup(delta: float) -> void:
	_hold_ball_in_hand()
	var target := BOWLER_CREASE
	bowler_actor.rotation.y = PI
	var to := target - bowler_actor.global_position
	to.y = 0
	var dist := to.length()
	if dist < 0.25:
		_action_shot("runup")
		bowler_actor.play("runup", 0.1)
		state = St.RELEASE
		state_t = 0.0
		var pace: bool = _bowl_type_index_is_pace()
		bowler_actor.play("bowl_pace" if pace else "bowl_spin", 0.12)
		return
	var speed := 7.2
	bowler_actor.global_position += to.normalized() * minf(speed * delta, dist)
	if bowler_actor.anim and bowler_actor.anim.current_animation != "runup":
		bowler_actor.play("runup", 0.15)


func _process_release(delta: float) -> void:
	_hold_ball_in_hand()
	if state_t >= 0.66:
		_action_shot("release")
		_launch_ball()
		state = St.FLIGHT
		state_t = 0.0
		flight_t = 0.0
		arrival_t = -1.0
		resolved = false
		swing_pressed = false
		ai_swing_planned = false
		boundary_checked = false
		ball_live = true


func _process_flight(delta: float) -> void:
	flight_t += delta
	# keep the bowler from freezing once his delivery clip finishes
	if bowler_actor and is_instance_valid(bowler_actor) and bowler_actor.anim and not bowler_actor.anim.is_playing():
		bowler_actor.play("idle", 0.2)
	ball.step(delta)
	var vz := maxf(ball.velocity.z, 0.001)
	var t_to_bat := (BAT_Z - ball.position.z) / vz

	# AI bowler release info to HUD
	if flight_t < 0.1:
		hud.set_speed(ball.speed_kmh(), _bowl_type_name())

	# player input
	if player_batting and not swing_pressed and not resolved:
		_handle_bat_input()
		if auto_play and t_to_bat <= auto_bat_time and t_to_bat > 0.0:
			if auto_bat_shot == "":
				auto_bat_shot = ["drive", "straight", "pull", "cut", "sweep", "loft", "defend"][randi() % 7]
				auto_bat_time = randf_range(0.01, 0.18)
				if cap_boundary:
					auto_bat_shot = "loft"
					auto_bat_time = 0.02
				elif randf() < 0.18:
					auto_bat_time = randf_range(0.18, 0.30)
			_auto_bat_press(t_to_bat)

	# a swing pressed a moment after the ball passed the bat still counts
	if not resolved and player_batting and swing_pressed and arrival_t > 0.0:
		var late := flight_t - arrival_t
		if late <= 0.34:
			_resolve_contact(swing_press_t - arrival_t, swing_shot, swing_aim, false)
		else:
			resolved = true
			_missed_swing()

	# AI batting decision
	if not player_batting and not resolved:
		if not ai_swing_planned and t_to_bat < 0.26:
			_ai_plan_shot()
		if ai_swing_planned and not resolved and ball.position.z >= BAT_Z - 0.02:
			_resolve_contact(ai_err, ai_shot, randf_range(-0.5, 0.5), true)

	# the ball reached the bat line
	if not resolved and ball.position.z >= BAT_Z and arrival_t < 0.0:
		arrival_t = flight_t
		if player_batting and not swing_pressed:
			pass
		elif player_batting and swing_pressed:
			var err := swing_press_t - arrival_t
			_resolve_contact(err, swing_shot, swing_aim, false)

	# a late swing is allowed for a short moment
	if not resolved and player_batting and not swing_pressed and arrival_t > 0.0 and flight_t - arrival_t > 0.30:
		resolved = true
		_missed_swing()

	if resolved and not ball.hit_by_bat:
		# ball still travels to the stumps / keeper after a miss
		pass

	# stumps hit?
	if not resolved or not ball.hit_by_bat:
		if ball.position.z > 10.02 and ball.position.z < 10.14 and ball.active:
			if absf(ball.position.x) < 0.17 and ball.position.y < 0.78 and ball.position.y > 0.0:
				_wicket_bowled()
				return
	# keeper collects the ball behind the stumps
	if ball.active and ball.position.z > 10.75:
		_keeper_takes()

	# ball died on its own
	if not ball.active and state == St.FLIGHT:
		_keeper_takes()


func _handle_bat_input() -> void:
	var pressed_shot := ""
	if Input.is_action_just_pressed("shot_1"):
		pressed_shot = "drive"
	elif Input.is_action_just_pressed("shot_2"):
		pressed_shot = "straight"
	elif Input.is_action_just_pressed("shot_3"):
		pressed_shot = "pull"
	elif Input.is_action_just_pressed("shot_4"):
		pressed_shot = "cut"
	elif Input.is_action_just_pressed("shot_5"):
		pressed_shot = "sweep"
	elif Input.is_action_just_pressed("shot_6"):
		pressed_shot = "reverse_sweep"
	elif Input.is_action_just_pressed("shot_7"):
		pressed_shot = "defend"
	elif Input.is_action_just_pressed("shot_8"):
		pressed_shot = "loft"
	if pressed_shot == "":
		return
	swing_pressed = true
	swing_press_t = flight_t
	swing_shot = pressed_shot
	swing_aim = clampf((get_viewport().get_mouse_position().x / get_viewport().get_visible_rect().size.x - 0.5) * 2.0, -1.0, 1.0)
	if Input.is_action_pressed("move_left"):
		swing_aim = -1.0
	if Input.is_action_pressed("move_right"):
		swing_aim = 1.0
	_swing_clip(pressed_shot)
	AudioBank.play("whoosh", -12.0)


func _auto_bat_press(t_to_bat: float) -> void:
	swing_pressed = true
	swing_press_t = flight_t
	swing_shot = auto_bat_shot
	swing_aim = randf_range(-0.7, 0.7)
	_swing_clip(auto_bat_shot)
	auto_bat_shot = ""
	auto_bat_time = randf_range(0.02, 0.15)


func _ai_plan_shot() -> void:
	ai_swing_planned = true
	var squad: Array = GameData.playing_eleven(rules.batting_team())
	var pdata: Dictionary = squad[rules.striker_index]
	var skill := float(pdata["bat"]) / 100.0
	var diff := GameData.difficulty_scale()
	# choose a shot for the length
	var length := float(last_delivery.get("length", 5.0))
	var options: Array = []
	if length > 7.2:
		options = ["pull", "cut", "pull", "hook"]
	elif length < 2.6:
		options = ["straight", "drive", "defend", "loft"]
	else:
		options = ["drive", "straight", "cut", "defend", "loft", "sweep"]
	ai_shot = options[randi() % options.size()]
	if ai_shot == "hook":
		ai_shot = "pull"
	var sigma: float = clampf(0.115 - skill * 0.045, 0.03, 0.14) / diff
	ai_err = randfn(0.0, sigma)
	_swing_clip(ai_shot)


## Plays a shot clip from just before the swing peak, so the bat reaches the
## ball after a short wind-up instead of at the start of the clip.
func _swing_clip(clip: String) -> void:
	if striker_actor == null:
		return
	striker_actor.play(clip, 0.08)
	if striker_actor.anim != null:
		striker_actor.anim.seek(maxf(GlbAnim.CONTACT_T - 0.20, 0.0), true)


func _resolve_contact(err: float, shot_name: String, aim: float, is_ai: bool) -> void:
	resolved = true
	if debug_match:
		print("CONTACT | err %.3f | shot %s | ai %s" % [err, shot_name, str(is_ai)])
	# plan the runs for this ball: the batting AI sets off for a quick single
	# and adds more if the ball travels; auto-play runs one or two; a human
	# player calls every run himself with the R key
	run_turn_t = 0.0
	if not player_batting:
		run_target = 1
	elif auto_play:
		run_target = 1 + (1 if randf() < 0.3 else 0)
	else:
		run_target = -1
	# show the bat at the moment it meets the ball
	if striker_actor and striker_actor.anim:
		var ct := GlbAnim.CONTACT_T
		if striker_actor.anim.current_animation_position < ct:
			striker_actor.anim.seek(ct, true)
	# a swing that is a little early is common, so the early window is wider
	var tol := 0.20 if err > 0.0 else 0.34
	var q := clampf(1.0 - absf(err) / tol, 0.0, 1.0)
	if debug_match:
		print("  -> q %.3f | tol %.2f | state %d" % [q, tol, state])
	# free hit blocking handled by rules; still allow contact
	if q < 0.14:
		_missed_swing()
		return
	var def: Dictionary = SHOT_DEFS.get(shot_name, SHOT_DEFS["drive"])
	if q < 0.42:
		# edge: the ball flies behind the wicket
		var angle := 155.0 + randf_range(-25.0, 35.0)
		var spd := lerpf(9.0, 22.0, q) * (1.0 + randf_range(-0.1, 0.1))
		var elev := randf_range(6.0, 26.0)
		var dir := _dir_from_angle(angle)
		var vel := dir * spd * cos(deg_to_rad(elev)) + Vector3.UP * spd * sin(deg_to_rad(elev))
		ball.launch(_bat_contact_point(), vel, true)
		ball.hit_by_bat = true
		ball.bounce_count = 0
		cam.focus(CameraRig.Mode.SHOT, BAT_POS)
		AudioBank.play_bat(q, 0.5)
		hud.show_message("EDGED!", Color(1, 0.6, 0.3), 1.2)
		state = St.INPLAY
		state_t = 0.0
		cam.shuffle(0.4)
		return

	var angle := float(def["angle"]) + aim * 55.0 + randf_range(-6.0, 6.0)
	# timing pushes the shot finer or squarer
	angle += err * 60.0
	var elev := float(def["elev"]) + (1.0 - q) * 7.0 + randf_range(-3.0, 3.0)
	var spd := float(def["speed"]) * (0.6 + 0.4 * q) * float(def["power"]) * randf_range(0.94, 1.06)
	spd *= clampf(GameData.difficulty_scale() if not is_ai else 1.0, 0.85, 1.15)
	if shot_name == "defend":
		spd = 9.0
		elev = 2.0
	_action_shot("contact")
	var dir := _dir_from_angle(angle)
	var vel := dir * spd * cos(deg_to_rad(elev)) + Vector3.UP * spd * sin(deg_to_rad(elev))
	ball.launch(_bat_contact_point(), vel, true)
	ball.hit_by_bat = true
	ball.bounce_count = 0
	cam.focus(CameraRig.Mode.SHOT, BAT_POS)
	AudioBank.play_bat(q, q)
	cam.shuffle(0.25 + q * 0.5)
	var words := ""
	if q > 0.9:
		words = "PERFECT!"
	elif q > 0.72:
		words = "GREAT SHOT!"
	elif q > 0.5:
		words = "GOOD"
	elif q > 0.3:
		words = "THICK EDGE"
	else:
		words = "EDGED"
	hud.show_message(words, Color(1.0, 0.9, 0.4) if q > 0.6 else Color(1, 0.65, 0.4), 1.1)
	state = St.INPLAY
	state_t = 0.0
	if debug_match:
		print("  -> INPLAY set | ball z %.2f y %.2f | state %d | contact %s" % [
			ball.position.z, ball.position.y, state, str(_bat_contact_point())])


## Point where the ball meets the bat, taken from the bat itself. The point is
## kept in front of the stumps and near bat height, so a backlift pose can
## never launch the ball from behind the keeper.
func _bat_contact_point() -> Vector3:
	if striker_actor == null or striker_actor.bat == null:
		return BAT_POS
	var b: Node3D = striker_actor.bat
	var down := -b.global_transform.basis.y.normalized()
	var p := b.global_position + down * 0.42
	p.z = minf(p.z, BAT_Z + 0.2)
	p.y = clampf(p.y, 0.25, 1.6)
	return p


func _dir_from_angle(deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(sin(a), 0.0, -cos(a))


func _missed_swing() -> void:
	hud.show_message("MISSED", Color(1, 0.55, 0.4), 0.9)


func _wicket_bowled() -> void:
	ball.stop()
	AudioBank.play("stumps", -2.0)
	cam.shuffle(1.0)
	_finish_ball({"wicket": true, "wicket_type": "bowled", "bowler": _bowler_name(), "runs": 0})


func _keeper_takes() -> void:
	if debug_match:
		print("KEEPER TAKES | state %d | z %.2f | resolved %s | hit %s" % [state, ball.position.z, str(resolved), str(ball.hit_by_bat)])
	ball.stop()
	keeper_actor.play("catch", 0.1)
	var was_swing := swing_pressed or ai_swing_planned
	if was_swing and arrival_t > 0.0:
		var late: float = flight_t - arrival_t
		if late > 0.22 and randf() < 0.4:
			AudioBank.play("stumps", -4.0)
			_finish_ball({"wicket": true, "wicket_type": "stumped", "fielder": _keeper_name(), "bowler": _bowler_name(), "runs": 0})
			return
	AudioBank.play("catch", -6.0)
	# a run through to the keeper counts if the batters were past the middle
	_settle_running(true)
	var res := {"runs": 0 if pending_extra != "" else runs_done, "extra": pending_extra, "bowler": _bowler_name()}
	if pending_extra == "":
		res["batter_runs"] = runs_done
	_finish_ball(res)


func _process_inplay(delta: float) -> void:
	if debug_match and state_t < 0.06:
		print("INPLAY | t %.2f | target %d | done %d | running %s | active %s" % [state_t, run_target, runs_done, str(running), str(ball.active)])
	if not ball.active:
		_on_ball_dead()
		return
	# follow the ball as it flies and the fielders chase it
	if state_t < 0.35:
		if cam.mode != CameraRig.Mode.SHOT:
			cam.set_mode(CameraRig.Mode.SHOT)
	else:
		# the wide TV camera, so the chase and both batters running are in frame
		if cam.mode != CameraRig.Mode.BROADCAST:
			cam.set_mode(CameraRig.Mode.BROADCAST)
	ball.step(delta)
	ball_live = true

	# fielders chase
	_chase_ball(delta)

	# the batters run while the ball is in play
	_run_batters(delta)

	# catch: the closest fielder gets under the ball, and sometimes shells it
	if ball.bounce_count == 0 and ball.position.y > 0.35 and ball.position.y < 3.0:
		var flat_ball := Vector3(ball.position.x, 0, ball.position.z)
		var near: PlayerActor = null
		var near_d := 1e9
		for f in field_actors:
			var fd: float = f.global_position.distance_to(flat_ball)
			if fd < near_d:
				near_d = fd
				near = f
		if keeper_actor and ball.position.z > 10.0:
			var kd: float = keeper_actor.global_position.distance_to(flat_ball)
			if kd < near_d:
				near_d = kd
				near = keeper_actor
		if near != null:
			var skill := FieldingAI.fielder_skill(float(near.player_data.get("bowl", 70)))
			var reach := FieldingAI.catch_reach(skill)
			if near_d <= reach:
				var drop := FieldingAI.catch_drop_chance(near_d, ball.velocity.length(), skill)
				if randf() < drop:
					_dropped_by(near)
				else:
					_caught_by(near)
				return

	# the player calls each run with the R key while the ball is live
	if player_batting and Input.is_action_just_pressed("run_between"):
		_request_run()
	# the batting AI runs to its plan, one run at a time
	if run_target > runs_done and not running and run_turn_t <= 0.0:
		_request_run()
	# tell the player how the runs are called, once the shot message has gone
	if player_batting and not run_hinted and state_t > 1.2 and runs_done == 0 and not running:
		run_hinted = true
		hud.show_message("PRESS R TO RUN", Color(0.6, 0.93, 1.0), 2.4)

	# boundary
	var d := ball.distance_from_origin()
	# close rope camera for a shot skimming along the ground (a four)
	if d > StadiumBuilder.BOUNDARY_R - 14.0 and cam.mode in [CameraRig.Mode.SHOT, CameraRig.Mode.BROADCAST, CameraRig.Mode.BALL_TRACK]:
		cam.focus(CameraRig.Mode.BOUNDARY, Vector3(ball.position.x, 0, ball.position.z))
	if d > StadiumBuilder.BOUNDARY_R:
		var six := ball.bounce_count == 0
		running = false
		ball.stop()
		AudioBank.play("six" if six else "four", -3.0)
		AudioBank.play("cheer", -2.0)
		hud.show_message("SIX!" if six else "FOUR!", Color(1.0, 0.8, 0.2), 2.0)
		cam.shuffle(0.6)
		_finish_ball({"runs": 6 if six else 4, "batter_runs": 6 if six else 4, "bowler": _bowler_name()})
		return

	# picked up by a fielder
	for f in field_actors:
		var flat := Vector3(ball.position.x, 0, ball.position.z)
		if f.global_position.distance_to(flat) < 1.0 and ball.position.y < 2.2 and (ball.grounded or ball.velocity.length() < 14.0):
			_fielder_collects(f)
			return
	if ball.position.z > 11.0 and keeper_actor and ball.velocity.length() < 18.0:
		if keeper_actor.global_position.distance_to(Vector3(ball.position.x, 0, ball.position.z)) < 2.2:
			_fielder_collects(keeper_actor)
			return


func _stump_ends() -> Array:
	return [Vector3(0.0, 0.0, BAT_Z), Vector3(0.0, 0.0, -BAT_Z)]


func _chase_ball(delta: float) -> void:
	var flat_ball := Vector3(ball.position.x, 0, ball.position.z)
	var spots: Array = []
	for f in field_actors:
		spots.append(f.global_position)
	var order := FieldingAI.nearest_indices(spots, flat_ball, 2)
	var chaser := int(order[0]) if order.size() > 0 else -1
	var cover := int(order[1]) if order.size() > 1 else -1
	var target := ball.predict_landing() if ball.velocity.y > 1.0 else FieldingAI.lead_point(ball.position, ball.velocity)
	var throw_to := FieldingAI.throw_target(ball.position, _stump_ends())
	var backup := FieldingAI.backup_point(flat_ball, throw_to)
	for i in field_actors.size():
		var f: PlayerActor = field_actors[i]
		if i == chaser:
			f.face_point(flat_ball, false)
			f.walk_to(target, delta, true)
		elif i == cover:
			f.walk_to(backup, delta, true)
		else:
			var home: Vector3 = f.get_meta("home", Vector3.ZERO)
			if f.global_position.distance_to(home) > 0.6:
				f.walk_to(home, delta, false)
			else:
				f.idle()
	if keeper_actor:
		keeper_actor.play("keeper_crouch", 0.2)


## Both batters run between the wickets. A run counts only when each batter
## reaches the far crease, so the score grows exactly as far as they run.
func _run_batters(delta: float) -> void:
	if striker_actor == null or nonstriker_actor == null:
		return
	if not running:
		if run_turn_t > 0.0:
			run_turn_t = maxf(0.0, run_turn_t - delta)
		return
	# a realistic sprint between the wickets, about three seconds a run
	const RUN_PACE := 6.2
	var s_home := striker_actor.walk_to(run_striker_to, delta, true, 0.0, RUN_PACE)
	var n_home := nonstriker_actor.walk_to(run_nonstriker_to, delta, true, 0.0, RUN_PACE)
	if s_home and n_home:
		_complete_run()


func _caught_by(f: PlayerActor) -> void:
	cam.focus(CameraRig.Mode.CATCH, Vector3(ball.position.x, 0, ball.position.z))
	ball.stop()
	# a run in progress is given up on a catch; runs already completed count
	_settle_running(false)
	AudioBank.play("catch", -1.0)
	AudioBank.play("cheer", -4.0)
	var hand := f.hand_r()
	if hand:
		ball.position = hand.global_position
	if f == keeper_actor:
		f.face_point(Vector3(ball.position.x, 0, ball.position.z), true)
		# the keeper stays on his feet; the catch is taken in the gloves
		f.play("keeper_crouch", 0.1)
	else:
		f.global_position = Vector3(ball.position.x, 0, ball.position.z)
		f.play("dive" if randf() < 0.5 else "catch", 0.05)
	cam.shuffle(0.8)
	hud.show_message("CAUGHT!", Color(1, 0.35, 0.3), 2.0)
	_finish_ball({"wicket": true, "wicket_type": "caught", "fielder": str(f.get_meta("fname", _keeper_name() if f == keeper_actor else "Fielder")), "bowler": _bowler_name(), "runs": runs_done, "batter_runs": runs_done})


## A catch that does not stick: the ball spills and stays live.
func _dropped_by(f: PlayerActor) -> void:
	cam.focus(CameraRig.Mode.CATCH, Vector3(f.global_position.x, 0, f.global_position.z))
	f.face_point(Vector3(ball.position.x, 0, ball.position.z), true)
	f.play("dive", 0.05)
	ball.bounce_count = maxi(ball.bounce_count, 1)
	ball.velocity = Vector3(ball.velocity.x * 0.25 + randf_range(-2.0, 2.0), 2.4, ball.velocity.z * 0.2 + randf_range(-1.5, 1.5))
	ball.active = true
	ball.visible = true
	hud.show_message("DROPPED!", Color(1.0, 0.75, 0.3), 1.4)
	AudioBank.play("catch", -9.0)
	cam.shuffle(0.3)


func _fielder_collects(f: PlayerActor) -> void:
	ball.stop()
	var target := FieldingAI.throw_target(ball.position, _stump_ends())
	var skill := FieldingAI.fielder_skill(float(f.player_data.get("bowl", 70)))
	var quality := FieldingAI.throw_quality(f.global_position, target, skill)
	f.face_point(target, true)
	f.play("throw", 0.08)
	throw_actor = f
	AudioBank.play("catch", -8.0)
	# the batting AI adds runs to the ones already taken, judged by where the
	# ball was gathered, the way a side runs on a misfield or a big hit
	if not player_batting:
		var d := ball.distance_from_origin()
		var want := 0
		if d > 46.0:
			want = 3
		elif d > 30.0:
			want = 2
		elif d > 12.0:
			want = 1
		if ball.position.z < -20.0 or d < 12.0:
			want = 0
		run_target = maxi(want, runs_done)
	var hand := f.hand_r()
	var from := hand.global_position if hand else f.global_position + Vector3(0, 1.5, 0)
	_start_throw(from, target + Vector3(0, 0.5, 0), quality, String(f.get_meta("fname", "Keeper")), skill)


## The ball flies from the hand to the stumps. The runs are judged by the
## batters' ground, not by where the ball was hit.
func _start_throw(from: Vector3, to: Vector3, quality: float, who: String, skill: float = 0.7) -> void:
	throw_from = from
	throw_to = to
	throw_quality = quality
	throw_name = who
	throw_dist = from.distance_to(to)
	throw_skill = skill
	throw_t = 0.0
	# a short wind-up first, so the arm is seen to throw the ball
	throw_delay = 0.22
	throw_started = false
	throw_dur = FieldingAI.throw_duration(from.distance_to(to))
	throw_active = true
	ball.velocity = Vector3.ZERO
	ball.active = false
	ball.position = from
	ball.visible = true
	if debug_match:
		print("THROW START by %s | quality %.2f | dist %.1f | time %.2f" % [who, quality, from.distance_to(to), throw_dur])
	cam.focus(CameraRig.Mode.RUNOUT, throw_to)
	state = St.THROW
	state_t = 0.0


func _process_throw(delta: float) -> void:
	_run_batters(delta)
	throw_t += delta
	if throw_t < throw_delay:
		if throw_actor and throw_actor.hand_r():
			ball.position = throw_actor.hand_r().global_position
		return
	# the ball leaves the hand at the moment of release, not the wind-up start
	if not throw_started:
		throw_started = true
		if throw_actor and throw_actor.hand_r():
			throw_from = throw_actor.hand_r().global_position
			throw_dur = FieldingAI.throw_duration(throw_from.distance_to(throw_to))
	var u := clampf((throw_t - throw_delay) / maxf(throw_dur, 0.05), 0.0, 1.0)
	if u < 0.02:
		_action_shot("throw")
	ball.position = FieldingAI.throw_flight_pos(throw_from, throw_to, u)
	if u < 1.0:
		return
	throw_active = false
	var hit := throw_quality > 0.5
	if hit:
		ball.position = throw_to
		AudioBank.play("stumps", -4.0)
	else:
		ball.position = throw_to + Vector3(1.2, 0, 0)
	# the batter in danger is the one running to the thrown end who is still
	# short of his crease; a batter standing at the crease cannot be run out
	var man: PlayerActor = null
	var man_idx := -1
	var man_to := Vector3.ZERO
	if running and signf(run_striker_to.z) == signf(throw_to.z):
		man = striker_actor
		man_idx = rules.striker_index
		man_to = run_striker_to
	elif running and signf(run_nonstriker_to.z) == signf(throw_to.z):
		man = nonstriker_actor
		man_idx = rules.non_striker_index
		man_to = run_nonstriker_to
	var short_of := man != null and man.global_position.distance_to(man_to) > 0.7
	var chance := FieldingAI.runout_chance(throw_quality, throw_dist, throw_skill)
	var runout := hit and short_of and man != null and randf() < chance
	if debug_match:
		print("THROW LANDED by %s | quality %.2f | %s | runs %d | danger %s | runout %.2f %s" % [
			throw_name, throw_quality, "stumps" if hit else "wide", runs_done,
			man.name if man != null else "none", chance, "YES" if runout else "no"])
	if runout:
		hud.show_message("RUN OUT!", Color(1, 0.35, 0.3), 2.2)
		cam.shuffle(0.7)
		AudioBank.play("stumps", -3.0)
		# beaten by the throw, short of the crease
		man.play("dive", 0.1)
		man.face_point(throw_to, true)
		_finish_ball({"wicket": true, "wicket_type": "runout", "fielder": throw_name,
			"runs": runs_done, "batter_runs": runs_done, "bowler": _bowler_name(),
			"batter_idx": man_idx}, man_idx)
		return
	# safe: a run the batters were crossing still counts
	if running:
		_complete_run()
	var awarded := runs_done
	if FieldingAI.overthrow_extra(throw_quality) > 0 and throw_to.z > 0.0 and not hit:
		awarded += 1
		hud.show_message("OVERTHROW!", Color(1.0, 0.7, 0.3), 1.2)
		hud.set_commentary("Overthrow! The throw missed the stumps.")
	_finish_ball({"runs": awarded, "batter_runs": awarded, "bowler": _bowler_name()})


func _on_ball_dead() -> void:
	if state != St.INPLAY:
		return
	var nearest := _nearest_fielder()
	var close_by := nearest != null and nearest.global_position.distance_to(ball.position) < 4.0
	# let the run play out when a fielder is close enough to throw, so a
	# run-out stays possible; otherwise settle the run first
	if not (running and close_by):
		_settle_running(true)
	# only the fielder who is actually near the ball collects it; a ball that
	# died far away just finishes the play without a teleport collect
	if nearest != null and nearest.global_position.distance_to(ball.position) < 4.0:
		_fielder_collects(nearest)
	else:
		_finish_ball({"runs": runs_done, "batter_runs": runs_done, "bowler": _bowler_name()})


## The fielder nearest the ball, so a dead ball is fielded by the right man.
func _nearest_fielder() -> PlayerActor:
	var best: PlayerActor = null
	var best_d := 1e9
	for f in field_actors:
		var d := Vector2(f.global_position.x - ball.position.x, f.global_position.z - ball.position.z).length()
		if d < best_d:
			best_d = d
			best = f
	if keeper_actor and ball.position.z > 8.0:
		var kd := Vector2(keeper_actor.global_position.x - ball.position.x, keeper_actor.global_position.z - ball.position.z).length()
		if kd < best_d:
			best = keeper_actor
	return best


## Both batters have crossed: the run counts, and they ready themselves for
## the next one.
func _complete_run() -> void:
	if not running:
		return
	running = false
	runs_done += 1
	run_turn_t = 0.5
	if striker_actor:
		striker_actor.global_position = run_striker_to
		striker_actor.play("idle", 0.15)
	if nonstriker_actor:
		nonstriker_actor.global_position = run_nonstriker_to
		nonstriker_actor.play("idle", 0.15)
	hud.show_message(_runs_label(runs_done), Color(0.75, 1.0, 0.7), 1.1)
	if debug_match:
		print("RUN COMPLETED | total %d" % runs_done)


## The ball is dead with the batters mid-run: a run past the middle still
## counts, a run they barely started is given up.
func _settle_running(complete_ok: bool) -> void:
	if not running:
		return
	running = false
	var both_past := _past_middle(striker_actor, run_striker_to.z) and _past_middle(nonstriker_actor, run_nonstriker_to.z)
	if complete_ok and both_past:
		runs_done += 1
		if striker_actor:
			striker_actor.global_position = run_striker_to
		if nonstriker_actor:
			nonstriker_actor.global_position = run_nonstriker_to
		hud.show_message(_runs_label(runs_done), Color(0.75, 1.0, 0.7), 1.1)
		if debug_match:
			print("RUN SETTLED | total %d" % runs_done)
	run_turn_t = 0.0


func _past_middle(a: PlayerActor, to_z: float) -> bool:
	if a == null:
		return false
	if to_z < 0.0:
		return a.global_position.z <= 0.0
	return a.global_position.z >= 0.0


func _runs_label(n: int) -> String:
	return "%d RUN" % n if n == 1 else "%d RUNS" % n


## A run is called by the player with the R key, or by the batting AI.
func _request_run() -> void:
	if running or run_turn_t > 0.0:
		return
	if striker_actor == null or nonstriker_actor == null:
		return
	# each batter takes his own lane and runs to the far crease
	var s_to := -10.06 if striker_actor.global_position.z >= 0.0 else 10.06
	var n_to := 10.06 if nonstriker_actor.global_position.z < 0.0 else -10.06
	run_striker_to = Vector3(0.45, 0.0, s_to)
	run_nonstriker_to = Vector3(-0.45, 0.0, n_to)
	running = true
	# keep the striker's shot follow-through playing instead of cutting it
	if not striker_actor.is_playing_oneshot():
		striker_actor.play("run", 0.1)
	nonstriker_actor.play("run", 0.1)
	if debug_match:
		print("RUN REQUEST | to z %.2f / %.2f | target %d" % [run_striker_to.z, run_nonstriker_to.z, run_target])


func _finish_ball(res: Dictionary, batter_idx: int = -1) -> void:
	if state == St.DEAD:
		return
	state = St.DEAD
	state_t = 0.0
	last_dismissed_idx = -1
	if res.get("bowler", "") == "":
		res["bowler"] = _bowler_name()
	if pending_extra != "" and res.get("extra", "") == "" and not ball.hit_by_bat:
		res["extra"] = pending_extra
	var squad: Array = GameData.playing_eleven(rules.batting_team())
	var si := rules.striker_index
	if batter_idx >= 0:
		last_dismissed_idx = batter_idx
		res["batter_idx"] = batter_idx
		if batter_idx < squad.size():
			res["batter"] = String(squad[batter_idx]["name"])
	elif si >= 0 and si < squad.size():
		res["batter"] = String(squad[si]["name"])
	var event := rules.deliver(res)
	dead_result = event
	# after odd runs the batters have changed ends: keep the actor pair in
	# step with the rules, so each walks back to the right crease
	if bat_actors.has(rules.striker_index):
		striker_actor = bat_actors[rules.striker_index]
	if bat_actors.has(rules.non_striker_index):
		nonstriker_actor = bat_actors[rules.non_striker_index]
	if debug_match:
		print("BALL %s | %s | %s" % [rules.overs_text(), event.get("text", ""), event.get("score", "")])
	_after_ball_ui(event)
	hud.update_score(rules)
	_update_hud()
	hud.set_bowler(_bowler_name())


func _after_ball_ui(event: Dictionary) -> void:
	# debug: grab a frame at a four or a six, then quit
	if (cap_boundary and int(event.get("boundary", 0)) == 6) or (cap_four and int(event.get("boundary", 0)) == 4):
		boundary_cap_t = 0.0
	var txt: String = event.get("text", "")
	var runs: int = int(event.get("runs", 0))
	var batter := String(event.get("batter", ""))
	var who := "" if batter == "" else " " + batter
	if event.get("wicket", false):
		hud.show_message("WICKET!", Color(1, 0.35, 0.3), 2.4)
		AudioBank.play("wicket", -4.0)
		# the dismissed batter is the one the ball beat, at either end
		var dismissed: PlayerActor = null
		if last_dismissed_idx >= 0 and bat_actors.has(last_dismissed_idx):
			var cand: PlayerActor = bat_actors[last_dismissed_idx]
			if cand and is_instance_valid(cand):
				dismissed = cand
		if dismissed == null and striker_actor and is_instance_valid(striker_actor):
			dismissed = striker_actor
		if dismissed:
			dismissed.play("appeal", 0.2)
			walk_off_actor = dismissed
		if batter != "":
			hud.set_commentary("OUT! %s %s is out." % [txt, batter])
		else:
			hud.set_commentary("OUT! %s" % txt)
	elif int(event.get("boundary", 0)) == 6:
		hud.set_commentary("SIX!%s goes big." % who if batter != "" else "SIX! That is in the stands.")
	elif int(event.get("boundary", 0)) == 4:
		hud.set_commentary("FOUR!%s finds the gap." % who if batter != "" else "FOUR! Well placed.")
	elif runs > 0:
		hud.set_commentary("%d run%s taken." % [runs, "" if runs == 1 else "s"])
	else:
		var idx := randi() % dot_pool.size()
		if idx == last_dot:
			idx = (idx + 1) % dot_pool.size()
		last_dot = idx
		hud.set_commentary(dot_pool[idx])
	hud.set_bowling_side_names(_bowler_name())


func _process_dead(delta: float) -> void:
	# keep the catch/run-out camera for a moment so the dismissal is seen,
	# then watch the whole ground for the walk-off and walk-in
	if state_t > 1.2 and cam.mode != CameraRig.Mode.BROADCAST:
		cam.set_mode(CameraRig.Mode.BROADCAST)
	# the out batter runs off toward the pavilion
	if walk_off_actor and is_instance_valid(walk_off_actor):
		walk_off_actor.walk_to(PAVILION_ENTRY, delta, true)
		if state_t > 2.0:
			walk_off_actor.visible = false
			walk_off_actor = null
	# the bowler walks back to his mark, as a real bowler does between balls
	if bowler_actor and state_t < 2.2:
		bowler_actor.walk_to(BOWLER_START, delta, false)
	# the batters walk back to their creases, the way they reset between balls
	if state_t < 2.2:
		if striker_actor and is_instance_valid(striker_actor) and striker_actor != walk_off_actor:
			striker_actor.walk_to(Vector3(STRIKER_SPOT.x, 0.0, STRIKER_SPOT.z), delta, false)
		if nonstriker_actor and is_instance_valid(nonstriker_actor) and nonstriker_actor != walk_off_actor:
			nonstriker_actor.walk_to(Vector3(NONSTRIKER_SPOT.x, 0.0, NONSTRIKER_SPOT.z), delta, false)
	if state_t < 2.2:
		return
	if rules.match_over:
		_show_summary()
		return
	if dead_result.get("innings_end", false):
		state = St.BREAK
		state_t = 0.0
		var txt: String = str(dead_result.get("result", "Innings over"))
		var rain_msg := _try_rain_cut()
		if rules.super_over:
			hud.show_message("SUPER OVER", Color(1.0, 0.85, 0.4), 3.0)
		elif rain_msg != "":
			hud.show_message("RAIN - DLS TARGET", Color(0.6, 0.85, 1.0), 3.0)
		else:
			hud.show_message("INNINGS OVER", Color(0.75, 0.9, 1.0), 3.0)
		hud.set_commentary(rain_msg if rain_msg != "" else txt)
		AudioBank.play("cheer_short", -6.0)
		state = St.BREAK
		return
	# Rain can also stop play in the middle of the chase (DLS).
	var mid_msg := _try_mid_rain_cut()
	if mid_msg != "":
		hud.show_message("RAIN STOPPAGE", Color(0.6, 0.85, 1.0), 3.0)
		hud.set_commentary(mid_msg)
		hud.update_score(rules)
		_update_hud()
		AudioBank.play("cheer_short", -10.0)
		if rules.match_over:
			_show_summary()
			return
	_begin_between()


func _show_summary() -> void:
	state = St.SUMMARY
	if debug_match:
		print("MATCH OVER: ", rules.result_text, " | innings:", rules.innings.size())
	_apply_career()
	hud.show_summary(rules)
	hud.update_score(rules)
	GameData.last_result = {"text": rules.result_text}


func _apply_career() -> void:
	if career_applied:
		return
	career_applied = true
	var c: Dictionary = rules.current()
	if rules.batting_team() == player_team:
		GameData.profile["career_runs"] = int(GameData.profile["career_runs"]) + int(c["runs"])
	else:
		GameData.profile["career_wickets"] = int(GameData.profile["career_wickets"]) + int(c["wickets"])
	GameData.profile["career_matches"] = int(GameData.profile["career_matches"]) + 1
	SaveSystem.save_game()


# ---------------------------------------------------------------- helpers

## Rain in wet weather can cut the chase and set a DLS target before it starts.
func _try_rain_cut() -> String:
	if rules.innings_limit != 2 or rules.innings_index != 1:
		return ""
	if int(rules.current()["balls"]) > 0:
		return ""
	var full: int = rules.overs_limit()
	if full < 6:
		return ""
	var weather := String(cfg.get("weather", GameData.settings["weather"]))
	var chance := 0.0
	if weather == "Drizzle":
		chance = 0.8
	elif weather == "Overcast":
		chance = 0.35
	else:
		return ""
	if randf() > chance:
		return ""
	var cut: int = full - (2 + randi() % 6)
	cut = clampi(cut, maxi(5, full / 3), full - 1)
	if cut >= full:
		return ""
	return rules.apply_dls_chase_overs(cut)


## Rain in wet weather can stop play during the chase and re-set the DLS target.
func _try_mid_rain_cut() -> String:
	if mid_rain_done:
		return ""
	if rules.innings_limit != 2 or rules.innings_index != 1 or rules.super_over:
		return ""
	if rules.match_over:
		return ""
	var played: int = int(rules.current()["balls"])
	var full: int = rules.overs_limit()
	# A normal match needs some play before rain can come.
	if not force_rain and (played < 12 or full < 8):
		return ""
	if force_rain and (played < 6 or full < 4):
		return ""
	if force_rain:
		pass
	else:
		var weather := String(cfg.get("weather", GameData.settings["weather"]))
		var chance := 0.0
		if weather == "Drizzle":
			chance = 0.03
		elif weather == "Overcast":
			chance = 0.012
		else:
			return ""
		if randf() > chance:
			return ""
	var cut: int = full - (2 + randi() % 5)
	cut = clampi(cut, int(played / 6) + 2, full - 1)
	if cut >= full:
		return ""
	var msg := rules.apply_dls_cut_overs(cut)
	if msg != "":
		mid_rain_done = true
		if debug_match:
			print("MID RAIN CUT to ", cut, " overs | target ", rules.target)
	return msg


func _current_bowler_index() -> int:
	var last: String = rules.bowler_name
	if last != "":
		var squad: Array = GameData.playing_eleven(rules.bowling_team())
		for i in squad.size():
			if squad[i]["name"] == last:
				return i
	return _choose_bowler_index(GameData.playing_eleven(rules.bowling_team()))


func _bowler_name() -> String:
	var idx := _current_bowler_index()
	if debug_match and idx >= 11:
		print("BAD BOWLER INDEX ", idx, " team=", rules.bowling_team(), " size=", GameData.playing_eleven(rules.bowling_team()).size())
	if bowl_actors.has(idx):
		var a: PlayerActor = bowl_actors[idx]
		return str(a.player_data.get("name", "Bowler"))
	var squad: Array = GameData.playing_eleven(rules.bowling_team())
	if idx >= 0 and idx < squad.size():
		return str(squad[idx]["name"])
	return "Bowler"


func _keeper_name() -> String:
	if keeper_actor:
		return str(keeper_actor.player_data.get("name", "Keeper"))
	return "Keeper"


func _diff_ai() -> float:
	return GameData.difficulty_scale()


func _bowl_type_index_is_pace() -> bool:
	return bowl_type_index in [0, 1, 2, 3, 7, 8, 9]


func _build_delivery(pdata: Dictionary) -> Dictionary:
	var tname := _bowl_type_name()
	var base_kmh := float(pdata.get("pace", 130))
	var speed := base_kmh
	match tname:
		"MEDIUM": speed = minf(base_kmh, 124.0)
		"SWING": speed = base_kmh - 4.0
		"REVERSE SWING": speed = base_kmh - 1.0
		"YORKER": speed = base_kmh + 3.0
		"BOUNCER": speed = base_kmh + 4.0
		"SLOWER BALL": speed = base_kmh - 22.0
		"OFF SPIN", "LEG SPIN", "GOOGLY": speed = 84.0 + float(pdata.get("bowl", 70)) * 0.06
	var spin := 0.0
	var swing := 0.0
	match tname:
		"SWING": swing = 2.6 if randf() < 0.5 else -2.6
		"REVERSE SWING": swing = -1.9 if randf() < 0.5 else 1.9
		"OFF SPIN": spin = 30.0
		"LEG SPIN": spin = -30.0
		"GOOGLY": spin = 24.0
	var length := aim_length
	if tname == "YORKER":
		length = minf(length, 1.2)
	elif tname == "BOUNCER":
		length = maxf(length, 9.2)
	var line := aim_line * (0.55 + (1.0 - release_quality) * 0.6)
	return {
		"type": tname, "speed": speed, "length": clampf(length, 0.7, 10.5),
		"line": clampf(line, -1.3, 1.3), "swing": swing, "spin": spin,
	}


func _launch_ball() -> void:
	var d: Dictionary = last_delivery
	if d.is_empty():
		d = _build_delivery(GameData.playing_eleven(rules.bowling_team())[0])
	var kmh := float(d["speed"])
	var spd := kmh / 3.6
	var line := float(d["line"])
	var length := float(d["length"])
	# the ball starts in the bowler's hand, near the crease
	var rel := _bowler_hand()
	var z_b := 10.06 - clampf(length, 0.6, 10.6)
	var x_b := clampf(line, -1.3, 1.3) * 0.40
	var dz := z_b - rel.z
	if dz < 1.0:
		dz = 1.0
	var t_b := dz / spd
	var vy := (0.05 - rel.y + 0.5 * 9.81 * t_b * t_b) / t_b
	var vx := (x_b - rel.x) / t_b
	var vel := Vector3(vx, vy, spd)
	ball.swing = float(d["swing"])
	ball.spin = float(d["spin"])
	ball.launch(rel, vel, true)
	ball.rotation = Vector3.ZERO
	if pending_extra == "wide":
		ball.position.x += 0.55 * signf(line if line != 0.0 else 1.0)
	AudioBank.play("whoosh", -10.0, 1.2)
	var type := String(d["type"])
	hud.set_speed(kmh, type)


## Where the ball leaves the bowler's hand.
func _bowler_hand() -> Vector3:
	if bowler_actor:
		var h := bowler_actor.hand_r()
		if h:
			return h.global_position
	return Vector3(0.0, 2.02, -9.55)


## The bowler carries the ball in his hand during the run-up.
func _hold_ball_in_hand() -> void:
	if bowler_actor == null:
		return
	var h := bowler_actor.hand_r()
	if h == null:
		return
	ball.visible = true
	ball.position = h.global_position


func _update_hud() -> void:
	if rules == null:
		return
	hud.update_score(rules)
	# keep the big stadium screen in sync with the score
	if stadium.has("screen_score") and is_instance_valid(stadium["screen_score"]):
		stadium["screen_score"].text = rules.score_text()
	var bat_squad: Array = GameData.playing_eleven(rules.batting_team())
	var s_idx := rules.striker_index
	var n_idx := rules.non_striker_index
	var s_name: String = bat_squad[s_idx]["name"] if s_idx < bat_squad.size() else "Batter"
	var n_name: String = bat_squad[n_idx]["name"] if n_idx < bat_squad.size() else "Batter"
	hud.set_batsmen(rules.batter_stats(s_idx), rules.batter_stats(n_idx), s_name, n_name)


func _setcam_for_phase() -> void:
	if cam == null:
		return
	if cap_actions:
		cam.set_mode(CameraRig.Mode.CINEMATIC)
		return
	if player_batting:
		# behind the bowler, so the bowler and the run-up are visible and the
		# ball travels down the pitch toward the batter
		cam.set_mode(CameraRig.Mode.BROADCAST)
	else:
		# behind the bowler: the TV view down the pitch at the batter
		cam.set_mode(CameraRig.Mode.BROADCAST)
	hud.set_camera_name(CameraRig.MODE_NAMES[cam.mode])
