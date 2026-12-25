extends Node3D
## Main menu, mode select, team select, stadium and settings, toss, career and tournament.

var cfg := {
	"mode": "Quick Match",
	"overs": 10,
	"player_team": "India",
	"opp_team": "Australia",
	"stadium": 0,
	"weather": "Clear",
	"time_of_day": "Evening",
	"player_bats_first": true,
}

var cam: Camera3D
var ui: CanvasLayer
var screen: Control
var bg_stadium: Dictionary = {}
var orbit := 0.0
var toss_coin := ""
var tourney_active := false


func _ready() -> void:
	SaveSystem.load_game()
	cfg["weather"] = GameData.settings["weather"]
	cfg["time_of_day"] = "Evening"
	_build_background()
	_build_ui()
	show_home()
	AudioBank.play("cheer_short", -12.0)
	if "--capture-menu" in OS.get_cmdline_user_args():
		_capture_menu_later()
	if "--auto-match" in OS.get_cmdline_user_args():
		cfg["player_team"] = "India"
		cfg["opp_team"] = "Australia"
		cfg["mode"] = "T10"
		cfg["overs"] = 1
		# --overs=N lets a quick auto match use a longer format.
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--overs="):
				cfg["overs"] = maxi(1, int(arg.trim_prefix("--overs=")))
		cfg["player_bats_first"] = "--auto-bowl" not in OS.get_cmdline_user_args()
		# --auto-diff=X : debug only, so test runs don't depend on the saved settings
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--auto-diff="):
				GameData.settings["difficulty"] = arg.trim_prefix("--auto-diff=")
			elif arg.begins_with("--auto-weather="):
				cfg["weather"] = arg.trim_prefix("--auto-weather=")
			elif arg.begins_with("--auto-mode="):
				cfg["mode"] = arg.trim_prefix("--auto-mode=")
		cfg["time_of_day"] = "Day"
		start_match.call_deferred()


func _capture_menu_later() -> void:
	await get_tree().create_timer(3.0).timeout
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png("user://menu_cap.png")
		print("MENU_CAPTURE_OK fps=", Engine.get_frames_per_second())
	get_tree().quit(0)


func _build_background() -> void:
	bg_stadium = StadiumBuilder.build(self, {
		"pitch": "balanced", "capacity": 3200, "crowd": true,
		"weather": "Clear", "time_of_day": "Evening", "shadows": false,
	})
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.position = Vector3(0, 22, 78)
	add_child(cam)
	cam.make_current()
	# hide the big screen text for the menu
	if bg_stadium.has("screen_text"):
		bg_stadium["screen_text"].text = "CAREER  •  TOURNAMENT  •  WORLD CUP"


func _process(delta: float) -> void:
	orbit += delta * 0.06
	var r := 74.0
	cam.position = Vector3(sin(orbit) * r, 20.0 + sin(orbit * 1.7) * 3.0, cos(orbit) * r)
	cam.look_at(Vector3(0, 5.0, 0), Vector3.UP)


func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.03, 0.06, 0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bg)
	screen = Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(screen)


func _clear() -> void:
	for c in screen.get_children():
		c.queue_free()


func _panel(bg: Color = Color(0.02, 0.05, 0.1, 0.82)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(0.95, 0.8, 0.4, 0.35)
	s.set_border_width_all(1)
	s.set_corner_radius_all(14)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 22
	s.content_margin_bottom = 22
	p.add_theme_stylebox_override("panel", s)
	return p


func _label(text: String, size: int, color: Color = Color(1, 1, 1), bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 6)
	return l


func _button(text: String, cb: Callable, w: float = 360.0, h: float = 52.0, accent: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 0.9, 0.55))
	var base := Color(0.09, 0.18, 0.34) if not accent else Color(0.55, 0.35, 0.08)
	var n := StyleBoxFlat.new()
	n.bg_color = base
	n.set_corner_radius_all(9)
	n.border_color = Color(1, 1, 1, 0.12)
	n.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", n)
	var hov := n.duplicate()
	hov.bg_color = base.lightened(0.22)
	hov.border_color = Color(0.95, 0.8, 0.35, 0.9)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.pressed.connect(func(): AudioBank.play_ui(); cb.call())
	return b


