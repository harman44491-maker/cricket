extends Node3D
class_name MatchManager
## The playable match: bowling, batting, fielding AI, cameras, rules and HUD.

enum St { INTRO, AIM, RUNUP, RELEASE, FLIGHT, INPLAY, DEAD, BREAK, SUMMARY, THROW, OVER_BREAK }

const BAT_Z := 9.5
const BAT_POS := Vector3(0.55, 0.86, 9.55)
const STRIKER_SPOT := Vector3(0.55, 0.0, 10.06)
const NONSTRIKER_SPOT := Vector3(-0.55, 0.0, -10.06)
const BOWLER_START := Vector3(-0.45, 0.0, -15.6)
const BOWLER_CREASE := Vector3(-0.42, 0.0, -11.35)
const KEEPER_SPOT := Vector3(0.0, 0.0, 13.4)
const UMPIRE_SPOT := Vector3(0.0, 0.0, -12.6)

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
## the ball has crossed the keeper / the stumps: whatever happens next (running
## byes, a wide) must be recorded on the innings it was bowled in
var dead_ball := false
## a dead ball that was hit away is kicked aside once, not every frame
var ball_kicked := false
var over_break_done := false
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

## ---- the batting model ------------------------------------------------
## the ball's numbers when it reached the bat, and the stroke that was played
var rng := RandomNumberGenerator.new()
var shot_kind := ""
var live_control := 0.5
var chosen_shot := "drive"
var swing_err := 0.0
var aim_value := 0.0
var aim_marker: MeshInstance3D
## "pace" or "spin" for the ball in flight
var delivery_kind := "pace"
## the bowler overstepped: no ball, free hit next
var overstep := false
var no_ball := false
## where this delivery pitched, so LBW can look at the line
var pitch_point := Vector3.ZERO
## a swing has been played and the ball has not reached the bat yet
var contact_pending := false
## the field: which preset is set, and the restriction it must obey
var field_key := "balanced"
var restriction := "powerplay"
var keeper_up := false
var bowler_overs: Dictionary = {}
var last_over_bowler := ""
## the bowler of the over being bowled, and the keeper of the fielding side
var over_bowler_idx := -1
var keeper_idx := -1
var last_over: Dictionary = {}
var overs_limit := 10
var mode_name := "Quick Match"
var mode_key := "QuickMatch"
## the stand that is on: runs and balls added since the last wicket
var partnership_runs := 0
var partnership_balls := 0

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
## the timing error the auto batter plans with (not perfect timing)
var auto_bat_err := 0.0
var auto_bat_planned := false
var auto_bat_time := 0.1
var capture := false
var cap_timer := 0.0
var cap_index := 0
## debug: grab one frame at a four or a six, then quit
var cap_boundary := false
var cap_four := false
var cap_actions := false
## --pose-sheet: freeze the match and render one frame per animation clip
var pose_mode := false
var boundary_cap_t := -1.0
var mid_rain_done := false
var force_rain := false
# --SIM-TOOL-START : headless test switches (debug only, see tools/simtool.py)
var _sim_speed := 1
var sim_report := false
var sim_quit := false
var sim_max_frames := 0
var _sim_frames := 0
var sim_result_path := ""
var _sim_stepping := false
# --SIM-TOOL-END


func _ready() -> void:
	# --SIM-TOOL-START
	var uargs := OS.get_cmdline_user_args()
	sim_report = "--sim-report" in uargs
	sim_quit = "--sim-quit" in uargs
	for _arg in uargs:
		if _arg.begins_with("--sim-speed="):
			_sim_speed = maxi(1, int(_arg.trim_prefix("--sim-speed=")))
		elif _arg.begins_with("--sim-max-frames="):
			sim_max_frames = maxi(1, int(_arg.trim_prefix("--sim-max-frames=")))
		elif _arg.begins_with("--sim-result="):
			sim_result_path = _arg.trim_prefix("--sim-result=")
	if _sim_speed > 1:
		# --sim-speed=N : N match steps per frame, each one a 1/60 s step of
		# the match, so a whole match can be simulated quickly for testing.
		Engine.time_scale = 1.0
		process_priority = -1000
		set_physics_process_priority(-1000)
	# --SIM-TOOL-END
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
	overs_limit = overs
	mode_name = String(cfg.get("mode", "Quick Match"))
	# a mode name with a space cannot be passed on a command line, so the
	# checks use the name without its spaces
	mode_key = mode_name.replace(" ", "")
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

	# the aim marker: shows where the chosen stroke will send the ball
	aim_marker = MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.42, 0.02, 5.6)
	aim_marker.mesh = am
	var am_mat := StandardMaterial3D.new()
	am_mat.albedo_color = Color(0.35, 0.95, 0.55, 0.55)
	am_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim_marker.material_override = am_mat
	aim_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_marker.visible = false
	add_child(aim_marker)
	rng.randomize()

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
	# a practice session never ends on wickets: the batters bat the overs out
	var wkt_limit := 99 if mode_key == "Practice" else 10
	if player_batting:
		rules.setup(player_team, opp_team, overs, 0, wkt_limit)
	else:
		rules.setup(opp_team, player_team, overs, 0, wkt_limit)
	player_batting = rules.batting_team() == player_team

	_setup_innings(true)
	hud.set_batting_mode(player_batting)
	hud.set_name_table(batter_name_table)
	# the first ball of the innings is a fresh ball
	dead_ball = true
	ball_kicked = false
	over_break_done = true
	state = St.INTRO
	state_t = 0.0
	AudioBank.crowd_level(-14.0)
	AudioBank.play("cheer", -6.0)
	# --pose-sheet: render every animation clip of one player, for review
	if "--pose-sheet" in OS.get_cmdline_user_args():
		pose_mode = true
		_pose_sheet()
		return
	# the toss: whoever is batting chose to, and the crowd is told
	var toss_team := rules.batting_team()
	hud.show_message("%s WON THE TOSS AND BAT" % toss_team.to_upper(), Color(0.95, 0.85, 0.4), 3.2)
	hud.set_commentary("%s won the toss and will bat first against %s." % [toss_team, rules.bowling_team()])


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


## A match of four innings is played in whites; everything else in coloured kit.
func _dress_style(kind: String) -> String:
	if kind == "umpire":
		return "umpire"
	if rules and rules.innings_limit >= 4:
		return "whites"
	return "coloured"


func _make_actor(kind: String, team: String, pdata: Dictionary, idx: int) -> PlayerActor:
	var a := PlayerActor.new()
	var style := _dress_style(kind)
	var kit: Dictionary = GameData.team_kit_for(team, style)
	var skin_set: Array = GameData.SKIN_TONES.get(team, [])
	var pindex := 0
	if not skin_set.is_empty():
		pindex = int(skin_set[abs(pdata["name"].hash()) % skin_set.size()])
	else:
		pindex = int(abs(pdata["name"].hash()) % SKINS.size())
	pindex = clampi(pindex, 0, SKINS.size() - 1)
	add_child(a)
	var detail := kind in ["batsman", "keeper", "bowler"] and String(GameData.settings["graphics"]) != "Low"
	# every player gets a slightly different build, so the team is not copies
	var build := 0.96 + float(abs(pdata["name"].hash() / 7) % 9) * 0.01
	a.setup(kind, kit, pdata, build, SKINS[pindex], detail, style)
	# a walk is about 4.4 m/s, a sprint is about twice that, as on a real field
	a.speed = 4.4 + float(pdata.get("bat", 60)) * 0.008
	return a


