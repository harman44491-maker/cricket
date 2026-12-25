extends SceneTree
## Headless test of the synthesized voice commentary.
## Run: godot --headless --path . --script tests/voice_test.gd

var failures := 0
var bank: Node
var gd_node: Node


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS  ", label)
	else:
		failures += 1
		print("FAIL  ", label)


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	gd_node = load("res://scripts/game_data.gd").new()
	gd_node.name = "GameData"
	root.add_child(gd_node)
	bank = load("res://scripts/audio_bank.gd").new()
	root.add_child(bank)
	bank.settings_node = gd_node
	bank._ready()  # the scene tree is not running in this test, so start by hand
	var build_ms := Time.get_ticks_msec() - t0
	print("voice bank ready in ", build_ms, " ms")
	_test_text()
	_test_phones()
	_test_audio()
	_test_queue()
	_test_cache()
	_test_off_switch()
	print("")
	if failures == 0:
		print("VOICE_TESTS_OK")
	else:
		print("VOICE_TESTS_FAILED ", failures)
	quit(0 if failures == 0 else 1)


func _test_text() -> void:
	_check(bank._clean_text("SIX! That has gone all the way.") == "SIX That has gone all the way", "punctuation is removed")
	_check(bank._clean_text("6 runs taken.") == "six runs taken", "digit 6 becomes six")
	_check(bank._clean_text("42 runs") == "forty two runs", "42 becomes forty two")
	_check(bank._clean_text("100 runs") == "one hundred runs", "100 becomes one hundred")
	_check(bank._clean_text("OUT! %s. The crowd.") == "OUT s The crowd", "percent signs are dropped")
	_check(bank._clean_text("India 24/0 (1.0 ov)") == "India twenty four for zero one point zero overs", "score and overs read as words")
	_check(bank._clean_text("Won by 37 runs (DLS)") == "Won by thirty seven runs D L S", "DLS is read as letters")
	_check(bank._clean_text("SIX! Kabir Nair goes big.") == "SIX Kabir Nair goes big", "player name is kept whole")
	_check(bank._clean_text("SIX! Kabir Nair goes big.").split(" ").size() == 5, "name is two words, not split")


func _test_phones() -> void:
	var table: Dictionary = bank.get_script().get_script_constant_map().get("PHONE", {})
	_check(not table.is_empty(), "phone table is loaded")
	var p: Array = bank._word_phones("cricket")
	_check(p.size() >= 5 and String(p[0]) == "K", "cricket starts with a K sound")
	var known := true
	for code in p:
		if not table.has(code):
			known = false
	_check(known, "every sound of cricket is known")
	_check(bank._word_phones("six").size() == 4, "six has four sounds (s i k s)")
	_check(bank._word_phones("").is_empty(), "empty word has no sounds")
	_check(bank._word_phones("123").is_empty(), "digits alone have no sounds")


func _test_audio() -> void:
	var st: AudioStreamWAV = bank._word_stream("cricket", false)
	_check(st != null and st.data.size() > 2000, "word stream has samples")
	var n := st.data.size() / 2
	_check(float(n) / 22050.0 > 0.25, "word stream is longer than 250 ms")
	var sum := 0.0
	var peak := 0.0
	for i in n:
		var v := float(st.data.decode_s16(i * 2)) / 32000.0
		sum += v * v
		peak = maxf(peak, absf(v))
	var rms := sqrt(sum / float(maxi(n, 1)))
	print("word cricket: ", n, " samples, rms ", snappedf(rms, 0.001), ", peak ", snappedf(peak, 0.001))
	_check(rms > 0.02, "word stream is not silent")
	_check(peak <= 0.75, "word stream does not clip")
	_check(st.mix_rate == 22050, "word stream uses the game sample rate")


func _test_queue() -> void:
	bank.speak("FOUR! Beautifully placed into the gap.")
	_check(bank.voice_lines == 1, "line counter goes up")
	_check(bank.voice_line != "", "spoken line is stored")
	_check(bank.voice_player.stream != null, "first word is playing")
	bank.speak("SIX! That has gone all the way.")
	_check(bank.voice_queue.size() <= 6, "new line replaces the old queue")


func _test_cache() -> void:
	var a: AudioStreamWAV = bank._word_stream("the", false)
	var b: AudioStreamWAV = bank._word_stream("the", false)
	_check(a == b, "the same word is made only once")


func _test_off_switch() -> void:
	gd_node.settings["commentary"] = false
	bank.voice_queue.clear()
	bank.speak("This must stay silent.")
	_check(bank.voice_queue.is_empty(), "the setting turns the voice off")
	gd_node.settings["commentary"] = true
	bank.settings_node = gd_node