func _screen_box(title: String, subtitle: String = "") -> VBoxContainer:
	_clear()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var p := _panel()
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var t := _label(title, 38, Color(0.98, 0.86, 0.45), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if subtitle != "":
		var s := _label(subtitle, 17, Color(0.85, 0.9, 1.0))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(1, 8)
	v.add_child(spacer)
	return v


# ---------------------------------------------------------------- home

func show_home() -> void:
	var v := _screen_box("MAHADEV CRICKET 3D", "Full 3D cricket simulation  •  bat, bowl, field  •  keyboard and mouse")
	var b1 := _button("PLAY NOW", func(): cfg["mode"] = "Quick Match"; cfg["overs"] = 10; show_teams(), 420, 60, true)
	v.add_child(b1)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	grid.add_child(_button("MATCH MODES", show_modes, 205, 48))
	grid.add_child(_button("TEAMS", show_teams, 205, 48))
	grid.add_child(_button("WORLD CUP", show_tournament, 205, 48))
	grid.add_child(_button("CAREER", show_career, 205, 48))
	grid.add_child(_button("SETTINGS", show_settings, 205, 48))
	grid.add_child(_button("CONTROLS", show_controls, 205, 48))
	var info := _label("Built with Godot 4  •  %d stadiums  •  %d teams  •  all players are fictional" % [GameData.STADIUMS.size(), GameData.TEAM_ORDER.size()], 15, Color(0.8, 0.85, 0.95))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)


func show_modes() -> void:
	var v := _screen_box("MATCH MODES", "Pick the format. Test and ODI need a long innings.")
	var modes: Array = GameData.MODES.keys()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for m in modes:
		var overs: int = int(GameData.MODES[m]["overs"])
		var label := str(m)
		grid.add_child(_button(label, _on_mode_pressed.bind(label, overs), 200, 46))
	var back := _button("BACK", show_home, 200, 42)
	v.add_child(back)


func show_teams() -> void:
	var v := _screen_box("SELECT TEAMS", "Your team first, then the opponent.")
	var your := _label("YOUR TEAM: " + String(cfg["player_team"]), 20, Color(0.95, 0.85, 0.45), true)
	v.add_child(your)
	var g1 := GridContainer.new()
	g1.columns = 5
	g1.add_theme_constant_override("h_separation", 8)
	g1.add_theme_constant_override("v_separation", 8)
	v.add_child(g1)
	for t in GameData.TEAM_ORDER:
		var team := String(t)
		g1.add_child(_button(team, _on_your_team.bind(team), 160, 40))
	var opp := _label("OPPONENT: " + String(cfg["opp_team"]), 20, Color(0.95, 0.85, 0.45), true)
	v.add_child(opp)
	var g2 := GridContainer.new()
	g2.columns = 5
	g2.add_theme_constant_override("h_separation", 8)
	g2.add_theme_constant_override("v_separation", 8)
	v.add_child(g2)
	for t2 in GameData.TEAM_ORDER:
		var team2 := String(t2)
		g2.add_child(_button(team2, _on_opp_team.bind(team2), 160, 40))
	var g3 := GridContainer.new()
	g3.columns = 3
	g3.add_theme_constant_override("h_separation", 10)
	v.add_child(g3)
	g3.add_child(_button("STADIUM", show_stadium, 150, 44))
	g3.add_child(_button("BACK", show_home, 150, 44))
	g3.add_child(_button("NEXT: TOSS", show_toss, 150, 44, true))