func _setup_innings(first: bool = false) -> void:
	_clear_actors()
	# a new innings: every bowler starts with a clean card
	bowler_overs.clear()
	last_over_bowler = ""
	over_bowler_idx = -1
	keeper_idx = -1
	partnership_runs = 0
	partnership_balls = 0
	if hud:
		hud.hide_break_card()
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
	umpire_actor.setup("umpire", GameData.team_kit_for(bowl_team, "umpire"), {"name": "Umpire"}, 1.0, CharacterBuilder.M_SKIN, false, "umpire")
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
	keeper_idx = _keeper_index(squad)
	if keeper_idx == -1:
		keeper_idx = 6
	bowl_actors.clear()
	# every one of the eleven is on the field, so the bowler can change over
	for i in squad.size():
		var kind := "fielder"
		if i == keeper_idx:
			kind = "keeper"
		var a := _make_actor(kind, team, squad[i], i)
		a.set_meta("fname", String(squad[i]["name"]))
		a.set_meta("idx", i)
		bowl_actors[i] = a
	keeper_actor = bowl_actors[keeper_idx]
	keeper_actor.global_position = KEEPER_SPOT
	keeper_actor.rotation.y = 0.0
	keeper_actor.play("keeper_crouch", 0.2)
	_set_over_bowler(_choose_bowler_index(squad))
	_set_field_positions()


## Makes player `idx` the bowler for this over: he walks to his mark and the
## other nine take the field.
func _set_over_bowler(idx: int) -> void:
	over_bowler_idx = idx
	bowler_actor = bowl_actors.get(idx)
	field_actors.clear()
	for k in bowl_actors.keys():
		if int(k) == idx or int(k) == keeper_idx:
			continue
		field_actors.append(bowl_actors[k])
	if bowler_actor:
		bowler_actor.global_position = BOWLER_START
		bowler_actor.rotation.y = PI
		bowler_actor.play("idle", 0.2)
	set_keeper()
	# a change of bowler reshapes the field
	var over_index: int = 0
	if rules:
		over_index = int(rules.current()["balls"]) / 6
	restriction = CricketLaws.restriction_for(over_index, overs_limit, mode_name)


func _choose_bowler_index(squad: Array) -> int:
	var limit := CricketLaws.max_overs_per_bowler(overs_limit)
	var candidates: Array = []
	for i in squad.size():
		if i == _keeper_index(squad):
			continue
		if float(squad[i]["bowl"]) < 45.0:
			continue
		if CricketLaws.can_bowl(String(squad[i]["name"]), bowler_overs, last_over_bowler, limit):
			candidates.append(i)
	if candidates.is_empty():
		# every bowler is at his limit: the laws would not allow it, so relax
		for i in squad.size():
			if i != _keeper_index(squad) and float(squad[i]["bowl"]) >= 40.0:
				candidates.append(i)
	if candidates.is_empty():
		candidates = [7, 8, 9, 10]
	# a bowler in form (skill) is more likely to get the next over
	var pick: int = int(candidates[randi() % candidates.size()])
	var best := float(squad[pick]["bowl"])
	for i in candidates:
		if float(squad[i]["bowl"]) > best + 12.0 and rng.randf() < 0.5:
			pick = int(i)
			best = float(squad[i]["bowl"])
	return pick


func _keeper_index(squad: Array) -> int:
	for i in squad.size():
		if String(squad[i]["role"]) == "keeper":
			return i
	return -1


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


## Sets the field for the over about to be bowled: the bowling side's choice,
## made legal for the fielding restriction in force (powerplay, middle, death).
func _set_field_positions() -> void:
	if field_actors.is_empty():
		return
	var spinner := _current_bowler_is_spin()
	var over_index: int = int(rules.current()["balls"]) / 6
	restriction = CricketLaws.restriction_for(over_index, overs_limit, mode_name)
	# how hard the batting side is coming on: 0 calm, 1 desperate
	var pressure := 0.3
	var c: Dictionary = rules.current()
	var rr := 0.0
	if int(c["balls"]) > 0:
		rr = float(c["runs"]) * 6.0 / float(c["balls"])
	var need := crrate()
	if need > 0.0:
		pressure = clampf(need / 12.0, 0.0, 1.0)
	else:
		pressure = clampf(rr / 14.0, 0.0, 1.0)
	field_key = FieldingAI.suggest(spinner, restriction, pressure)
	var spots: Array = FieldingAI.legalise(field_key, restriction)
	for i in field_actors.size():
		var f: PlayerActor = field_actors[i]
		var spot: Dictionary = spots[i % spots.size()]
		var pos := FieldingAI.spot_pos(spot)
		f.global_position = pos
		f.rotation.y = PI
		f.set_meta("home", pos)
		f.set_meta("spot_name", String(spot["name"]))
		f.play("idle", 0.15)
	set_keeper()
	if debug_match:
		print("FIELD %s (%s) %s | %d outside the circle" % [field_key, restriction, FieldingAI.PRESETS[field_key]["label"], FieldingAI.outside_circle(field_key)])


## The keeper stands up to the spinners and back to the quick bowlers, as a real
## keeper does, so the field and the chances look right.
func set_keeper() -> void:
	if keeper_actor == null:
		return
	keeper_up = _current_bowler_is_spin()
	var z := FieldingAI.KEEPER_UP_Z if keeper_up else FieldingAI.KEEPER_BACK_Z
	keeper_actor.global_position = Vector3(0.1, 0.0, z)
	keeper_actor.rotation.y = 0.0
	keeper_actor.play("keeper_crouch", 0.15)


func _current_bowler_is_spin() -> bool:
	var squad: Array = GameData.playing_eleven(rules.bowling_team())
	var idx := _current_bowler_index()
	if idx >= 0 and idx < squad.size():
		return String(squad[idx]["role"]) == "spin"
	return false


## Runs per over the chasing side still needs (0 when not chasing).
func crrate() -> float:
	if rules == null:
		return 0.0
	if rules.target <= 0:
		return 0.0
	var c: Dictionary = rules.current()
	return CricketLaws.required_rate(int(c["runs"]), int(c["wickets"]), int(c["balls"]), overs_limit, rules.target)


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
	if pose_mode:
		return
	# --SIM-TOOL-START
	if _sim_speed > 1 or _sim_stepping:
		return
	# --SIM-TOOL-END
	_match_step(delta)


func _match_step(delta: float) -> void:
	if paused:
		return
	_sim_frames += 1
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
		St.OVER_BREAK:
			_process_over_break(delta)
		St.BREAK:
			if state_t > 4.0:
				_setup_innings(false)
				# a new innings starts with a fresh ball
				dead_ball = true
				ball_kicked = false
				over_break_done = true
				_begin_between()
		St.SUMMARY:
			pass
	# keep the camera label in sync with the actual mode
	hud.set_camera_name(CameraRig.MODE_NAMES[cam.mode])


