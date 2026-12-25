extends Node
## Save and load: settings, profile, career and tournaments.
## Files live in user:// and are plain JSON.

const SAVE_PATH := "user://cricket_save.json"


func save_game() -> void:
	var data := {
		"settings": GameData.settings,
		"profile": GameData.profile,
		"version": 1,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Could not open save file")
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	if parsed.has("settings") and typeof(parsed["settings"]) == TYPE_DICTIONARY:
		for k in parsed["settings"].keys():
			GameData.settings[k] = parsed["settings"][k]
	if parsed.has("profile") and typeof(parsed["profile"]) == TYPE_DICTIONARY:
		for k in parsed["profile"].keys():
			GameData.profile[k] = parsed["profile"][k]
	return true


func reset_career() -> void:
	GameData.profile = {
		"name": "Player",
		"career_season": 1,
		"career_matches": 0,
		"career_runs": 0,
		"career_wickets": 0,
		"trophies": [],
	}
	save_game()
