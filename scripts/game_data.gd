extends Node
## Global game data: teams, players, stadiums, match modes and settings.
## Everything here is fictional and made for this game.

signal settings_changed

const TEAM_ORDER: Array[String] = [
	"India", "Australia", "England", "Pakistan", "New Zealand",
	"South Africa", "Sri Lanka", "Bangladesh", "West Indies", "Afghanistan",
]

## kit colours: shirt, trim, trousers
## Kit colours. Limited-overs shirt, trim, trousers; accent is used in the
## menus; code is the three-letter name printed on the shirt; cap is the cap
## colour in whites. "white_trim" is the coloured trim worn with whites.
const TEAM_KITS := {
	"India": {"shirt": Color(0.07, 0.25, 0.66), "trim": Color(0.98, 0.52, 0.10), "pants": Color(0.06, 0.17, 0.46), "accent": Color(1.0, 0.55, 0.1), "code": "IND", "cap": Color(0.07, 0.2, 0.6)},
	"Australia": {"shirt": Color(0.99, 0.80, 0.10), "trim": Color(0.04, 0.30, 0.14), "pants": Color(0.99, 0.80, 0.10), "accent": Color(1.0, 0.85, 0.2), "code": "AUS", "cap": Color(0.05, 0.3, 0.15)},
	"England": {"shirt": Color(0.05, 0.10, 0.30), "trim": Color(0.78, 0.10, 0.16), "pants": Color(0.05, 0.08, 0.24), "accent": Color(0.8, 0.12, 0.16), "code": "ENG", "cap": Color(0.05, 0.09, 0.28)},
	"Pakistan": {"shirt": Color(0.03, 0.36, 0.19), "trim": Color(0.96, 0.96, 0.96), "pants": Color(0.03, 0.30, 0.16), "accent": Color(0.9, 0.9, 0.9), "code": "PAK", "cap": Color(0.02, 0.25, 0.13)},
	"New Zealand": {"shirt": Color(0.035, 0.035, 0.05), "trim": Color(0.80, 0.86, 0.92), "pants": Color(0.04, 0.04, 0.055), "accent": Color(0.9, 0.95, 1.0), "code": "NZL", "cap": Color(0.02, 0.02, 0.03)},
	"South Africa": {"shirt": Color(0.05, 0.40, 0.22), "trim": Color(0.97, 0.78, 0.12), "pants": Color(0.05, 0.36, 0.2), "accent": Color(0.95, 0.8, 0.15), "code": "RSA", "cap": Color(0.04, 0.3, 0.16)},
	"Sri Lanka": {"shirt": Color(0.08, 0.17, 0.52), "trim": Color(0.98, 0.78, 0.12), "pants": Color(0.07, 0.14, 0.44), "accent": Color(0.9, 0.15, 0.2), "code": "SL", "cap": Color(0.06, 0.12, 0.42)},
	"Bangladesh": {"shirt": Color(0.03, 0.30, 0.17), "trim": Color(0.86, 0.12, 0.14), "pants": Color(0.03, 0.25, 0.15), "accent": Color(0.9, 0.2, 0.2), "code": "BAN", "cap": Color(0.02, 0.22, 0.12)},
	"West Indies": {"shirt": Color(0.44, 0.05, 0.17), "trim": Color(0.96, 0.80, 0.22), "pants": Color(0.36, 0.04, 0.14), "accent": Color(0.85, 0.7, 0.2), "code": "WI", "cap": Color(0.3, 0.03, 0.12)},
	"Afghanistan": {"shirt": Color(0.09, 0.30, 0.66), "trim": Color(0.84, 0.10, 0.13), "pants": Color(0.07, 0.22, 0.5), "accent": Color(0.85, 0.15, 0.15), "code": "AFG", "cap": Color(0.06, 0.2, 0.5)},
}