## Debug: save one frame of an action, so the pose can be checked.
## Debug: one frame per animation clip on a single actor, so every action can
## be looked at. Saved as user://pose_<clip>.png and then the game quits.
func _pose_sheet() -> void:
	var kind := "batsman"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pose-kind="):
			kind = a.trim_prefix("--pose-kind=")
	var actor: PlayerActor = null
	for i in bat_actors.size():
		if bat_actors[i] and is_instance_valid(bat_actors[i]):
			actor = bat_actors[i]
			break
	if actor == null:
		for f in field_actors:
			if f and is_instance_valid(f):
				actor = f
				break
	if actor == null:
		print("POSE SHEET: no actor")
		get_tree().quit()
		return
	# a plain three-quarter camera on the player, nothing else in the way
	cam.freeze = true
	cam.fov = 34.0
	actor.global_position = Vector3(0, 0, 0)
	actor.rotation.y = 0.0
	cam.global_position = Vector3(3.4, 1.7, 3.6)
	cam.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	hud.visible = false
	var clips := AnimationLib.CLIPS.duplicate()
	if actor.kind != "batsman":
		pass
	for clip in clips:
		if not actor.anim.has_animation(clip):
			continue
		actor.play(clip, 0.0)
		# let the clip reach its middle, where the pose says something
		var len_s: float = actor.anim.get_animation(clip).length
		var mid := len_s * (0.45 if clip not in ["idle", "stance", "run", "walk", "runup", "keeper_crouch", "sit"] else 0.25)
		await get_tree().process_frame
		actor.anim.seek(mid, true)
		if actor.bat_ap != null and actor.bat_ap.current_animation == clip:
			actor.bat_ap.seek(mid, true)
		for _i in 3:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("user://pose_%s.png" % clip)
			print("POSE ", clip)
	await get_tree().process_frame
	get_tree().quit()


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
	# a new over means a new bowler under the laws
	var squad_bowl: Array = GameData.playing_eleven(rules.bowling_team())
	var balls_now := int(rules.current()["balls"])
	if over_bowler_idx < 0 or (balls_now % 6 == 0 and balls_now > 0):
		var want := _choose_bowler_index(squad_bowl)
		if want != over_bowler_idx:
			_set_over_bowler(want)
	_set_field_positions()
	_place_keeper()
	ball.reset_ball(BOWLER_CREASE)
	swing_pressed = false
	resolved = false
	ai_swing_planned = false
	swing_shot = ""
	contact_pending = false
	shot_kind = ""
	pending_extra = ""
	pitch_point = Vector3.ZERO
	overstep = false
	no_ball = false
	if aim_marker:
		aim_marker.visible = false
	boundary_checked = false
	# once per innings
	ball_kicked = false
	over_break_done = false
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
	if pose_mode:
		return
	# --SIM-TOOL-START
	if _sim_stepping:
		return
	if _sim_speed > 1:
		_sim_stepping = true
		for _i in _sim_speed:
			_match_step(1.0 / 60.0)
		_sim_stepping = false
	if sim_max_frames > 0 and _sim_frames >= sim_max_frames:
		print("SIMTIMEOUT frames=", _sim_frames, " state=", state, " innings=", rules.innings_index if rules else -1)
		get_tree().quit(3)
		return
	# --SIM-TOOL-END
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
		# the AI bowler aims most balls at the stumps, and mixes in a wider one
		aim_line = randfn(0.0, 0.42)
		if rng.randf() < 0.18:
			aim_line = clampf(aim_line * 2.2, -1.0, 1.0)
		aim_length = randf_range(1.6, 8.8)
		bowl_type_index = _ai_pick_bowl_type(pdata, aim_length)
		release_quality = clampf(randf_range(0.55, 1.0) * _diff_ai(), 0.0, 1.0)
	elif auto_play:
		# an auto-play bowler bowls like a person, not a machine: mixed line and
		# length, so the batting side gets the same chances it gives away
		aim_line = randfn(0.0, 0.45)
		if rng.randf() < 0.18:
			aim_line = clampf(aim_line * 2.2, -1.0, 1.0)
		aim_length = randf_range(1.6, 8.8)
		var asquad: Array = GameData.playing_eleven(rules.bowling_team())
		var apdata: Dictionary = asquad[_current_bowler_index()]
		bowl_type_index = _ai_pick_bowl_type(apdata, aim_length)
		release_quality = clampf(randf_range(0.55, 1.0) * _diff_ai(), 0.0, 1.0)
	# a bowler oversteps the crease now and then, which is a no ball
	overstep = rng.randf() < (0.012 + (1.0 - release_quality) * 0.05)
	last_delivery = _build_delivery(pdata)
	delivery_kind = "spin" if String(last_delivery["type"]) in ["OFF SPIN", "LEG SPIN", "GOOGLY"] else "pace"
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
		dead_ball = false


func _process_flight(delta: float) -> void:
	flight_t += delta
	# keep the bowler from freezing once his delivery clip finishes
	if bowler_actor and is_instance_valid(bowler_actor) and bowler_actor.anim and not bowler_actor.anim.is_playing():
		bowler_actor.play("idle", 0.2)
	ball.step(delta)
	if flight_t < 0.1:
		hud.set_speed(ball.speed_kmh(), _bowl_type_name())
	# remember where the ball pitched: LBW and the length of the ball need it
	if ball.bounce_count == 1 and (pitch_point == Vector3.ZERO or ball.position.y < pitch_point.y):
		pitch_point = ball.position

	# the player's aim marker, and the shot he is about to play
	if player_batting and not resolved:
		_update_aim_marker()

	# player input: a shot key, SPACE or the left mouse button plays a stroke
	if player_batting and not resolved:
		_handle_bat_input()
		if auto_play and not swing_pressed and _time_to_bat() <= auto_bat_time:
			if auto_bat_shot == "":
				var plan := BattingPhysics.ai_pick_shot(_delivery_length(), ball.at_bat_x, delivery_kind, _striker_skill(), -1.0, 1.0, rng, _striker_settle())
				auto_bat_shot = String(plan["shot"])
				auto_bat_err = float(plan["err"])
				auto_bat_planned = true
				# press `-err` seconds before the ball arrives, so the timing
				# error of the stroke is the plan's error
				auto_bat_time = clampf(-float(plan["err"]), 0.004, 0.32)
				if rng.randf() < 0.07:
					auto_bat_shot = ""      # a leave: the ball runs to the keeper
			_auto_bat_press(0.0)

	# the batting AI picks its stroke the way a batter does: just before the ball
	if not player_batting and not resolved and not ai_swing_planned:
		if _time_to_bat() <= 0.30:
			_ai_plan_shot()

	# a swing whose stroke the batter mis-timed: the ball still runs on to the
	# stumps, so a swing and a miss can be bowled or leg before
	if contact_pending and ball.position.z >= BAT_Z:
		contact_pending = false
		_resolve_contact(swing_err, swing_shot, swing_aim, not player_batting)

	# the ball carried on past the bat: bowled, leg before, or the keeper
	if not resolved and not ball.hit_by_bat and ball.position.z >= 10.10:
		_ball_passed_bat(swing_pressed or ai_swing_planned)
		return

	# keeper collects a ball that has gone past him
	if not resolved and ball.active and ball.position.z > 11.4:
		_keeper_takes()

	# ball died on its own
	if not resolved and not ball.active and state == St.FLIGHT:
		_keeper_takes()


func _bat_arrival() -> float:
	return flight_t + _time_to_bat()


## Seconds until the ball reaches the bat line (negative once it has gone past).
func _time_to_bat() -> float:
	var vz := ball.velocity.z
	if absf(vz) < 0.5:
		return 9.0
	return (BAT_Z - ball.position.z) / vz


