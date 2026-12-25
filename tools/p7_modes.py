#!/usr/bin/env python3
"""Patch 7: honest modes. A same-team guard in the menu, Practice as a real
free-hitting session, and a World Cup that keeps a record between matches."""
import io

# ---------------------------------------------------------------- game data
P = '/home/user/cricket/scripts/game_data.gd'
s = io.open(P, encoding='utf-8').read()
a = '''var profile := {
	"name": "Player",
	"career_season": 1,
	"career_matches": 0,
	"career_runs": 0,
	"career_wickets": 0,
	"trophies": [],
}'''
b = '''var profile := {
	"name": "Player",
	"career_season": 1,
	"career_matches": 0,
	"career_runs": 0,
	"career_wickets": 0,
	"trophies": [],
	# the World Cup: five group matches, then the trophy
	"wc_played": 0,
	"wc_wins": 0,
	"wc_champion": false,
}'''
assert a in s
s = s.replace(a, b, 1)
io.open(P, 'w', encoding='utf-8').write(s)

# ---------------------------------------------------------------- rules
P = '/home/user/cricket/scripts/match_rules.gd'
s = io.open(P, encoding='utf-8').read()
a = '''func setup(team_a: String, team_b: String, overs: int, bat_first: int = 0) -> void:
	teams = [team_a, team_b]
	overs_per_innings = overs
	batting_first = bat_first'''
b = '''## wickets: how many wickets end an innings. A practice session passes a high
## number, so the batting side can bat out the overs and work on its game.
func setup(team_a: String, team_b: String, overs: int, bat_first: int = 0, wickets: int = 10) -> void:
	teams = [team_a, team_b]
	overs_per_innings = overs
	batting_first = bat_first
	max_wickets = wickets'''
assert a in s
s = s.replace(a, b, 1)
io.open(P, 'w', encoding='utf-8').write(s)

# ---------------------------------------------------------------- match manager
P = '/home/user/cricket/scripts/match_manager.gd'
s = io.open(P, encoding='utf-8').read()
a = '''	rules = MatchRules.new()
	if player_batting:
		rules.setup(player_team, opp_team, overs, 0)
	else:
		rules.setup(opp_team, player_team, overs, 0)'''
b = '''	rules = MatchRules.new()
	# a practice session never ends on wickets: the batters bat the overs out
	var wkt_limit := 99 if mode_name == "Practice" else 10
	if player_batting:
		rules.setup(player_team, opp_team, overs, 0, wkt_limit)
	else:
		rules.setup(opp_team, player_team, overs, 0, wkt_limit)'''
assert a in s
s = s.replace(a, b, 1)

a = '''	GameData.profile["career_matches"] = int(GameData.profile["career_matches"]) + 1
	SaveSystem.save_game()'''
b = '''	GameData.profile["career_matches"] = int(GameData.profile["career_matches"]) + 1
	# the World Cup: a win or a loss goes on the record, and five matches make a cup
	if mode_name == "World Cup":
		GameData.profile["wc_played"] = int(GameData.profile.get("wc_played", 0)) + 1
		if rules.result_text.contains(player_team + " won"):
			GameData.profile["wc_wins"] = int(GameData.profile.get("wc_wins", 0)) + 1
		if int(GameData.profile["wc_played"]) >= 5 and int(GameData.profile["wc_wins"]) >= 4:
			GameData.profile["wc_champion"] = true
			var tr: Array = GameData.profile.get("trophies", [])
			if not tr.has("World Cup"):
				tr.append("World Cup")
				GameData.profile["trophies"] = tr
	SaveSystem.save_game()'''
assert a in s
s = s.replace(a, b, 1)
io.open(P, 'w', encoding='utf-8').write(s)
print('patch 7 (data/rules/match) ok')
