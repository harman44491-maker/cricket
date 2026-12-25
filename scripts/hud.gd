extends CanvasLayer
class_name MatchHUD
## In-match presentation: live scoreboard, over tracker, batter and bowler stats,
## timing/power meter, commentary ticker, pause menu and match summary.

signal pause_resumed
signal pause_quit
signal rematch_requested
signal summary_continue

var root: Control
var score_label: Label
var overs_label: Label
var target_label: Label
var info_label: Label
var tag_label: Label
var team_label: Label
var over_box: HBoxContainer
var bowler_label: Label
var batter_rows: VBoxContainer
var msg_label: Label
var comm_label: Label
var hint_label: Label
var meter_panel: PanelContainer
var meter_fill: ColorRect
var meter_zone: ColorRect
var meter_marker: ColorRect
var meter_label: Label
var power_label: Label
var cam_label: Label
var pause_panel: Control
var summary_panel: Control
var summary_text: RichTextLabel
var summary_title: Label
var msg_timer := 0.0
var _batting_mode := true
var _speed_label: Label
var break_panel: Control
var break_text: RichTextLabel
var break_title: Label


func _ready() -> void:
	layer = 10
	_build()


func _style(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _label(text: String, size: int, color: Color = Color(1, 1, 1), bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 6)
	return l


func _panel(pos: Vector2, size: Vector2, bg: Color = Color(0.03, 0.06, 0.12, 0.78), anchor_right: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(bg, Color(1, 1, 1, 0.12), 1))
	p.position = pos
	p.custom_minimum_size = size
	p.size = size
	if anchor_right:
		p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		p.position = Vector2(-size.x - pos.x, pos.y)
	root.add_child(p)
	return p


func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# ---- scoreboard (top-left) ----
	var sp := _panel(Vector2(24, 20), Vector2(470, 152))
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sv := VBoxContainer.new()
	sp.add_child(sv)
	team_label = _label("INDIA", 18, Color(0.95, 0.8, 0.35), true)
	sv.add_child(team_label)
	var sh := HBoxContainer.new()
	sv.add_child(sh)
	score_label = _label("0/0", 46, Color(1, 1, 1), true)
	sh.add_child(score_label)
	overs_label = _label("(0.0)", 24, Color(0.85, 0.9, 1.0))
	sh.add_child(overs_label)
	var spc := Control.new()
	spc.custom_minimum_size = Vector2(18, 1)
	sh.add_child(spc)
	tag_label = _label("", 18, Color(1, 0.5, 0.2), true)
	sh.add_child(tag_label)
	target_label = _label("", 18, Color(0.8, 0.95, 1.0))
	sv.add_child(target_label)
	# required rate, par score, partnership and the bowler's figures
	info_label = _label("", 16, Color(0.72, 0.9, 0.78))
	sv.add_child(info_label)

	# ---- over tracker (top-right) ----
	var op := _panel(Vector2(24, 20), Vector2(360, 98), Color(0.03, 0.06, 0.12, 0.78), true)
	op.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ov := VBoxContainer.new()
	op.add_child(ov)
	bowler_label = _label("Bowler", 18, Color(0.95, 0.8, 0.35), true)
	ov.add_child(bowler_label)
	over_box = HBoxContainer.new()
	over_box.add_theme_constant_override("separation", 5)
	ov.add_child(over_box)

	# ---- camera label ----
	cam_label = _label("CAM: BROADCAST  [C]", 15, Color(1, 1, 1, 0.8), true)
	cam_label.position = Vector2(28, 192)
	root.add_child(cam_label)

	# ---- batters panel (left) ----
	var bp := _panel(Vector2(24, 220), Vector2(340, 104), Color(0.03, 0.06, 0.12, 0.62))
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	batter_rows = VBoxContainer.new()
	bp.add_child(batter_rows)

	# ---- message banner ----
	msg_label = _label("", 64, Color(1, 0.85, 0.3), true)
	msg_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.anchor_left = 0.0
	msg_label.anchor_right = 1.0
	msg_label.offset_top = 120
	msg_label.offset_left = 0
	msg_label.offset_right = 0
	msg_label.add_theme_constant_override("outline_size", 10)
	root.add_child(msg_label)

	# ---- bowler speed / delivery info ----
	_speed_label = _label("", 22, Color(1, 1, 1), true)
	_speed_label.position = Vector2(26, 340)
	root.add_child(_speed_label)

	# ---- meter (bottom center) ----
	meter_panel = PanelContainer.new()
	meter_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.06, 0.12, 0.8), Color(1, 1, 1, 0.15), 1))
	meter_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	meter_panel.offset_left = -260
	meter_panel.offset_right = 260
	meter_panel.offset_top = -170
	meter_panel.offset_bottom = -92
	root.add_child(meter_panel)
	var mv := VBoxContainer.new()
	meter_panel.add_child(mv)
	meter_label = _label("TIMING", 15, Color(0.9, 0.95, 1.0))
	mv.add_child(meter_label)
	var track := Control.new()
	track.custom_minimum_size = Vector2(492, 26)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(track)
	var track_bg := ColorRect.new()
	track_bg.color = Color(0.12, 0.16, 0.22)
	track_bg.size = Vector2(492, 18)
	track_bg.position = Vector2(0, 4)
	track.add_child(track_bg)
	meter_zone = ColorRect.new()
	meter_zone.color = Color(0.2, 0.85, 0.35, 0.75)
	meter_zone.size = Vector2(120, 18)
	meter_zone.position = Vector2(186, 4)
	track.add_child(meter_zone)
	meter_fill = ColorRect.new()
	meter_fill.color = Color(1.0, 0.85, 0.3, 0.55)
	meter_fill.size = Vector2(0, 18)
	meter_fill.position = Vector2(0, 4)
	track.add_child(meter_fill)
	meter_marker = ColorRect.new()
	meter_marker.color = Color(1, 1, 1)
	meter_marker.size = Vector2(5, 26)
	meter_marker.position = Vector2(0, 0)
	track.add_child(meter_marker)
	power_label = _label("", 14, Color(1.0, 0.8, 0.3))
	mv.add_child(power_label)

	# ---- controls hint ----
	var hp := PanelContainer.new()
	hp.add_theme_stylebox_override("panel", _style(Color(0.02, 0.04, 0.08, 0.7), Color(1, 1, 1, 0.08), 1, 6))
	hp.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hp.anchor_left = 0.25
	hp.anchor_right = 0.75
	hp.offset_top = -104
	hp.offset_bottom = -70
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp)
	hint_label = _label("", 15, Color(0.94, 0.96, 1.0), true)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hp.add_child(hint_label)

	# ---- commentary ticker ----
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", _style(Color(0.02, 0.04, 0.08, 0.72), Color(1, 1, 1, 0.08), 1, 6))
	cp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cp.offset_left = 24
	cp.offset_right = 900
	cp.offset_top = -56
	cp.offset_bottom = -16
	cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cp)
	comm_label = _label("", 17, Color(0.95, 0.97, 1.0))
	comm_label.clip_text = true
	cp.add_child(comm_label)

	_build_pause()
	_build_summary()
	_build_break()


