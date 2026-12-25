#!/usr/bin/env python3
"""Patch 6: the match situation on screen (run rate, par, what is needed, the
partnership, the bowler's figures), the toss, the innings break card and a man
of the match."""
import io

P = '/home/user/cricket/scripts/match_manager.gd'
s = io.open(P, encoding='utf-8').read()
orig = s


def sub(old, new, count=1):
    global s
    assert old in s, 'NOT FOUND:\n' + old[:300]
    s = s.replace(old, new, count)


# ---- state
sub('''var overs_limit := 10
var mode_name := "Quick Match"''', '''var overs_limit := 10
var mode_name := "Quick Match"
## the stand that is on: runs and balls added since the last wicket
var partnership_runs := 0
var partnership_balls := 0''')

# ---- a toss, the way a match starts
sub('''	state = St.INTRO
	state_t = 0.0
	AudioBank.crowd_level(-14.0)
	AudioBank.play("cheer", -6.0)''',
    '''	state = St.INTRO
	state_t = 0.0
	AudioBank.crowd_level(-14.0)
	AudioBank.play("cheer", -6.0)
	# the toss: whoever is batting chose to, and the crowd is told
	var toss_team := rules.batting_team()
	hud.show_message("%s WON THE TOSS AND BAT" % toss_team.to_upper(), Color(0.95, 0.85, 0.4), 3.2)
	hud.set_commentary("%s won the toss and will bat first against %s." % [toss_team, rules.bowling_team()])''')

# ---- a new innings starts a new stand
sub('''	bowler_overs.clear()
	last_over_bowler = ""
	over_bowler_idx = -1
	keeper_idx = -1''',
    '''	bowler_overs.clear()
	last_over_bowler = ""
	over_bowler_idx = -1
	keeper_idx = -1
	partnership_runs = 0
	partnership_balls = 0
	if hud:
		hud.hide_break_card()''')

# ---- keep the stand up to date
sub('''	var event := rules.deliver(res)
	# the over is over''',
    '''	var event := rules.deliver(res)
	# the stand: runs since the last wicket, and the balls it has lasted
	if bool(event.get("wicket", false)):
		partnership_runs = 0
		partnership_balls = 0
	else:
		partnership_runs += int(event.get("runs", 0))
		if String(event.get("extra", "")) not in ["wide", "noball"]:
			partnership_balls += 1
	# the over is over''')

# ---- the situation line and the bowler's figures
sub('''	hud.set_batsmen(rules.batter_stats(s_idx), rules.batter_stats(n_idx), s_name, n_name)''',
    '''	hud.set_batsmen(rules.batter_stats(s_idx), rules.batter_stats(n_idx), s_name, n_name)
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
	hud.set_match_info("   ·   ".join(PackedStringArray(parts)))''')

# ---- the break card between innings
sub('''		hud.show_message("INNINGS OVER", Color(0.75, 0.9, 1.0), 3.0)
		hud.set_commentary(rain_msg if rain_msg != "" else txt)''',
    '''		hud.show_message("INNINGS OVER", Color(0.75, 0.9, 1.0), 3.0)
		hud.show_break_card(rules, "INNINGS BREAK")
		hud.set_commentary(rain_msg if rain_msg != "" else txt)''')

# ---- man of the match
sub('''	_apply_career()
	hud.show_summary(rules)''',
    '''	_apply_career()
	hud.show_summary(rules)
	var motm := man_of_the_match()
	if motm != "":
		hud.append_summary("[center][color=#ffd966][b]MAN OF THE MATCH:  %s[/b][/color][/center]\\n" % motm)
		GameData.last_result = {"text": rules.result_text, "motm": motm}''')

sub('''func _apply_career() -> void:''',
    '''## The best individual match: runs scored plus twenty for every wicket, so a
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


func _apply_career() -> void:''')

io.open(P, 'w', encoding='utf-8').write(s)
print('p6 applied, %d -> %d lines' % (orig.count('\n'), s.count('\n')))