func show_stadium() -> void:
	var v := _screen_box("STADIUM & CONDITIONS", "Set the ground, the time and the weather.")
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	v.add_child(list)
	for i in GameData.STADIUMS.size():
		var s: Dictionary = GameData.STADIUMS[i]
		var idx := i
		var txt := "%s  •  %s  •  %s pitch" % [s["name"], s["city"], s["pitch"]]
		list.add_child(_button(txt, _on_stadium.bind(idx), 560, 40))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for tod in ["Day", "Evening", "Night"]:
		var t := String(tod)
		row.add_child(_button(t, _on_time.bind(t), 120, 38))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	v.add_child(row2)
	for w in ["Clear", "Cloudy", "Overcast", "Drizzle"]:
		var ww := String(w)
		row2.add_child(_button(ww, _on_weather.bind(ww), 120, 38))
	var back := _button("BACK", show_teams, 200, 42)
	v.add_child(back)


func show_settings() -> void:
	var v := _screen_box("SETTINGS", "These settings are saved to your computer.")
	v.add_child(_label("Graphics quality", 18, Color(0.9, 0.9, 1.0)))
	var gfx := OptionButton.new()
	gfx.add_theme_font_size_override("font_size", 17)
	gfx.custom_minimum_size = Vector2(380, 40)
	var opts := ["Low", "Medium", "High", "Ultra"]
	for o in opts:
		gfx.add_item(o)
	gfx.selected = max(0, opts.find(String(GameData.settings["graphics"])))
	gfx.item_selected.connect(func(i): GameData.set_setting("graphics", opts[i]))
	v.add_child(gfx)

	v.add_child(_label("Difficulty", 18, Color(0.9, 0.9, 1.0)))
	var diff := OptionButton.new()
	diff.add_theme_font_size_override("font_size", 17)
	diff.custom_minimum_size = Vector2(380, 40)
	var dopts := ["Rookie", "Pro", "Legend"]
	for o in dopts:
		diff.add_item(o)
	diff.selected = max(0, dopts.find(String(GameData.settings["difficulty"])))
	diff.item_selected.connect(func(i): GameData.set_setting("difficulty", dopts[i]))
	v.add_child(diff)

	v.add_child(_label("Sound effects", 18, Color(0.9, 0.9, 1.0)))
	var sfx := HSlider.new()
	sfx.min_value = 0.0
	sfx.max_value = 1.0
	sfx.step = 0.05
	sfx.value = float(GameData.settings["sfx"])
	sfx.custom_minimum_size = Vector2(380, 30)
	sfx.value_changed.connect(func(val): GameData.set_setting("sfx", val))
	v.add_child(sfx)

	var voice := CheckButton.new()
	voice.text = "Voice commentary"
	voice.button_pressed = bool(GameData.settings["commentary"])
	voice.add_theme_font_size_override("font_size", 18)
	voice.toggled.connect(func(on): GameData.set_setting("commentary", on))
	v.add_child(voice)

	var crowd := CheckButton.new()
	crowd.text = "Stadium crowd"
	crowd.button_pressed = bool(GameData.settings["crowd"])
	crowd.add_theme_font_size_override("font_size", 18)
	crowd.toggled.connect(func(on): GameData.set_setting("crowd", on))
	v.add_child(crowd)
	var shadows := CheckButton.new()
	shadows.text = "Shadows and ambient occlusion"
	shadows.button_pressed = bool(GameData.settings["shadows"])
	shadows.add_theme_font_size_override("font_size", 18)
	shadows.toggled.connect(func(on): GameData.set_setting("shadows", on))
	v.add_child(shadows)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	row.add_child(_button("SAVE", func(): SaveSystem.save_game(); show_home(), 180, 42))
	row.add_child(_button("BACK", show_home, 180, 42))


func show_controls() -> void:
	var v := _screen_box("CONTROLS", "Keyboard and mouse")
	var t := _label(
		"BATTING\n" +
		"  1  Cover Drive      2  Straight Drive\n" +
		"  3  Pull / Hook      4  Cut\n" +
		"  5  Sweep            6  Reverse Sweep\n" +
		"  7  Defend           8  Lofted Shot\n" +
		"  A / D  or mouse  -  aim left and right\n" +
		"  Time your press as the ball reaches the bat\n\n" +
		"BOWLING\n" +
		"  A / D  line        W / S  length\n" +
		"  1 Fast   2 Medium   3 Swing   4 Reverse  5 Off spin\n" +
		"  6 Leg spin   7 Googly   8 Yorker   9 Bouncer   0 Slower\n" +
		"  SPACE  start run-up, then SPACE in the green zone\n\n" +
		"GENERAL\n" +
		"  C  change camera     ESC  pause\n",
		17, Color(0.9, 0.93, 1.0))
	v.add_child(t)
	v.add_child(_button("BACK", show_home, 200, 42))