## How far in front of the stumps this delivery pitched, in metres.
func _delivery_length() -> float:
	if pitch_point != Vector3.ZERO:
		return clampf(10.06 - pitch_point.z, 0.3, 11.0)
	return clampf(float(last_delivery.get("length", 5.0)), 0.3, 11.0)


## Where the bat would send the ball for the chosen stroke: an arrow on the
## ground from the batter out toward the shot's sector.
func _update_aim_marker() -> void:
	if aim_marker == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var w := maxf(get_viewport().get_visible_rect().size.x, 1.0)
	var mv := clampf((mouse.x / w - 0.5) * 2.0, -1.0, 1.0)
	if Input.is_action_pressed("move_left"):
		mv = -1.0
	if Input.is_action_pressed("move_right"):
		mv = 1.0
	aim_value = lerpf(aim_value, mv, 0.25)
	var d: Dictionary = BattingPhysics.SHOTS.get(chosen_shot, BattingPhysics.SHOTS["drive"])
	var ang := deg_to_rad(float(d["angle"]) + aim_value * float(d["arc"]))
	var dir := Vector3(sin(ang), 0.0, -cos(ang))
	aim_marker.visible = player_batting and state == St.FLIGHT
	aim_marker.global_position = Vector3(STRIKER_SPOT.x, 0.02, STRIKER_SPOT.z) + dir * 6.0
	aim_marker.rotation.y = ang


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
	elif Input.is_action_just_pressed("deliver"):
		# SPACE or the left mouse button plays the stroke last chosen
		pressed_shot = chosen_shot
	if pressed_shot == "":
		return
	chosen_shot = pressed_shot
	swing_pressed = true
	swing_shot = pressed_shot
	swing_press_t = flight_t
	# the timing error is simply how long the ball still had to travel: press
	# as it arrives and the stroke is middled, press early and it is early
	swing_err = -_time_to_bat()
	if absf(aim_value) < 0.08:
		swing_aim = clampf((get_viewport().get_mouse_position().x / maxf(get_viewport().get_visible_rect().size.x, 1.0) - 0.5) * 2.0, -1.0, 1.0)
	else:
		swing_aim = aim_value
	contact_pending = true
	if aim_marker:
		aim_marker.visible = false
	_swing_clip(pressed_shot)
	AudioBank.play("whoosh", -12.0)


func _auto_bat_press(_t_to_bat: float) -> void:
	swing_pressed = true
	swing_press_t = flight_t
	swing_shot = auto_bat_shot
	swing_aim = randf_range(-0.7, 0.7)
	# the auto batter has the same human timing as the AI, not a perfect bat
	if auto_bat_planned:
		swing_err = auto_bat_err
	else:
		swing_err = -_time_to_bat()
	auto_bat_planned = false
	contact_pending = true
	_swing_clip(auto_bat_shot)
	auto_bat_shot = ""
	auto_bat_time = randf_range(0.02, 0.15)


## How settled the batter at the striker's end is (0.35 new .. 1.0 set) and how
## good he is, so the AI and the auto-play batter are judged by the same rules.
func _striker_settle() -> float:
	var c_now: Dictionary = rules.current()
	var cards: Dictionary = c_now.get("batting", {})
	var ckey := str(rules.striker_index)
	if cards.has(ckey):
		return clampf(0.35 + float(int(cards[ckey].get("balls", 0))) / 10.0, 0.35, 1.0)
	return 0.35


func _striker_skill() -> float:
	var squad: Array = GameData.playing_eleven(rules.batting_team())
	var si := rules.striker_index
	if si >= 0 and si < squad.size():
		return clampf(float(squad[si].get("bat", 70)) / 100.0, 0.3, 1.0)
	return 0.7


func _ai_plan_shot() -> void:
	ai_swing_planned = true
	var squad: Array = GameData.playing_eleven(rules.batting_team())
	var pdata: Dictionary = squad[rules.striker_index]
	var skill := float(pdata["bat"]) / 100.0
	# how hard the side needs to push: the required rate in a chase, or the
	# rate the innings wants against par
	# the rate the innings wants from here: the chase target, or what par asks
	var c_now: Dictionary = rules.current()
	var need := CricketLaws.required_rate(int(c_now["runs"]), int(c_now["wickets"]), int(c_now["balls"]), rules.overs_limit(), rules.target)
	# a batter who has just walked in is careful for a few balls before he opens up
	var settle := _striker_settle()
	var plan := BattingPhysics.ai_pick_shot(_delivery_length(), ball.at_bat_x, delivery_kind, skill, need, 1.0, rng, settle)
	ai_shot = String(plan["shot"])
	ai_err = float(plan["err"])
	swing_shot = ai_shot
	swing_aim = float(plan["aim"])
	swing_err = ai_err
	swing_pressed = true
	swing_press_t = flight_t
	contact_pending = true
	if debug_match:
		print("AI PLAN shot %s err %.3f need %.1f" % [ai_shot, ai_err, need])
	_swing_clip(ai_shot)


## Plays a shot clip from just before the swing peak, so the bat reaches the
## ball after a short wind-up instead of at the start of the clip.
## The fielding side appeals: the bowler leads, the keeper behind the stumps
## joins, and the umpire then gives the decision.
func _appeal_from_fielding_side() -> void:
	if bowler_actor and is_instance_valid(bowler_actor):
		bowler_actor.play("appeal", 0.1)
	if keeper_actor and is_instance_valid(keeper_actor):
		keeper_actor.play("appeal", 0.12)


## After a wicket: the fielding side celebrates, the umpire raises the finger,
## the dismissed batter walks off with his head down.
func _dismissal_reactions(dismissed: PlayerActor) -> void:
	if dismissed and is_instance_valid(dismissed):
		dismissed.play("idle", 0.2)
	if bowler_actor and is_instance_valid(bowler_actor):
		bowler_actor.celebrate()
	if keeper_actor and is_instance_valid(keeper_actor):
		keeper_actor.play("celebrate", 0.2)
	# the two closest fielders run in and join the celebration
	var flat := Vector3(ball.position.x, 0.0, ball.position.z)
	var spots: Array = []
	for f in field_actors:
		if f and is_instance_valid(f):
			spots.append(f.global_position)
	var order := FieldingAI.nearest_indices(spots, flat, 2)
	for i in order:
		var idx := int(i)
		if idx >= 0 and idx < field_actors.size():
			var f2: PlayerActor = field_actors[idx]
			if f2 and is_instance_valid(f2):
				f2.play("celebrate", 0.2)
	if umpire_actor and is_instance_valid(umpire_actor):
		umpire_actor.play("signal_out", 0.12)
	if cap_actions:
		_action_shot("celebrate")


## A boundary: the umpire signals it, the non-striker claps the shot.
func _boundary_reactions(six: bool) -> void:
	if umpire_actor and is_instance_valid(umpire_actor):
		umpire_actor.play("signal_six" if six else "signal_four", 0.12)
	if nonstriker_actor and is_instance_valid(nonstriker_actor):
		nonstriker_actor.play("clap", 0.15)


func _swing_clip(clip: String) -> void:
	if striker_actor == null:
		return
	striker_actor.play(clip, 0.08)
	if striker_actor.anim != null:
		striker_actor.anim.seek(maxf(GlbAnim.CONTACT_T - 0.20, 0.0), true)