## Fictional squads, 11 per team. role: bat | keeper | allrounder | pace | spin
const SQUADS := {
	"India": [
		{"name": "Aarav Mehra", "role": "bat", "bat": 91, "bowl": 12, "pace": 118, "style": "right"},
		{"name": "Rohan Iyer", "role": "bat", "bat": 88, "bowl": 18, "pace": 120, "style": "right"},
		{"name": "Kabir Nair", "role": "bat", "bat": 86, "bowl": 24, "pace": 122, "style": "right"},
		{"name": "Devansh Rao", "role": "bat", "bat": 84, "bowl": 22, "pace": 119, "style": "left"},
		{"name": "Ishaan Verma", "role": "allrounder", "bat": 79, "bowl": 70, "pace": 128, "style": "right"},
		{"name": "Nikhil Shah", "role": "allrounder", "bat": 76, "bowl": 72, "pace": 126, "style": "left"},
		{"name": "Yash Kulkarni", "role": "keeper", "bat": 78, "bowl": 0, "pace": 110, "style": "right"},
		{"name": "Arjun Patel", "role": "spin", "bat": 42, "bowl": 84, "pace": 88, "style": "right"},
		{"name": "Vihaan Joshi", "role": "pace", "bat": 38, "bowl": 82, "pace": 138, "style": "right"},
		{"name": "Manav Gupta", "role": "pace", "bat": 34, "bowl": 80, "pace": 141, "style": "left"},
		{"name": "Tara Singh", "role": "spin", "bat": 40, "bowl": 80, "pace": 90, "style": "left"},
	],
	"Australia": [
		{"name": "Liam Carter", "role": "bat", "bat": 90, "bowl": 15, "pace": 120, "style": "right"},
		{"name": "Jack Mitchell", "role": "bat", "bat": 88, "bowl": 20, "pace": 121, "style": "left"},
		{"name": "Noah Hughes", "role": "bat", "bat": 85, "bowl": 22, "pace": 119, "style": "right"},
		{"name": "Ethan Brookes", "role": "allrounder", "bat": 80, "bowl": 71, "pace": 130, "style": "right"},
		{"name": "Cameron Reid", "role": "bat", "bat": 82, "bowl": 18, "pace": 118, "style": "right"},
		{"name": "Owen Fletcher", "role": "keeper", "bat": 77, "bowl": 0, "pace": 112, "style": "right"},
		{"name": "Blake Harris", "role": "allrounder", "bat": 74, "bowl": 74, "pace": 127, "style": "left"},
		{"name": "Mitchell Lawson", "role": "pace", "bat": 40, "bowl": 86, "pace": 142, "style": "right"},
		{"name": "Dylan Priest", "role": "pace", "bat": 36, "bowl": 84, "pace": 145, "style": "right"},
		{"name": "Harvey Quinn", "role": "spin", "bat": 38, "bowl": 82, "pace": 89, "style": "right"},
		{"name": "Jarrah Walsh", "role": "spin", "bat": 35, "bowl": 80, "pace": 91, "style": "left"},
	],
	"England": [
		{"name": "Harry Whitmore", "role": "bat", "bat": 89, "bowl": 14, "pace": 120, "style": "right"},
		{"name": "George Ellison", "role": "bat", "bat": 87, "bowl": 20, "pace": 118, "style": "left"},
		{"name": "Tom Ashcroft", "role": "bat", "bat": 85, "bowl": 18, "pace": 121, "style": "right"},
		{"name": "Ben Sowerby", "role": "allrounder", "bat": 79, "bowl": 73, "pace": 129, "style": "right"},
		{"name": "Ollie Fremantle", "role": "bat", "bat": 82, "bowl": 22, "pace": 117, "style": "right"},
		{"name": "Freddie Brooke", "role": "keeper", "bat": 76, "bowl": 0, "pace": 110, "style": "right"},
		{"name": "Sam Hartley", "role": "allrounder", "bat": 74, "bowl": 72, "pace": 128, "style": "left"},
		{"name": "James Fenwick", "role": "pace", "bat": 38, "bowl": 86, "pace": 140, "style": "right"},
		{"name": "Charlie Dunn", "role": "pace", "bat": 34, "bowl": 84, "pace": 143, "style": "right"},
		{"name": "Alfie Stokes", "role": "spin", "bat": 40, "bowl": 82, "pace": 88, "style": "right"},
		{"name": "Will Penrose", "role": "spin", "bat": 36, "bowl": 78, "pace": 90, "style": "left"},
	],
	"Pakistan": [
		{"name": "Bilal Ahmed", "role": "bat", "bat": 89, "bowl": 16, "pace": 120, "style": "right"},
		{"name": "Hamza Riaz", "role": "bat", "bat": 87, "bowl": 20, "pace": 119, "style": "left"},
		{"name": "Usman Qadir", "role": "bat", "bat": 84, "bowl": 18, "pace": 121, "style": "right"},
		{"name": "Faisal Khan", "role": "allrounder", "bat": 80, "bowl": 71, "pace": 129, "style": "right"},
		{"name": "Zain Sheikh", "role": "bat", "bat": 82, "bowl": 22, "pace": 117, "style": "right"},
		{"name": "Imran Javed", "role": "keeper", "bat": 78, "bowl": 0, "pace": 111, "style": "right"},
		{"name": "Saad Butt", "role": "allrounder", "bat": 75, "bowl": 73, "pace": 127, "style": "left"},
		{"name": "Faizan Malik", "role": "pace", "bat": 36, "bowl": 88, "pace": 146, "style": "right"},
		{"name": "Noman Abbas", "role": "pace", "bat": 33, "bowl": 85, "pace": 144, "style": "right"},
		{"name": "Waleed Ahmad", "role": "spin", "bat": 38, "bowl": 84, "pace": 90, "style": "right"},
		{"name": "Adeel Shah", "role": "spin", "bat": 34, "bowl": 79, "pace": 88, "style": "left"},
	],
	"New Zealand": [
		{"name": "Finn Whitcombe", "role": "bat", "bat": 89, "bowl": 16, "pace": 119, "style": "right"},
		{"name": "Lucas Bennett", "role": "bat", "bat": 86, "bowl": 20, "pace": 121, "style": "left"},
		{"name": "Kane Paterson", "role": "bat", "bat": 84, "bowl": 18, "pace": 118, "style": "right"},
		{"name": "Riley Thompson", "role": "allrounder", "bat": 80, "bowl": 72, "pace": 128, "style": "right"},
		{"name": "Toby Martin", "role": "bat", "bat": 82, "bowl": 22, "pace": 117, "style": "right"},
		{"name": "Jack Doherty", "role": "keeper", "bat": 78, "bowl": 0, "pace": 111, "style": "right"},
		{"name": "Eli Grayson", "role": "allrounder", "bat": 74, "bowl": 74, "pace": 127, "style": "left"},
		{"name": "Oscar Field", "role": "pace", "bat": 38, "bowl": 85, "pace": 141, "style": "right"},
		{"name": "Nathan Cole", "role": "pace", "bat": 35, "bowl": 82, "pace": 139, "style": "right"},
		{"name": "Hugh Latham", "role": "spin", "bat": 40, "bowl": 81, "pace": 88, "style": "right"},
		{"name": "Zane Carver", "role": "spin", "bat": 36, "bowl": 78, "pace": 90, "style": "left"},
	],
	"South Africa": [
		{"name": "Johan Kruger", "role": "bat", "bat": 90, "bowl": 14, "pace": 121, "style": "right"},
		{"name": "Pieter Marais", "role": "bat", "bat": 87, "bowl": 18, "pace": 120, "style": "left"},
		{"name": "Ruan Botha", "role": "bat", "bat": 85, "bowl": 20, "pace": 119, "style": "right"},
		{"name": "Dewald Smit", "role": "allrounder", "bat": 81, "bowl": 73, "pace": 129, "style": "right"},
		{"name": "Aj Jacobs", "role": "bat", "bat": 82, "bowl": 20, "pace": 117, "style": "right"},
		{"name": "Qadir Nkosi", "role": "keeper", "bat": 77, "bowl": 0, "pace": 111, "style": "right"},
		{"name": "Lungi Dube", "role": "allrounder", "bat": 74, "bowl": 74, "pace": 128, "style": "left"},
		{"name": "Marco van Wyk", "role": "pace", "bat": 37, "bowl": 88, "pace": 145, "style": "right"},
		{"name": "Andile Maseko", "role": "pace", "bat": 34, "bowl": 84, "pace": 142, "style": "right"},
		{"name": "Sipho Ntuli", "role": "spin", "bat": 38, "bowl": 82, "pace": 89, "style": "right"},
		{"name": "Evan Coetzee", "role": "spin", "bat": 35, "bowl": 78, "pace": 91, "style": "left"},
	],
	"Sri Lanka": [
		{"name": "Kusal Fernando", "role": "bat", "bat": 88, "bowl": 16, "pace": 118, "style": "right"},
		{"name": "Chamika Perera", "role": "bat", "bat": 85, "bowl": 20, "pace": 120, "style": "left"},
		{"name": "Dinesh Silva", "role": "bat", "bat": 83, "bowl": 18, "pace": 117, "style": "right"},
		{"name": "Pathum Jayawardena", "role": "allrounder", "bat": 78, "bowl": 71, "pace": 126, "style": "right"},
		{"name": "Isuru Bandara", "role": "bat", "bat": 80, "bowl": 22, "pace": 116, "style": "right"},
		{"name": "Lasith Mendis", "role": "keeper", "bat": 76, "bowl": 0, "pace": 110, "style": "right"},
		{"name": "Ashen Ranasinghe", "role": "allrounder", "bat": 73, "bowl": 72, "pace": 125, "style": "left"},
		{"name": "Nuwan Weerasinghe", "role": "pace", "bat": 34, "bowl": 83, "pace": 138, "style": "right"},
		{"name": "Suranga Wickram", "role": "pace", "bat": 32, "bowl": 80, "pace": 136, "style": "right"},
		{"name": "Tharindu Herath", "role": "spin", "bat": 38, "bowl": 85, "pace": 87, "style": "right"},
		{"name": "Dushan Gunaratne", "role": "spin", "bat": 35, "bowl": 80, "pace": 89, "style": "left"},
	],
	"Bangladesh": [
		{"name": "Tanvir Hossain", "role": "bat", "bat": 85, "bowl": 16, "pace": 117, "style": "right"},
		{"name": "Rakib Islam", "role": "bat", "bat": 83, "bowl": 20, "pace": 119, "style": "left"},
		{"name": "Nayeem Chowdhury", "role": "bat", "bat": 81, "bowl": 18, "pace": 116, "style": "right"},
		{"name": "Sabbir Rahman", "role": "allrounder", "bat": 76, "bowl": 70, "pace": 124, "style": "right"},
		{"name": "Ashraful Karim", "role": "bat", "bat": 79, "bowl": 22, "pace": 115, "style": "right"},
		{"name": "Mushfiq Noor", "role": "keeper", "bat": 75, "bowl": 0, "pace": 109, "style": "right"},
		{"name": "Shakil Ahmed", "role": "allrounder", "bat": 72, "bowl": 72, "pace": 124, "style": "left"},
		{"name": "Taskin Molla", "role": "pace", "bat": 33, "bowl": 82, "pace": 137, "style": "right"},
		{"name": "Mustafa Ripon", "role": "pace", "bat": 31, "bowl": 79, "pace": 134, "style": "right"},
		{"name": "Nasum Hasan", "role": "spin", "bat": 37, "bowl": 84, "pace": 86, "style": "right"},
		{"name": "Rishad Alam", "role": "spin", "bat": 34, "bowl": 79, "pace": 88, "style": "left"},
	],
	"West Indies": [
		{"name": "Andre Charles", "role": "bat", "bat": 88, "bowl": 15, "pace": 121, "style": "right"},
		{"name": "Kyle Baptiste", "role": "bat", "bat": 85, "bowl": 18, "pace": 120, "style": "left"},
		{"name": "Shamar Lewis", "role": "bat", "bat": 84, "bowl": 22, "pace": 118, "style": "right"},
		{"name": "Rovman Blackwood", "role": "allrounder", "bat": 79, "bowl": 71, "pace": 128, "style": "right"},
		{"name": "Nicolas Pierre", "role": "bat", "bat": 81, "bowl": 20, "pace": 116, "style": "right"},
		{"name": "Jermaine Thomas", "role": "keeper", "bat": 76, "bowl": 0, "pace": 110, "style": "right"},
		{"name": "Dwayne Grant", "role": "allrounder", "bat": 74, "bowl": 73, "pace": 127, "style": "left"},
		{"name": "Alzarri Joseph", "role": "pace", "bat": 35, "bowl": 84, "pace": 143, "style": "right"},
		{"name": "Oshane Miller", "role": "pace", "bat": 32, "bowl": 81, "pace": 141, "style": "right"},
		{"name": "Akeem Ward", "role": "spin", "bat": 38, "bowl": 80, "pace": 88, "style": "right"},
		{"name": "Fabian Rouse", "role": "spin", "bat": 35, "bowl": 77, "pace": 90, "style": "left"},
	],
	"Afghanistan": [
		{"name": "Rahmatullah Zadran", "role": "bat", "bat": 85, "bowl": 16, "pace": 116, "style": "right"},
		{"name": "Ibrahim Ghazni", "role": "bat", "bat": 83, "bowl": 20, "pace": 118, "style": "left"},
		{"name": "Hashmat Stanikzai", "role": "bat", "bat": 81, "bowl": 22, "pace": 115, "style": "right"},
		{"name": "Naveed Karimi", "role": "allrounder", "bat": 76, "bowl": 72, "pace": 124, "style": "right"},
		{"name": "Sediq Wafa", "role": "bat", "bat": 79, "bowl": 20, "pace": 114, "style": "right"},
		{"name": "Gulbuddin Safi", "role": "keeper", "bat": 74, "bowl": 0, "pace": 108, "style": "right"},
		{"name": "Zahir Noori", "role": "allrounder", "bat": 71, "bowl": 71, "pace": 123, "style": "left"},
		{"name": "Samiullah Ahmadzai", "role": "pace", "bat": 33, "bowl": 82, "pace": 136, "style": "right"},
		{"name": "Khalid Hassan", "role": "pace", "bat": 31, "bowl": 79, "pace": 133, "style": "right"},
		{"name": "Rashid Sultani", "role": "spin", "bat": 37, "bowl": 87, "pace": 87, "style": "right"},
		{"name": "Mujeeb Fahim", "role": "spin", "bat": 34, "bowl": 82, "pace": 88, "style": "left"},
	],
}

