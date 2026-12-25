#!/usr/bin/env python3
"""(Re)apply the headless fast-simulation test hook to scripts/match_manager.gd.

The hook is only active when the game is started with --sim-speed=N, so normal
play is untouched. It is used by tools/simtool.py to play whole matches
headless and measure balance.

usage: _apply_simhook.py [--remove]
"""
import re, sys
p = 'scripts/match_manager.gd'
s = open(p).read()

VARS = '''# --SIM-TOOL-START : headless test switches (debug only, see tools/simtool.py)
var _sim_speed := 1
var sim_report := false
var sim_quit := false
var sim_max_frames := 0
var _sim_frames := 0
var sim_result_path := ""
var _sim_stepping := false
# --SIM-TOOL-END
'''
READY = '''	# --SIM-TOOL-START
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
'''
STEPPROC = '''func _physics_process(delta: float) -> void:
	# --SIM-TOOL-START
	if _sim_speed > 1 or _sim_stepping:
		return
	# --SIM-TOOL-END
	_match_step(delta)


func _match_step(delta: float) -> void:
'''
PROCESS = '''func _process(delta: float) -> void:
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
'''
REPORT = '''	# --SIM-TOOL-START : one line per ball, for balance testing
	if sim_report:
		var _c: Dictionary = rules.current()
		print("SIMBALL f=%d in=%d.%d bat=%s res=%s runs=%s w=%s wtype=%s extra=%s bnd=%s shot=%s score=%d/%d" % [
			_sim_frames, rules.innings_index, int(_c["balls"]) / 6, "P" if player_batting else "AI",
			str(event.get("text", "")), str(event.get("runs", 0)), str(event.get("wicket", false)),
			str(res.get("wicket_type", "")), str(event.get("extra", "")),
			str(event.get("boundary", 0)), swing_shot if player_batting else ai_shot,
			int(rules.current()["runs"]), int(rules.current()["wickets"])])
	# --SIM-TOOL-END
'''
SUMMARY = '''	# --SIM-TOOL-START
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
'''

# ---- remove whatever version of the hook is there now
s = re.sub(r'# --SIM-TOOL-START[^\n]*\n.*?# --SIM-TOOL-END\n', '', s, flags=re.S)
s = s.replace('''func _physics_process(delta: float) -> void:
	if paused:
		return
	_sim_frames += 1
	state_t += delta''', '''func _physics_process(delta: float) -> void:
	if paused:
		return
	state_t += delta''')
s = s.replace('''	_sim_frames += 1
''', '')
s = re.sub(r'\tif sim_report:\n\t\tvar _c: Dictionary = rules\.current\(\)\n\t\tprint\("SIMBALL.*?\n\tstate = St\.DEAD', '\tstate = St.DEAD', s, flags=re.S)
s = re.sub(r'\tif sim_max_frames > 0 and _sim_frames >= sim_max_frames:.*?(?<=\n\t\treturn\n)', '', s, flags=re.S)

if '--remove' in sys.argv:
    open(p, 'w').write(s)
    print('sim hook removed')
    sys.exit(0)


def must(cond, what):
    if not cond:
        print('PATCH FAILED at:', what)
        sys.exit(1)


m = re.search(r'^var force_rain\b.*\n', s, flags=re.M)
must(m, 'force_rain')
s = s[:m.end()] + VARS + s[m.end():]

must('func _ready() -> void:\n' in s, '_ready')
s = s.replace('func _ready() -> void:\n', 'func _ready() -> void:\n' + READY, 1)

must('''func _physics_process(delta: float) -> void:
	if paused:
		return
	state_t += delta''' in s, 'physics process')
s = s.replace('''func _physics_process(delta: float) -> void:
	if paused:
		return
	state_t += delta''', STEPPROC + '''	if paused:
		return
	_sim_frames += 1
	state_t += delta''', 1)

must('func _process(delta: float) -> void:\n' in s, '_process')
s = s.replace('func _process(delta: float) -> void:\n', PROCESS, 1)

must('\tvar event := rules.deliver(res)\n' in s, 'deliver')
s = s.replace('\tvar event := rules.deliver(res)\n', '\tvar event := rules.deliver(res)\n' + REPORT, 1)

must('''func _show_summary() -> void:
	state = St.SUMMARY
''' in s, 'summary')
s = s.replace('''func _show_summary() -> void:
	state = St.SUMMARY
''', '''func _show_summary() -> void:
	state = St.SUMMARY
''' + SUMMARY, 1)

open(p, 'w').write(s)
print('sim hook applied')