# ---------------------------------------------------------------- toss and start

func show_toss() -> void:
	var v := _screen_box("THE TOSS", "%s  vs  %s  •  %s  •  %s" % [cfg["player_team"], cfg["opp_team"], cfg["mode"], GameData.STADIUMS[int(cfg["stadium"])]["name"]])
	var coin := _label("Pick heads or tails", 20, Color(0.85, 0.9, 1.0))
	coin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(coin)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	row.add_child(_button("HEADS", func(): _do_toss(true), 160, 48, true))
	row.add_child(_button("TAILS", func(): _do_toss(false), 160, 48, true))
	var back := _button("BACK", show_teams, 200, 40)
	v.add_child(back)


func _do_toss(heads: bool) -> void:
	var flip := randf() < 0.5
	var won := flip == heads
	AudioBank.play("whistle", -8.0)
	var v := _screen_box("TOSS RESULT", "It was %s" % ("HEADS" if flip else "TAILS"))
	var msg := _label(("You won the toss!" if won else "%s won the toss." % cfg["opp_team"]), 22, Color(0.95, 0.86, 0.45), true)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(msg)
	if won:
		v.add_child(_button("BAT FIRST", func(): cfg["player_bats_first"] = true; start_match(), 320, 50, true))
		v.add_child(_button("BOWL FIRST", func(): cfg["player_bats_first"] = false; start_match(), 320, 50))
	else:
		var ai_bats := randf() < 0.5
		var note := _label("%s chose to %s first." % [cfg["opp_team"], "bat" if ai_bats else "bowl"], 18, Color(0.85, 0.9, 1.0))
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(note)
		v.add_child(_button("CONTINUE", func(): cfg["player_bats_first"] = not ai_bats; start_match(), 320, 50, true))


func start_match() -> void:
	cfg["difficulty"] = GameData.settings["difficulty"]
	GameData.pending_match = cfg.duplicate(true)
	SaveSystem.save_game()
	get_tree().change_scene_to_file("res://scenes/Match.tscn")


func start_career() -> void:
	cfg["opp_team"] = GameData.TEAM_ORDER[randi() % GameData.TEAM_ORDER.size()]
	while cfg["opp_team"] == cfg["player_team"]:
		cfg["opp_team"] = GameData.TEAM_ORDER[randi() % GameData.TEAM_ORDER.size()]
	cfg["mode"] = "Career"
	cfg["overs"] = 10
	show_toss()


func _start_tournament() -> void:
	cfg["overs"] = 10
	cfg["mode"] = "Tournament"
	cfg["opp_team"] = GameData.TEAM_ORDER[randi() % GameData.TEAM_ORDER.size()]
	while cfg["opp_team"] == cfg["player_team"]:
		cfg["opp_team"] = GameData.TEAM_ORDER[randi() % GameData.TEAM_ORDER.size()]
	show_toss()


const WC_MATCHES := 5
const WC_OVERS := 20


func _on_mode_pressed(label: String, overs: int) -> void:
	cfg["mode"] = label
	cfg["overs"] = overs
	tourney_active = false
	if label == "Career":
		start_career()
	else:
		show_teams()