const STADIUMS := [
	{"name": "Mahadev National Stadium", "city": "Mumbai", "capacity": 68000, "pitch": "balanced", "outfield": 0.62, "roof": true},
	{"name": "Lords of the East", "city": "Kolkata", "capacity": 66000, "pitch": "spin", "outfield": 0.58, "roof": false},
	{"name": "Bharat Oval", "city": "Chennai", "capacity": 52000, "pitch": "spin", "outfield": 0.6, "roof": false},
	{"name": "Coral Bay Ground", "city": "Melbourne", "capacity": 90000, "pitch": "pace", "outfield": 0.68, "roof": false},
	{"name": "The Basin Arena", "city": "Auckland", "capacity": 46000, "pitch": "balanced", "outfield": 0.6, "roof": false},
	{"name": "Desert Palm Stadium", "city": "Dubai", "capacity": 54000, "pitch": "batting", "outfield": 0.66, "roof": true},
]

## mode: overs per innings (-1 means Test rules), squad, label
const MODES := {
	"Quick Match": {"overs": 10, "label": "10 overs a side"},
	"T10": {"overs": 10, "label": "10 overs a side"},
	"T20": {"overs": 20, "label": "20 overs a side"},
	"ODI": {"overs": 50, "label": "50 overs a side"},
	"Test": {"overs": 90, "label": "Test match, 4 innings"},
	"World Cup": {"overs": 20, "label": "T20 World Cup, 12 teams"},
	"Tournament": {"overs": 20, "label": "T20 knockout tournament"},
	"Career": {"overs": 20, "label": "Career, 5 seasons"},
	"Practice": {"overs": 5, "label": "Practice nets, no pressure"},
}