## The innings break: the scorecard of the innings just finished.
func _build_break() -> void:
	break_panel = Control.new()
	break_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	break_panel.visible = false
	break_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(break_panel)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _style(Color(0.05, 0.08, 0.15, 0.95), Color(0.95, 0.8, 0.35, 0.7), 2, 16))
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -400
	box.offset_right = 400
	box.offset_top = -250
	box.offset_bottom = 250
	break_panel.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)
	break_title = _label("INNINGS BREAK", 32, Color(0.95, 0.8, 0.35), true)
	break_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(break_title)
	break_text = RichTextLabel.new()
	break_text.bbcode_enabled = true
	break_text.custom_minimum_size = Vector2(760, 380)
	break_text.add_theme_font_size_override("normal_font_size", 17)
	v.add_child(break_text)


func _build_pause() -> void:
	pause_panel = Control.new()
	pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	root.add_child(pause_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(dim)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _style(Color(0.05, 0.08, 0.15, 0.96), Color(0.95, 0.8, 0.35, 0.6), 2, 16))
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -230
	box.offset_right = 230
	box.offset_top = -190
	box.offset_bottom = 190
	pause_panel.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	box.add_child(v)
	var t := _label("PAUSED", 40, Color(0.95, 0.8, 0.35), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b1 := _button("RESUME", func(): pause_panel.visible = false; pause_resumed.emit())
	v.add_child(b1)
	var b2 := _button("RESTART MATCH", func(): pause_panel.visible = false; rematch_requested.emit())
	v.add_child(b2)
	var b3 := _button("QUIT TO MAIN MENU", func(): pause_panel.visible = false; pause_quit.emit())
	v.add_child(b3)
	var note := _label("ESC  Pause / Resume      C  Camera\nBAT:  1-8  Shots    A/D  Aim    R  Run\nBOWL:  A/D  Line  W/S  Length  1-8  Type   SPACE  Bowl", 15, Color(0.85, 0.9, 1.0))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)


