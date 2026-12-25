# Debug-only helper: adds headless fast-simulation switches to the match so the
# game can be balance-tested. It rewrites a marked block in match_manager.gd.
import re, sys
p = 'scripts/match_manager.gd'
s = open(p).read()

if '--SIM-TOOL-START' not in s:
    # strip the two half-applied edits from the first attempt
    s = s.replace('''var force_rain = false


cfg = GameData.pending_match''', '''var force_rain = false


func _ready() -> void:
	# --fast runs the match at several times speed, for quick testing
	if "--fast" in OS.get_cmdline_user_args():
		Engine.time_scale = 6.0
	cfg = GameData.pending_match''')
    s = s.replace('''	# --sim-speed=N : debug only. N physics ticks per second, each of 1/60 s of
	# game time, so a full match can be simulated quickly for testing.
	physics_delta_override = 1.0 / 60.0
	sim_report = "--sim-report" in OS.get_cmdline_user_args()
	for _arg in OS.get_cmdline_user_args():
		if _arg.begins_with("--sim-speed="):
			Engine.time_scale = 1.0
			Engine.physics_ticks_per_second = 60 * maxi(1, int(_arg.trim_prefix("--sim-speed=")))
			_sim_speed = maxi(1, int(_arg.trim_prefix("--sim-speed=")))
''', '')
    s = s.replace('''	if state == St.DEAD:
		return
	state = St.DEAD''', '''	if state == St.DEAD:
		return
	if sim_report:
		var _c: Dictionary = rules.current()
		print("SIMBALL in=%d.%d bat=%s res=%s runs=%s w=%s wtype=%s extra=%s shot=%s score=%d/%d" % [
			rules.innings_index, int(_c["balls"]) / 6, "P" if player_batting else "AI",
			str(res.get("wicket_type", "")) if res.get("wicket", false) else "",
			str(res.get("runs", 0)), str(res.get("wicket", false)), str(res.get("wicket_type", "")),
			str(res.get("extra", pending_extra)), swing_shot if player_batting else ai_shot,
			int(_c["runs"]), int(_c["wickets"])])
	state = St.DEAD''')
    s = s.replace('''func _physics_process(delta: float) -> void:
	if paused:
		return
	state_t += delta''', '''func _physics_process(delta: float) -> void:
	if paused:
		return
	_sim_frames += 1
	state_t += delta''')
    s = s.replace('''func _show_summary() -> void:
	state = St.SUMMARY
''', '''func _show_summary() -> void:
	state = St.SUMMARY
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
''')
    s = s.replace('''func _process(delta: float) -> void:
	if not capture:
		return
''', '''func _process(delta: float) -> void:
	if sim_max_frames > 0 and _sim_frames >= sim_max_frames:
		print("SIMTIMEOUT frames=", _sim_frames, " state=", state, " innings=", rules.innings_index if rules else -1)
		get_tree().quit(3)
		return
	if not capture:
		return
''')
    hdr = '''var mid_rain_done = false
var force_rain = false
# --SIM-TOOL-START : headless test switches (debug only)
var _sim_speed := 1
var sim_report := false
var sim_quit := false
var sim_max_frames := 0
var _sim_frames := 0
var sim_result_path := ""
# --SIM-TOOL-END
'''
    s = s.replace('''var mid_rain_done = false
var force_rain = false
''', hdr)
    s = s.replace('''func _ready() -> void:
''', '''func _ready() -> void:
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
		# --sim-speed=N : N physics ticks per frame, each a 1/60 s step, so a
		# whole match can be simulated quickly for testing.
		Engine.time_scale = 1.0
		Engine.physics_ticks_per_second = 60 * _sim_speed
		physics_delta_override = 1.0 / 60.0
''', 1)
    open(p, 'w').write(s)
print('patched', '--SIM-TOOL-START' in open(p).read())