func _resolve_contact(err: float, shot_name: String, aim: float, is_ai: bool) -> void:
	# the ball is only "resolved" once it has actually left the bat: a swing and
	# a miss leaves it running on to the stumps
	var squad: Array = GameData.playing_eleven(rules.batting_team())
	var si := rules.striker_index
	var skill := 0.75
	if si >= 0 and si < squad.size():
		skill = float(squad[si]["bat"]) / 100.0
	var diff := 1.0 if is_ai else GameData.difficulty_scale()
	var q: float = BattingPhysics.timing_quality(err, shot_name, skill, diff)
	var length := _delivery_length()
	var bx := ball.at_bat_x
	var suit: float = BattingPhysics.suitability(shot_name, length, bx, delivery_kind)
	# the ball that is still 10 cm away from the bat when the stroke finishes
	# has not been hit at all
	if swing_err > 0.30 or ball.position.z < BAT_Z - 0.5:
		shot_kind = "miss"
		_missed_swing()
		contact_pending = false
		return
	if debug_match:
		print("CONTACT | err %.3f | q %.2f | suit %.2f | len %.1f (%s) | line %s | shot %s | ai %s" % [
			err, q, suit, length, BattingPhysics.length_name(length), BattingPhysics.line_name(bx), shot_name, str(is_ai)])
	var contact := _bat_contact_point()
	var edge := q > 0.0 and rng.randf() < BattingPhysics.edge_chance(shot_name, q, suit, bx)
	if q < 0.08:
		# beaten all ends up: the ball carries on past the bat
		shot_kind = "miss"
		_missed_swing()
		contact_pending = false
		if player_batting:
			hud.show_message("BEATEN!", Color(1.0, 0.6, 0.35), 1.0)
		return
	if edge:
		var ef: Dictionary = BattingPhysics.edge_flight(q, q > 0.42, ball.at_bat_vel, rng)
		ball.launch(contact, ef["vel"], true)
		shot_kind = "edge"
		live_control = q * 0.4
		AudioBank.play_bat(clampf(q, 0.1, 0.6), 0.4)
		hud.show_message("EDGED!", Color(1, 0.6, 0.3), 1.2)
		cam.shuffle(0.4)
	else:
		var st: Dictionary = BattingPhysics.stroke(shot_name, q, err, aim, suit, ball.at_bat_vel, skill, rng)
		ball.launch(contact, st["vel"], true)
		shot_kind = String(st["kind"])
		live_control = float(st["quality"])
		AudioBank.play_bat(q, q)
		var words := "MISSED"
		if q > 0.9:
			words = "PERFECT!"
		elif q > 0.75:
			words = "GREAT SHOT!"
		elif q > 0.55:
			words = "GOOD"
		elif q > 0.35:
			words = "THICK EDGE"
		elif q > 0.15:
			words = "EDGED"
		else:
			words = "SKIED!"
		hud.show_message(words, Color(1.0, 0.9, 0.4) if q > 0.6 else Color(1, 0.65, 0.4), 1.1)
		cam.shuffle(0.25 + q * 0.5)
	ball.hit_by_bat = true
	ball.bounce_count = 0
	shot_kind = shot_kind if shot_kind != "" else "clean"
	contact_pending = false
	resolved = true
	cam.focus(CameraRig.Mode.SHOT, BAT_POS)
	# the batter sets off for the runs he thinks are there
	if not player_batting or auto_play:
		run_target = _run_plan_now()
		run_hinted = true
	else:
		run_target = 0
		run_hinted = false
	state = St.INPLAY
	state_t = 0.0
	if cap_actions:
		_action_shot("contact")
	if debug_match:
		print("  -> INPLAY | kind %s | control %.2f | runs wanted %d" % [shot_kind, live_control, run_target])


## How many runs the batters can take: where the ball will come to rest and
## how long the nearest fielder needs to get there. 0..3.
func _run_plan_now() -> int:
	var pr: Dictionary = BattingPhysics.predict(ball.position, ball.velocity, StadiumBuilder.BOUNDARY_R)
	# when can the quickest fielder actually get to the ball? the same maths the
	# fielding AI uses, so the batters' judgement matches what happens
	var best_t := 99.0
	for f in field_actors:
		var it: Dictionary = FieldingAI.intercept_point(f.global_position, ball.position, ball.velocity, FieldingAI.CHASE_SPEED)
		var tt := float(it.get("time", -1.0))
		if tt >= 0.0:
			best_t = minf(best_t, tt)
	if keeper_actor and ball.position.z > BAT_Z and not ball.hit_by_bat:
		best_t = minf(best_t, 0.8)
	# a safety margin: batters do not gamble a second run on a fielder who is
	# nearly on the ball, which is where most run outs used to come from
	var gather := best_t + FieldingAI.gather_time(0.0, ball.velocity.length()) + 0.6
	return BattingPhysics.runs_worth(float(pr["rest_dist"]), gather, live_control)


## Distance from the ball to the nearest fielder, the number the batting AI uses.
func _nearest_fielder_dist() -> float:
	var fb := Vector3(ball.position.x, 0.0, ball.position.z)
	var best := 99.0
	for f in field_actors:
		best = minf(best, f.global_position.distance_to(fb))
	if keeper_actor:
		best = minf(best, keeper_actor.global_position.distance_to(fb))
	return best


## The ball has gone past the bat without being hit: bowled, leg before, a wide
## or the keeper.offered: the batter swung at it.
func _ball_passed_bat(offered: bool) -> void:
	if resolved:
		return
	resolved = true
	var pos := Vector3(ball.at_bat_x, ball.at_bat_y, BAT_Z)
	var vel := ball.at_bat_vel
	# a ball that is too wide or too high is a wide, unless it was hit
	var too_wide := absf(ball.at_bat_x) > 0.60
	var too_high := ball.at_bat_y > 1.55
	if (too_wide or too_high) and not ball.hit_by_bat:
		_extra_ball("wide")
		return
	var would: Dictionary = BattingPhysics.would_hit_stumps(pos, vel)
	if bool(would["hit"]):
		_wicket_bowled(not offered)
		return
	# the ball struck the pads in front of the stumps: an appeal for leg before
	var pad := absf(ball.at_bat_x) < 0.34 and ball.at_bat_y < 0.62
	if pad:
		var lb: Dictionary = BattingPhysics.lbw_possible(pitch_point.x, true, offered)
		# the umpire gives most of them, and the close ones go with the bowler
		var give := 0.62 + (0.18 if absf(ball.at_bat_x) < 0.16 else 0.0)
		if bool(lb["out"]) and rng.randf() < give:
			_wicket_lbw()
			return
	if pad:
		# the ball rolled off the pads: leg byes
		if rng.randf() < 0.28:
			hud.show_message("LEG BYES", Color(0.85, 0.9, 1.0), 1.3)
			ball.stop()
			resolved = true
			_finish_ball({"extra": "legbye", "runs": 1, "bowler": _bowler_name()})
			return
	_keeper_takes()


## A wide or a no ball, decided by the ball itself rather than a dice roll.
func _extra_ball(kind: String) -> void:
	ball.stop()
	resolved = true
	if kind == "wide":
		hud.show_message("WIDE", Color(1.0, 0.85, 0.4), 1.4)
		hud.set_commentary("Wide down the leg side." if ball.at_bat_x < 0.0 else "Wide outside off.")
		AudioBank.play("ui_click", -14.0)
		_finish_ball({"extra": "wide", "runs": 0, "bowler": _bowler_name()})
	else:
		hud.show_message("NO BALL", Color(1.0, 0.8, 0.4), 1.4)
		hud.set_commentary("No ball! Free hit coming up.")
		_finish_ball({"extra": "noball", "runs": 0, "bowler": _bowler_name()})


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