func _button(text: String, cb: Callable, color: Color = Color(0.12, 0.2, 0.38)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 46)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	var sb := _style(color, Color(1, 1, 1, 0.2), 1, 8)
	b.add_theme_stylebox_override("normal", sb)
	var hov := _style(color.lightened(0.2), Color(0.95, 0.8, 0.35), 1, 8)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.pressed.connect(func(): AudioBank.play_ui(); cb.call())
	return b


func _build_summary() -> void:
	summary_panel = Control.new()
	summary_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	summary_panel.visible = false
	root.add_child(summary_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	summary_panel.add_child(dim)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _style(Color(0.05, 0.08, 0.15, 0.97), Color(0.95, 0.8, 0.35, 0.7), 2, 16))
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -420
	box.offset_right = 420
	box.offset_top = -310
	box.offset_bottom = 310
	summary_panel.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)
	summary_title = _label("MATCH SUMMARY", 36, Color(0.95, 0.8, 0.35), true)
	summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(summary_title)
	summary_text = RichTextLabel.new()
	summary_text.bbcode_enabled = true
	summary_text.custom_minimum_size = Vector2(800, 390)
	summary_text.add_theme_font_size_override("normal_font_size", 18)
	summary_text.add_theme_font_size_override("bold_font_size", 19)
	v.add_child(summary_text)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	var b1 := _button("MAIN MENU", func(): summary_continue.emit())
	h.add_child(b1)
	var b2 := _button("REMATCH", func(): rematch_requested.emit(), Color(0.35, 0.22, 0.08))
	h.add_child(b2)


# ---------------- public API ----------------

func set_batting_mode(is_batting: bool) -> void:
	_batting_mode = is_batting
	meter_panel.visible = is_batting
	if is_batting:
		hint_label.text = "1 Drive  2 Straight  3 Pull  4 Cut  5 Sweep  6 Reverse  7 Defend  8 Loft  |  LMB / SPACE plays the last shot  |  A-D or the mouse aims  |  R runs  |  no shot = leave"
	else:
		hint_label.text = "A/D Line   W/S Length   1-0 Bowl type   |   bowl when the marker is in the green zone / Release"