## Shop / cosmetics are fictional. Pictures are drawn in code, no external art.
var settings := {
	"graphics": "Medium",        # Low | Medium | High | Ultra
	"resolution_scale": 1.0,
	"shadows": true,
	"crowd": true,
	"weather": "Clear",          # Clear | Cloudy | Overcast | Drizzle
	"time_of_day": "Day",        # Day | Evening | Night
	"music": 0.55,
	"sfx": 0.85,
	"commentary": true,
	"difficulty": "Pro",         # Rookie | Pro | Legend
	"batting_camera": "broadcast",
	"auto_run": true,
}

var profile := {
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
}

var last_result := {}
var pending_match := {}


func team_kit(team: String) -> Dictionary:
	if TEAM_KITS.has(team):
		return TEAM_KITS[team]
	return TEAM_KITS["India"]


## Kit for a dress style. "whites" gives the cream clothes of red-ball
## cricket with the team's colour on collar, cuffs and crest.
func team_kit_for(team: String, style: String) -> Dictionary:
	var k := team_kit(team).duplicate()
	if style == "whites":
		var trim: Color = k.get("cap", k["shirt"])
		var white := Color(0.95, 0.95, 0.92)
		k["shirt"] = white
		k["pants"] = Color(0.94, 0.94, 0.91)
		k["trim"] = trim
		k["sleeve"] = white
		k["collar"] = trim
		k["gradient"] = 0.0
	elif style == "umpire":
		k = {"shirt": Color(0.93, 0.94, 0.96), "trim": Color(0.04, 0.04, 0.05), "pants": Color(0.04, 0.04, 0.05), "accent": Color(0.9, 0.2, 0.2), "code": ""}
	return k