func _wicket_bowled(left_alone: bool = false) -> void:
	ball.stop()
	AudioBank.play("stumps", -2.0)
	cam.shuffle(1.0)
	if left_alone:
		hud.set_commentary("Bowled him! He let it go and it hit the stumps.")
	# runs completed before the ball bowled him still count, as in the laws
	_settle_running(true)
	_finish_ball({"wicket": true, "wicket_type": "bowled", "bowler": _bowler_name(), "runs": runs_done, "batter_runs": runs_done})


## Leg before wicket: the ball was hitting the stumps and struck the pads.
func _wicket_lbw() -> void:
	ball.stop()
	AudioBank.play("wicket", -3.0)
	cam.shuffle(0.8)
	_appeal_from_fielding_side()
	hud.show_message("LBW!", Color(1.0, 0.4, 0.3), 1.8)
	hud.set_commentary("That is plumb! Leg before wicket.")
	_settle_running(false)
	_finish_ball({"wicket": true, "wicket_type": "lbw", "bowler": _bowler_name(), "runs": runs_done, "batter_runs": runs_done})


func _keeper_takes() -> void:
	if debug_match:
		print("KEEPER TAKES | state %d | z %.2f | y %.2f | resolved %s | hit %s" % [state, ball.position.z, ball.position.y, str(resolved), str(ball.hit_by_bat)])
	# an edged ball is only caught if the keeper can actually reach it; a ball
	# flying over his head runs away for byes
	var reachable := ball.position.y < 1.75 and absf(ball.position.x) < 1.35
	if ball.hit_by_bat and shot_kind == "edge":
		if reachable:
			ball.stop()
			keeper_actor.play("catch", 0.1)
			AudioBank.play("catch", -5.0)
			_caught_by(keeper_actor)
			return
		# through the slips for runs
		ball.active = true
	if ball.hit_by_bat:
		ball.stop()
		keeper_actor.play("catch", 0.1)
		AudioBank.play("catch", -6.0)
		_settle_running(true)
		_finish_ball({"runs": runs_done, "batter_runs": runs_done, "bowler": _bowler_name()})
		return
	# the ball beat the bat and is still going: the keeper gathers it
	ball.stop()
	keeper_actor.play("catch", 0.1)
	var was_swing := swing_pressed or ai_swing_planned
	if was_swing and not resolved:
		resolved = true
	# the keeper can miss a ball that is very wide or very high
	var byes := 0
	if absf(ball.at_bat_x) > 0.52 or ball.at_bat_y > 1.5:
		if rng.randf() < 0.22:
			byes = 1 + (1 if rng.randf() < 0.2 else 0)
	if byes > 0:
		hud.show_message("BYES" if not was_swing else "BYES", Color(0.8, 0.9, 1.0), 1.4)
		AudioBank.play("catch", -6.0)
		_finish_ball({"extra": "bye", "runs": byes, "bowler": _bowler_name()})
		return
	AudioBank.play("catch", -6.0)
	# a run through to the keeper counts if the batters were past the middle
	_settle_running(true)
	var res := {"runs": runs_done, "bowler": _bowler_name()}
	if pending_extra != "":
		res["extra"] = pending_extra
		res["runs"] = 0
	else:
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

	# catch: the closest fielder gets under the ball, and sometimes shells it.
	# Nobody can catch the ball while it is still coming off the bat, so the
	# first moments of the shot are skipped, and the keeper only catches a ball
	# that has gone behind the stumps.
	if state_t > 0.16 and ball.bounce_count == 0 and ball.position.y > 0.30 and ball.position.y < 3.2:
		var flat_ball := Vector3(ball.position.x, 0, ball.position.z)
		var near: PlayerActor = null
		var near_d := 1e9
		for f in field_actors:
			var fd: float = f.global_position.distance_to(flat_ball)
			if fd < near_d:
				near_d = fd
				near = f
		if keeper_actor and ball.position.z > BAT_Z + 1.0:
			var kd: float = keeper_actor.global_position.distance_to(flat_ball)
			if kd < near_d:
				near_d = kd
				near = keeper_actor
		if near != null and near_d <= FieldingAI.catch_reach(FieldingAI.fielder_skill(float(near.player_data.get("bowl", 70)))):
			var skill := FieldingAI.fielder_skill(float(near.player_data.get("bowl", 70)))
			if not FieldingAI.catch_in_reach(near_d, ball.position.y, skill):
				pass
			elif ball.position.y < 2.6:
				# a ball travelling at 25 m/s is only in a fielder's reach for a
				# split second, so he does not even get a hand to most of them
				var speed := ball.velocity.length()
				# a ball coming down out of the sky is catchable; a flat, rising
				# drive is past a fielder before he can move
				var descend := clampf(-ball.velocity.y / 8.0, 0.0, 1.0)
				var attempt := clampf(0.18 + 0.72 * descend + 0.22 * skill, 0.15, 0.95)
				attempt *= clampf(1.15 - speed / 70.0, 0.55, 1.0)
				if rng.randf() < attempt:
					var drop := FieldingAI.catch_drop_chance(near_d, speed, skill)
					if rng.randf() < drop:
						_dropped_by(near)
					else:
						_caught_by(near)
					return

	# the player calls each run with the R key while the ball is live
	if Input.is_action_just_pressed("run_between"):
		_request_run()
	# the batters take the next run of the plan once they are ready
	if run_target > runs_done and not running and run_turn_t <= 0.0:
		_start_run_leg()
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
	var inter: Dictionary = FieldingAI.intercept_point(Vector3.ZERO, ball.position, ball.velocity, FieldingAI.CHASE_SPEED)
	var target: Vector3 = inter.get("point", FieldingAI.lead_point(ball.position, ball.velocity))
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
	const RUN_PACE := 7.0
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
	# a throw goes to the end a batter is running to, but only when that batter
	# is genuinely short of his ground: otherwise the ball goes to the keeper
	if running:
		var runner: PlayerActor = striker_actor if signf(run_striker_to.z) != signf(striker_actor.global_position.z) else nonstriker_actor
		var run_to: Vector3 = run_striker_to if runner == striker_actor else run_nonstriker_to
		var gap: float = FieldingAI.shortfall(run_to, runner.global_position)
		var throw_t: float = FieldingAI.throw_duration(f.global_position.distance_to(run_to))
		var runner_speed := 7.0
		# will he be home before the ball? if yes, there is nothing to throw at
		if gap > runner_speed * throw_t + 3.2:
			target = Vector3(0.0, 0.0, run_to.z)
		else:
			target = Vector3(0.0, 0.0, -run_to.z)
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
	var hit := rng.randf() < FieldingAI.direct_hit_chance(throw_quality, throw_dist, throw_skill)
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
	# a hitter a stride from home is not run out by every direct hit: the throw
	# and the batter are racing, and only a clear shortfall loses the race
	var short_of := man != null and man.global_position.distance_to(man_to) > 2.0
	var shortfall := 0.0
	if man != null:
		shortfall = FieldingAI.shortfall(man_to, man.global_position)
	# a direct hit does not mean a certain run out: it is a race, and a batter
	# only a stride short can still be home. How far short he is decides it.
	var chance := 0.0
	if hit and short_of and man != null:
		chance = clampf(0.28 + shortfall * 0.45, 0.22, 0.85)
	var runout := hit and short_of and man != null and rng.randf() < chance
	if debug_match:
		print("THROW LANDED by %s | quality %.2f | %s | runs %d | danger %s | runout %.2f %s" % [
			throw_name, throw_quality, "stumps" if hit else "wide", runs_done,
			man.name if man != null else "none", chance, "YES" if runout else "no"])
	if runout:
		# runs the batters had already completed stand; the one in progress does not
		var runs_before := runs_done
		_settle_running(false)
		hud.show_message("RUN OUT!", Color(1, 0.35, 0.3), 2.2)
		cam.shuffle(0.7)
		AudioBank.play("stumps", -3.0)
		# beaten by the throw, short of the crease
		man.play("dive", 0.1)
		man.face_point(throw_to, true)
		_finish_ball({"wicket": true, "wicket_type": "runout", "fielder": throw_name,
			"runs": runs_before, "batter_runs": runs_before, "bowler": _bowler_name(),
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


## A run is called by the player with the R key: each press queues one more
## run, so two presses mean an easy two. The batting AI does the same by itself.
func _request_run() -> void:
	if state != St.INPLAY and state != St.THROW:
		return
	if run_target <= runs_done:
		run_target = runs_done + 1
	if running or run_turn_t > 0.0:
		return
	_start_run_leg()


func _start_run_leg() -> void:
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
	if dead_ball:
		return
	dead_ball = true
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
	# on a no ball, and on the free hit that follows it, only a run out stands
	var free_hit_now := bool(rules.current()["free_hit"])
	if bool(res.get("wicket", false)) and String(res.get("wicket_type", "")) != "runout":
		if no_ball or free_hit_now:
			if debug_match:
				print("NOT OUT: %s not allowed on a %s" % [res.get("wicket_type", ""), "no ball" if no_ball else "free hit"])
			res["wicket"] = false
			res.erase("wicket_type")
			res["wicket_denied"] = true
	if no_ball and String(res.get("extra", "")) == "":
		res["extra"] = "noball"
		res["runs"] = int(res.get("runs", 0))
	var event := rules.deliver(res)
	# the stand: runs since the last wicket, and the balls it has lasted
	if bool(event.get("wicket", false)):
		partnership_runs = 0
		partnership_balls = 0
	else:
		partnership_runs += int(event.get("runs", 0))
		if String(event.get("extra", "")) not in ["wide", "noball"]:
			partnership_balls += 1
	# the over is over: note who bowled it, so he cannot bowl the next one
	if bool(event.get("over_done", false)):
		var bn := _bowler_name()
		bowler_overs[bn] = int(bowler_overs.get(bn, 0)) + 1
		last_over_bowler = bn
	if String(event.get("text", "")) == "":
		match int(event.get("boundary", 0)):
			4: event["text"] = "FOUR"
			6: event["text"] = "SIX"
			_:
				var rr := int(event.get("runs", 0))
				event["text"] = "No run" if rr == 0 else ("%d run" % rr if rr == 1 else "%d runs" % rr)
	# --SIM-TOOL-START : one line per ball, for balance testing
	if sim_report:
		var _c: Dictionary = rules.current()
		print("SIMBALL f=%d in=%d.%d bat=%s res=%s runs=%s w=%s wtype=%s extra=%s bnd=%s shot=%s score=%d/%d" % [
			_sim_frames, rules.innings_index, int(_c["balls"]) / 6, "P" if player_batting else "AI",
			str(event.get("text", "")), str(event.get("runs", 0)), str(event.get("wicket", false)),
			str(res.get("wicket_type", "")), str(event.get("extra", "")),
			str(event.get("boundary", 0)), swing_shot if player_batting else ai_shot,
			int(rules.current()["runs"]), int(rules.current()["wickets"])])
	# --SIM-TOOL-END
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
			walk_off_actor = dismissed
		_dismissal_reactions(dismissed)
		if batter != "":
			hud.set_commentary("OUT! %s %s is out." % [txt, batter])
		else:
			hud.set_commentary("OUT! %s" % txt)
	elif int(event.get("boundary", 0)) == 6:
		hud.set_commentary("SIX!%s goes big." % who if batter != "" else "SIX! That is in the stands.")
		_boundary_reactions(true)
	elif int(event.get("boundary", 0)) == 4:
		hud.set_commentary("FOUR!%s finds the gap." % who if batter != "" else "FOUR! Well placed.")
		_boundary_reactions(false)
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
	# The batter who has just hit the ball away kicks it out of the way, so a
	# dead ball never lies on the pitch. Done once, after a scored ball.
	if not ball_kicked and state_t > 0.35 and ball.visible and (ball.hit_by_bat or runs_done > 0 or pending_extra != ""):
		ball_kicked = true
		ball.stop()
		var away := Vector3(randf_range(-1.0, 1.0), 0.0, 1.0).normalized() * randf_range(2.2, 3.2)
		ball.velocity = away + Vector3(0.0, 1.1, 0.0)
		ball.active = true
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
	if dead_result.get("innings_end", false) or rules.current().get("ended", false):
		state = St.BREAK
		state_t = 0.0
		var txt: String = str(dead_result.get("result", "Innings over"))
		# the innings that just ended is done: no late ball can be added to it
		dead_result = {}
		var rain_msg := _try_rain_cut()
		if rules.super_over:
			hud.show_message("SUPER OVER", Color(1.0, 0.85, 0.4), 3.0)
		elif rain_msg != "":
			hud.show_message("RAIN - DLS TARGET", Color(0.6, 0.85, 1.0), 3.0)
		else:
			hud.show_message("INNINGS OVER", Color(0.75, 0.9, 1.0), 3.0)
		hud.show_break_card(rules, "INNINGS BREAK")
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
	# End of an over: a short break, the way the real game has one. The
	# batters have changed ends, so they walk across, and the field moves.
	if bool(dead_result.get("over_done", false)) and not over_break_done:
		over_break_done = true
		state = St.OVER_BREAK
		state_t = 0.0
		_show_over_card()
		return
	_begin_between()


## The card between two overs: the over just bowled and the match situation.
func _show_over_card() -> void:
	var c: Dictionary = rules.current()
	var n: int = int(c["balls"]) / 6
	var tl: Array = c["timeline"]
	var runs := 0
	var wkts := 0
	var shown: Array = []
	for k in range(tl.size() - 1, -1, -1):
		var e: Dictionary = tl[k]
		runs += int(e.get("runs", 0))
		if e.get("wicket", false):
			wkts += 1
		shown.push_front("W" if e.get("wicket", false) else str(e.get("runs", 0)))
		if e.get("over_done", false):
			break
	var msg := "END OF OVER %d  •  %d run%s%s  •  %s" % [n, runs, "" if runs == 1 else "s", "" if wkts == 0 else "  •  %d wicket%s" % [wkts, "" if wkts == 1 else "s"], rules.score_text()]
	if rules.target > 0:
		var need: int = maxi(rules.target - int(c["runs"]), 0)
		var left: int = maxi(rules.overs_limit() * 6 - int(c["balls"]), 0)
		msg += "   |   need %d from %d balls" % [need, left]
	hud.show_message(msg, Color(0.75, 0.9, 1.0), 2.6)
	hud.set_commentary("%s after %d over%s." % [rules.score_text(), n, "" if n == 1 else "s"])
	if debug_match:
		print("OVER BREAK after over %d | %s | this over: %d runs, %d wickets [%s]" % [n, rules.score_text(), runs, wkts, " ".join(PackedStringArray(shown))])


func _process_over_break(delta: float) -> void:
	# the batters change ends and the bowler walks back to his mark
	if striker_actor and is_instance_valid(striker_actor):
		striker_actor.walk_to(Vector3(STRIKER_SPOT.x, 0.0, STRIKER_SPOT.z), delta, false)
	if nonstriker_actor and is_instance_valid(nonstriker_actor):
		nonstriker_actor.walk_to(Vector3(NONSTRIKER_SPOT.x, 0.0, NONSTRIKER_SPOT.z), delta, false)
	if bowler_actor and is_instance_valid(bowler_actor):
		bowler_actor.walk_to(BOWLER_START, delta, false)
	if state_t < 2.8:
		return
	_begin_between()


func _show_summary() -> void:
	state = St.SUMMARY
	# a practice session has no result to win or lose
	if mode_key == "Practice" and not rules.innings.is_empty():
		var inn0: Dictionary = rules.innings[0]
		rules.result_text = "PRACTICE SESSION  ·  %d/%d in %d.%d overs" % [int(inn0["runs"]), int(inn0["wickets"]), int(inn0["balls"]) / 6, int(inn0["balls"]) % 6]
	# --SIM-TOOL-START
	if sim_result_path != "":
		var _f := FileAccess.open(sim_result_path, FileAccess.WRITE)
		if _f:
			var _inn: Array = []
			for i in rules.innings:
				_inn.append({"team": i["batting_team"], "runs": i["runs"], "wickets": i["wickets"], "balls": i["balls"], "super": i.get("super", false)})
			_f.store_string(JSON.stringify({"result": rules.result_text, "innings": _inn, "target": rules.target}))
			_f.close()
	if sim_quit:
		print("SIMDONE ", rules.result_text)
		get_tree().quit(0)
	# --SIM-TOOL-END
	if debug_match:
		print("MATCH OVER: ", rules.result_text, " | innings:", rules.innings.size())
	_apply_career()
	hud.show_summary(rules)
	var motm := man_of_the_match()
	if motm != "":
		hud.append_summary("[center][color=#ffd966][b]MAN OF THE MATCH:  %s[/b][/color][/center]\n" % motm)
		GameData.last_result = {"text": rules.result_text, "motm": motm}
	hud.update_score(rules)
	GameData.last_result = {"text": rules.result_text}


## The best individual match: runs scored plus twenty for every wicket, so a
## bowler with a five for is not beaten by a pretty twenty.
func man_of_the_match() -> String:
	var best_name := ""
	var best_score := -1.0
	var best_line := ""
	var idx := 0
	for inn in rules.innings:
		var table: Array = batter_name_table.get(idx, [])
		for k in inn["batting"].keys():
			var b: Dictionary = inn["batting"][k]
			var nm := String(table[int(k)]) if int(k) < table.size() else ""
			if nm == "":
				continue
			var sc := float(b["runs"]) + 0.5 * float(b["fours"]) + 1.0 * float(b["sixes"])
			if sc > best_score:
				best_score = sc
				best_name = nm
				best_line = "%d (%d)" % [int(b["runs"]), int(b["balls"])]
		for bname in inn["bowling"].keys():
			var bw: Dictionary = inn["bowling"][bname]
			var sc2 := 22.0 * float(bw["wickets"]) - 0.35 * float(bw["runs"])
			if sc2 > best_score:
				best_score = sc2
				best_name = String(bname)
				best_line = "%d/%d" % [int(bw["wickets"]), int(bw["runs"])]
		idx += 1
	if best_name == "":
		return ""
	return "%s  (%s)" % [best_name, best_line]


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
	# the World Cup: a win or a loss goes on the record, and five matches make a cup
	if mode_key == "WorldCup":
		GameData.profile["wc_played"] = int(GameData.profile.get("wc_played", 0)) + 1
		if rules.result_text.contains(player_team + " won"):
			GameData.profile["wc_wins"] = int(GameData.profile.get("wc_wins", 0)) + 1
		if int(GameData.profile["wc_played"]) >= 5 and int(GameData.profile["wc_wins"]) >= 4:
			GameData.profile["wc_champion"] = true
			var tr: Array = GameData.profile.get("trophies", [])
			if not tr.has("World Cup"):
				tr.append("World Cup")
				GameData.profile["trophies"] = tr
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
	if over_bowler_idx >= 0:
		return over_bowler_idx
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
		"kind": "spin" if tname in ["OFF SPIN", "LEG SPIN", "GOOGLY"] else "pace",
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
	# a line of -1 is a metre down the leg side, +1 a metre outside off
	var x_b := clampf(line, -1.4, 1.4) * 0.62
	var dz := z_b - rel.z
	if dz < 1.0:
		dz = 1.0
	var t_b := dz / spd
	var vy := (0.05 - rel.y + 0.5 * 9.81 * t_b * t_b) / t_b
	var vx := (x_b - rel.x) / t_b
	var vel := Vector3(vx, vy, spd)
	ball.swing = float(d["swing"])
	ball.spin = float(d["spin"])
	ball.delivery_kind = String(d.get("kind", "pace"))
	# the surface the match is played on changes the bounce
	var pitch_type := String(stadium.get("pitch_type", "balanced"))
	ball.pitch_bounce = 1.04 if delivery_kind == "pace" else 0.98
	if pitch_type == "pace":
		ball.pitch_bounce *= 1.06
	elif pitch_type == "spin":
		ball.pitch_bounce *= 0.94
	ball.outfield_drag = 1.0
	ball.launch(rel, vel, true)
	ball.rotation = Vector3.ZERO
	no_ball = overstep or pending_extra == "noball"
	if no_ball:
		pending_extra = ""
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
	# the situation: run rate, par, what is needed, the stand
	var c: Dictionary = rules.current()
	var balls := int(c["balls"])
	var runs := int(c["runs"])
	var crr := 0.0 if balls == 0 else float(runs) * 6.0 / float(balls)
	var parts: Array = ["CRR %.2f" % crr]
	if rules.target > 0:
		var need := maxi(rules.target - runs, 0)
		var left := maxi(overs_limit * 6 - balls, 0)
		var req := CricketLaws.required_rate(runs, int(c["wickets"]), balls, overs_limit, rules.target)
		parts.append("REQ %.2f" % req if left > 0 and need > 0 else "TARGET REACHED")
		if left > 0 and need > 0:
			parts.append("need %d off %d" % [need, left])
	else:
		parts.append("PAR %d" % int(CricketLaws.par_runs(balls, overs_limit)))
	parts.append("stand %d(%d)" % [partnership_runs, partnership_balls])
	var bn := _bowler_name()
	var bc: Dictionary = c["bowling"].get(bn, {})
	if not bc.is_empty():
		parts.append("%s %d.%d-%d-%d" % [bn.split(" ")[0], int(bc["balls"]) / 6, int(bc["balls"]) % 6, int(bc["runs"]), int(bc["wickets"])])
	hud.set_match_info("   ·   ".join(PackedStringArray(parts)))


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
