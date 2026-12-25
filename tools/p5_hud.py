#!/usr/bin/env python3
"""Patch 5: HUD shows the match situation, the bowler's figures and a proper
innings break scorecard."""
import io

P = '/home/user/cricket/scripts/hud.gd'
s = io.open(P, encoding='utf-8').read()
orig = s


def sub(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND:\n' + old[:300]
    s = s.replace(old, new, count)


SCORECARD_BODY = '''	var idx := 0
	for inn in rules.innings:
		s += "\\n[color=#9fd4ff][b]%s  %d/%d (%d.%d ov)[/b][/color]\\n" % [inn["batting_team"], inn["runs"], inn["wickets"], int(inn["balls"]) / 6, int(inn["balls"]) % 6]
		s += "[color=#aab]BATTING[/color]\\n"
		for k in inn["batting"].keys():
			var b: Dictionary = inn["batting"][k]
			var nm := _batter_name(rules, idx, int(k))
			var how: String = b["how"] if b["out"] else "not out"
			s += "  %-18s %3d (%3d)  4s:%d 6s:%d  %s\\n" % [nm, b["runs"], b["balls"], b["fours"], b["sixes"], how]
		s += "[color=#aab]BOWLING[/color]\\n"
		for bname in inn["bowling"].keys():
			var bw: Dictionary = inn["bowling"][bname]
			var ov := "%d.%d" % [int(bw["balls"]) / 6, int(bw["balls"]) % 6]
			var eco := 0.0 if bw["balls"] == 0 else float(bw["runs"]) * 6.0 / float(bw["balls"])
			s += "  %-18s %s ov  %d runs  %d wkts  econ %.2f\\n" % [bname, ov, bw["runs"], bw["wickets"], eco]
		idx += 1'''

# ---- state
sub('''var target_label: Label''', '''var target_label: Label
var info_label: Label''')
sub('''var _speed_label: Label''', '''var _speed_label: Label
var break_panel: Control
var break_text: RichTextLabel
var break_title: Label''')

# ---- scoreboard panel grows a line for the match situation
sub('''	var sp := _panel(Vector2(24, 20), Vector2(460, 120))''',
    '''	var sp := _panel(Vector2(24, 20), Vector2(470, 152))''')
sub('''	target_label = _label("", 18, Color(0.8, 0.95, 1.0))
	sv.add_child(target_label)''',
    '''	target_label = _label("", 18, Color(0.8, 0.95, 1.0))
	sv.add_child(target_label)
	# required rate, par score, partnership and the bowler's figures
	info_label = _label("", 16, Color(0.72, 0.9, 0.78))
	sv.add_child(info_label)''')

# ---- the controls hint, as the game is actually played now
sub('''		hint_label.text = "1 Drive   2 Straight   3 Pull   4 Cut   5 Sweep   6 Reverse Sweep   7 Defend   8 Loft   |   A/D Aim   |   Press at the right moment"''',
    '''		hint_label.text = "1 Drive  2 Straight  3 Pull  4 Cut  5 Sweep  6 Reverse  7 Defend  8 Loft  |  LMB / SPACE plays the last shot  |  A-D or the mouse aims  |  R runs  |  no shot = leave"''')
sub('''		hint_label.text = "A/D Line   W/S Length   1 Fast  2 Swing  3 Reverse Swing  4 Off Spin  5 Leg Spin  6 Googly  7 Yorker  8 Bouncer / Slower   |   SPACE Bowl''',
    '''		hint_label.text = "A/D Line   W/S Length   1-0 Bowl type   |   bowl when the marker is in the green zone''')

# ---- public API
sub('''func set_bowling_side_names(bowler: String) -> void:''',
    '''## The situation line under the score: run rate, what is needed, the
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


func set_bowling_side_names(bowler: String) -> void:''')

# ---- one scorecard builder for both cards
sub('''func show_summary(rules: MatchRules) -> void:
	summary_panel.visible = true
	summary_title.text = "MATCH SUMMARY"
	var s := ""
	s += "[center][font_size=26][color=#ffd966]%s[/color][/font_size][/center]\\n" % rules.result_text
''' + SCORECARD_BODY + '''
	summary_text.text = s''',
    '''## The scorecard of every innings so far, as BBCode, shared by the innings
## break card and the final summary.
func scorecard_text(rules: MatchRules) -> String:
	var s := ""
''' + SCORECARD_BODY + '''
	return s


func show_summary(rules: MatchRules) -> void:
	summary_panel.visible = true
	summary_title.text = "MATCH SUMMARY"
	var s := ""
	s += "[center][font_size=26][color=#ffd966]%s[/color][/font_size][/center]\\n" % rules.result_text
	s += scorecard_text(rules)
	summary_text.text = s''')

# ---- build the break card
sub('''	_build_pause()
	_build_summary()''',
    '''	_build_pause()
	_build_summary()
	_build_break()''')
sub('''func _build_pause() -> void:''',
    '''## The innings break: the scorecard of the innings just finished.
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


func _build_pause() -> void:''')

# ---- bowler figures
sub('''func set_bowler(name_text: String, speed_kmh: float = 0.0) -> void:
	bowler_label.text = name_text
	if speed_kmh > 0.0:
		_speed_label.text = "%d km/h" % int(speed_kmh)''',
    '''func set_bowler(name_text: String, speed_kmh: float = 0.0) -> void:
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
	return t if cut < 0 else t.substr(0, cut)''')

io.open(P, 'w', encoding='utf-8').write(s)
print('p5 applied, %d -> %d lines' % (orig.count('\n'), s.count('\n')))