## The World Cup: five twenty over matches against the other nations. The record
## is kept in the save file, so a cup can be played over several sittings.
func show_tournament() -> void:
	var p: Dictionary = GameData.profile
	var played := int(p.get("wc_played", 0))
	var wins := int(p.get("wc_wins", 0))
	var champion := bool(p.get("wc_champion", false))
	var title := "WORLD CUP"
	if champion:
		title = "WORLD CUP  —  CHAMPIONS"
	var v := _screen_box(title, "Five twenty over matches. Win four to lift the cup.")
	var line := _label("MATCH %d OF %d     ·     WON %d     ·     LOST %d" % [
		mini(played + 1, WC_MATCHES), WC_MATCHES, wins, maxi(played - wins, 0)], 22, Color(0.95, 0.85, 0.45), true)
	v.add_child(line)
	var next_opp := _next_wc_opponent(played)
	if champion:
		var done := _label("You have won the World Cup with %s. Start a new cup to play again." % String(cfg["player_team"]), 18, Color(0.75, 0.95, 0.75))
		v.add_child(done)
	elif played >= WC_MATCHES:
		var lost := _label("The cup is over: %d wins from %d matches. Start a new cup to try again." % [wins, WC_MATCHES], 18, Color(1.0, 0.8, 0.7))
		v.add_child(lost)
	else:
		var nxt := _label("NEXT MATCH:  %s  v  %s" % [String(cfg["player_team"]), next_opp], 20, Color(0.85, 0.92, 1.0))
		v.add_child(nxt)
		v.add_child(_button("PLAY MATCH  vs  " + next_opp, func(): _start_world_cup(next_opp), 420, 52, true))
	v.add_child(_button("START A NEW CUP", func(): _reset_world_cup(), 420, 44))
	v.add_child(_button("BACK", show_home, 420, 44))


func _next_wc_opponent(played: int) -> String:
	var order: Array = []
	for t in GameData.TEAM_ORDER:
		if String(t) != String(cfg["player_team"]):
			order.append(String(t))
	if order.is_empty():
		return String(cfg["player_team"])
	return String(order[played % order.size()])


func _reset_world_cup() -> void:
	GameData.profile["wc_played"] = 0
	GameData.profile["wc_wins"] = 0
	GameData.profile["wc_champion"] = false
	SaveSystem.save_game()
	show_tournament()


func _start_world_cup(opp: String) -> void:
	tourney_active = false
	cfg["mode"] = "World Cup"
	cfg["overs"] = WC_OVERS
	cfg["opp_team"] = opp
	show_toss()


func _on_your_team(team: String) -> void:
	cfg["player_team"] = team
	# a team cannot play itself: the opponent moves out of the way
	if String(cfg["opp_team"]) == team:
		cfg["opp_team"] = _another_team(team, String(cfg["opp_team"]))
	show_teams()


## A team that is not `avoid`, preferring `was`.
func _another_team(avoid: String, was: String = "") -> String:
	if was != "" and was != avoid:
		return was
	for t in GameData.TEAM_ORDER:
		if String(t) != avoid:
			return String(t)
	return avoid


func _on_opp_team(team: String) -> void:
	cfg["opp_team"] = team
	if String(cfg["player_team"]) == team:
		cfg["player_team"] = _another_team(team, String(cfg["player_team"]))
	show_teams()


func _on_stadium(idx: int) -> void:
	cfg["stadium"] = idx
	show_stadium()


func _on_time(t: String) -> void:
	cfg["time_of_day"] = t
	show_stadium()


func _on_weather(w: String) -> void:
	cfg["weather"] = w
	show_stadium()


func show_career() -> void:
	var p: Dictionary = GameData.profile
	var v := _screen_box("CAREER", "Season %d  •  %d matches  •  %d runs  •  %d wickets" % [
		int(p["career_season"]), int(p["career_matches"]), int(p["career_runs"]), int(p["career_wickets"])])
	var note := _label("A career match is 10 overs. Your runs and wickets are saved after every match. Win 5 matches to win a trophy.", 16, Color(0.85, 0.9, 1.0))
	v.add_child(note)
	v.add_child(_button("PLAY CAREER MATCH", start_career, 360, 50, true))
	v.add_child(_button("NEW CAREER", func(): SaveSystem.reset_career(); show_career(), 360, 44))
	v.add_child(_button("BACK", show_home, 360, 44))