func update_score(rules: MatchRules) -> void:
	var c := rules.current()
	team_label.text = String(c["batting_team"]).to_upper() + "  vs  " + String(c["bowling_team"]).to_upper()
	score_label.text = rules.score_text()
	overs_label.text = "(%s)" % rules.overs_text()
	var tag := ""
	if c["free_hit"]:
		tag = "FREE HIT"
	elif rules.is_powerplay():
		tag = "POWERPLAY"
	tag_label.text = tag
	var tt := rules.target_text()
	if tt == "":
		var rr := 0.0
		if c["balls"] > 0:
			rr = float(c["runs"]) * 6.0 / float(c["balls"])
		target_label.text = "Extras %d" % _extras_total(c)
	else:
		target_label.text = tt
	var i := 0
	for ch in over_box.get_children():
		ch.queue_free()
	var tl: Array = c["timeline"]
	var cur_over: Array = []
	for k in range(tl.size() - 1, -1, -1):
		cur_over.push_front(tl[k])
		if tl[k].get("over_done", false):
			# start of the next over: stop collecting previous over
			if k < tl.size() - 1:
				cur_over = tl.slice(k + 1)
			break
	if cur_over.size() > 8:
		cur_over = cur_over.slice(cur_over.size() - 8)
	for e in cur_over:
		var c2 := Color(0.15, 0.4, 0.7)
		var txt := str(e.get("runs", 0))
		if e.get("wicket", false):
			c2 = Color(0.85, 0.15, 0.15)
			txt = "W"
		elif e.get("extra", "") == "wide":
			c2 = Color(0.6, 0.5, 0.15)
			txt = "wd"
		elif e.get("extra", "") == "noball":
			c2 = Color(0.6, 0.4, 0.15)
			txt = "nb"
		elif e.get("boundary", 0) == 6:
			c2 = Color(0.6, 0.2, 0.75)
		elif e.get("boundary", 0) == 4:
			c2 = Color(0.15, 0.55, 0.35)
		var l := _label(txt, 16, Color(1, 1, 1), true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(32, 30)
		var sb := StyleBoxFlat.new()
		sb.bg_color = c2
		sb.set_corner_radius_all(15)
		l.add_theme_stylebox_override("normal", sb)
		over_box.add_child(l)


func _extras_total(c: Dictionary) -> int:
	var t := 0
	for k in c["extras"].keys():
		t += int(c["extras"][k])
	return t


## The situation line under the score: run rate, what is needed, the
## partnership and the bowler's figures.
func set_match_info(text: String) -> void:
	if info_label:
		info_label.text = text


## The card shown between innings: the scorecard of the innings just done.
func show_break_card(rules: MatchRules, title: String) -> void:
	if break_panel == null:
		return
	break_title.text = title
	break_text.text = scorecard_text(rules)
	break_panel.visible = true


func hide_break_card() -> void:
	if break_panel:
		break_panel.visible = false


func set_bowling_side_names(bowler: String) -> void:
	if bowler != "":
		bowler_label.text = bowler


func set_bowler(name_text: String, speed_kmh: float = 0.0) -> void:
	bowler_label.text = name_text
	if speed_kmh > 0.0:
		_speed_label.text = "%d km/h" % int(speed_kmh)


## The bowler's spell so far: overs, runs, wickets.
func set_bowler_figures(fig: String) -> void:
	if fig == "":
		return
	bowler_label.text = name_text_base() + "  ·  " + fig


## The bowler's name without the figures that may be appended to it.
func name_text_base() -> String:
	var t := bowler_label.text
	var cut := t.find("  ·  ")
	return t if cut < 0 else t.substr(0, cut)


func set_batsmen(striker: Dictionary, non_striker: Dictionary, striker_name: String, non_striker_name: String) -> void:
	for ch in batter_rows.get_children():
		ch.queue_free()
	var rows := [
		[striker_name + " *", striker],
		[non_striker_name, non_striker],
	]
	for row in rows:
		var h := HBoxContainer.new()
		var n := _label(String(row[0]), 18, Color(1, 1, 1), true)
		n.custom_minimum_size = Vector2(210, 26)
		h.add_child(n)
		var st: Dictionary = row[1]
		var r := _label("%d (%d)" % [int(st.get("runs", 0)), int(st.get("balls", 0))], 18, Color(0.95, 0.85, 0.4), true)
		h.add_child(r)
		batter_rows.add_child(h)


func show_message(text: String, color: Color = Color(1, 0.85, 0.3), duration: float = 2.0) -> void:
	msg_label.text = text
	msg_label.add_theme_color_override("font_color", color)
	msg_label.modulate.a = 1.0
	msg_timer = duration


func set_commentary(text: String) -> void:
	comm_label.text = text
	AudioBank.speak(text)


func set_speed(kmh: float, delivery: String = "") -> void:
	_speed_label.text = ("%d km/h  %s" % [int(kmh), delivery]).strip_edges()


func set_meter(value: float, label_text: String, note: String = "", zone_min: float = 0.38, zone_max: float = 0.62, show_marker: bool = true) -> void:
	meter_label.text = label_text
	power_label.text = note
	meter_marker.visible = show_marker
	meter_marker.position.x = clampf(value, 0.0, 1.0) * 487.0
	meter_zone.position.x = zone_min * 492.0
	meter_zone.size.x = maxf(4.0, (zone_max - zone_min) * 492.0)
	meter_fill.size.x = clampf(value, 0.0, 1.0) * 492.0


func set_camera_name(n: String) -> void:
	cam_label.text = "CAM: %s  [C]" % n


func toggle_pause() -> void:
	pause_panel.visible = not pause_panel.visible


func is_paused() -> bool:
	return pause_panel.visible


## The scorecard of every innings so far, as BBCode, shared by the innings
## break card and the final summary.
func scorecard_text(rules: MatchRules) -> String:
	var s := ""
	var idx := 0
	for inn in rules.innings:
		s += "\n[color=#9fd4ff][b]%s  %d/%d (%d.%d ov)[/b][/color]\n" % [inn["batting_team"], inn["runs"], inn["wickets"], int(inn["balls"]) / 6, int(inn["balls"]) % 6]
		s += "[color=#aab]BATTING[/color]\n"
		for k in inn["batting"].keys():
			var b: Dictionary = inn["batting"][k]
			var nm := _batter_name(rules, idx, int(k))
			var how: String = b["how"] if b["out"] else "not out"
			s += "  %-18s %3d (%3d)  4s:%d 6s:%d  %s\n" % [nm, b["runs"], b["balls"], b["fours"], b["sixes"], how]
		s += "[color=#aab]BOWLING[/color]\n"
		for bname in inn["bowling"].keys():
			var bw: Dictionary = inn["bowling"][bname]
			var ov := "%d.%d" % [int(bw["balls"]) / 6, int(bw["balls"]) % 6]
			var eco := 0.0 if bw["balls"] == 0 else float(bw["runs"]) * 6.0 / float(bw["balls"])
			s += "  %-18s %s ov  %d runs  %d wkts  econ %.2f\n" % [bname, ov, bw["runs"], bw["wickets"], eco]
		idx += 1
	return s


## Adds a line to the summary that is already on screen (the man of the match).
func append_summary(bbcode: String) -> void:
	if summary_text == null:
		return
	summary_text.text = bbcode + summary_text.text


func show_summary(rules: MatchRules) -> void:
	summary_panel.visible = true
	summary_title.text = "MATCH SUMMARY"
	var s := ""
	s += "[center][font_size=26][color=#ffd966]%s[/color][/font_size][/center]\n" % rules.result_text
	s += scorecard_text(rules)
	summary_text.text = s


var _name_table: Dictionary = {}

func set_name_table(t: Dictionary) -> void:
	_name_table = t


func _batter_name(rules: MatchRules, innings_idx: int, key: int) -> String:
	if _name_table.has(innings_idx) and _name_table[innings_idx].size() > key:
		return _name_table[innings_idx][key]
	return "Batter " + str(key + 1)


func _process(delta: float) -> void:
	if msg_timer > 0.0:
		msg_timer -= delta
		msg_label.modulate.a = clampf(msg_timer / 0.5, 0.0, 1.0)
	else:
		msg_label.modulate.a = 0.0