## The people in each country's squad have similar complexions.
const SKIN_TONES := {
	"India": [0, 1, 1, 3, 4, 4], "Pakistan": [1, 3, 4, 4], "Sri Lanka": [3, 4, 4], "Bangladesh": [3, 4, 4],
	"Afghanistan": [1, 3, 3], "Australia": [2, 5, 5, 1], "England": [2, 5, 5, 1],
	"New Zealand": [2, 5, 1, 3], "South Africa": [3, 4, 2, 1], "West Indies": [3, 4, 4],
}


func squad(team: String) -> Array:
	if SQUADS.has(team):
		return SQUADS[team]
	return SQUADS["India"]


func playing_eleven(team: String) -> Array:
	return squad(team).slice(0, 11)


func bowler_types(team: String) -> Array:
	var out := []
	for p in playing_eleven(team):
		if float(p["bowl"]) > 40.0:
			out.append(p)
	return out


func bowler_by_name(team: String, pname: String) -> Dictionary:
	for p in playing_eleven(team):
		if p["name"] == pname:
			return p
	return playing_eleven(team)[0]


func set_setting(key: String, value) -> void:
	settings[key] = value
	settings_changed.emit()


func difficulty_scale() -> float:
	match String(settings["difficulty"]):
		"Rookie": return 0.75
		"Legend": return 1.25
		_: return 1.0
