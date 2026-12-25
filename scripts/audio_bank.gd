extends Node
## All sound is synthesized at start-up. No external audio files needed.

const RATE := 22050

var streams := {}
var players := {}
var crowd_player: AudioStreamPlayer
var last_play := {}

var voice_player: AudioStreamPlayer
var voice_cache := {}
var voice_queue: Array = []
var voice_gap := 0.0
var voice_line := ""
var voice_lines := 0
var debug_voice := false
var settings_node: Node = null


func _ready() -> void:
	debug_voice = "--debug-voice" in OS.get_cmdline_user_args()
	_build_streams()
	_start_crowd()
	_start_voice()


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _pack(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampf(samples[i], -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


func _env(t: float, attack: float, decay: float) -> float:
	if t < attack:
		return t / maxf(attack, 0.0001)
	return exp(-(t - attack) / maxf(decay, 0.0001))


func _build_streams() -> void:
	streams["bat_hit"] = _pack(_make_bat_hit(0.9, 1.0))
	streams["bat_edge"] = _pack(_make_bat_hit(0.45, 1.7))
	streams["ball_bounce"] = _pack(_make_bounce())
	streams["stumps"] = _pack(_make_stumps())
	streams["catch"] = _pack(_make_glove())
	streams["cheer"] = _pack(_make_cheer(2.8, 1.0))
	streams["cheer_short"] = _pack(_make_cheer(1.4, 0.7))
	streams["crowd_loop"] = _pack(_make_crowd(6.0))
	streams["four"] = _pack(_make_chime([523.25, 659.25, 783.99], 1.1))
	streams["six"] = _pack(_make_chime([523.25, 659.25, 783.99, 1046.5], 1.4))
	streams["wicket"] = _pack(_make_chime([392.0, 311.13, 261.63], 1.0))
	streams["whistle"] = _pack(_make_whistle())
	streams["ui_click"] = _pack(_make_click())
	streams["whoosh"] = _pack(_make_whoosh())
	streams["run"] = _pack(_make_run())

	for k in streams.keys():
		var p := AudioStreamPlayer.new()
		p.stream = streams[k]
		p.bus = "Master"
		add_child(p)
		players[k] = p


func _make_bat_hit(volume: float, pitch: float) -> PackedFloat32Array:
	var n := int(RATE * 0.22)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(7)
	var freq := 780.0 * pitch
	for i in n:
		var t := float(i) / RATE
		var noise := (r.randf() * 2.0 - 1.0) * 0.55
		var ring := sin(TAU * freq * t) * 0.4 + sin(TAU * (freq * 1.57) * t) * 0.22 + sin(TAU * (freq * 2.31) * t) * 0.12
		out[i] = (ring + noise) * _env(t, 0.0008, 0.028) * volume
	return out


func _make_bounce() -> PackedFloat32Array:
	var n := int(RATE * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(11)
	for i in n:
		var t := float(i) / RATE
		var thump := sin(TAU * 140.0 * t) * 0.55 + sin(TAU * 310.0 * t) * 0.15
		out[i] = (thump + (r.randf() * 2.0 - 1.0) * 0.2) * _env(t, 0.001, 0.03)
	return out


func _make_stumps() -> PackedFloat32Array:
	var n := int(RATE * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(23)
	for i in n:
		var t := float(i) / RATE
		var wood := 0.0
		for f in [420.0, 690.0, 980.0, 1440.0]:
			wood += sin(TAU * f * t + sin(t * 30.0) * 1.5) / 4.0
		var hits := _env(t, 0.001, 0.12) + 0.6 * _env(maxf(t - 0.11, 0.0), 0.001, 0.08)
		out[i] = (wood * hits + (r.randf() * 2.0 - 1.0) * 0.25 * _env(t, 0.001, 0.05)) * 0.7
	return out


func _make_glove() -> PackedFloat32Array:
	var n := int(RATE * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(31)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 220.0 * t) * 0.5 + (r.randf() * 2.0 - 1.0) * 0.4) * _env(t, 0.001, 0.02) * 0.8
	return out


func _make_cheer(length: float, gain: float) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(41)
	var low := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := r.randf() * 2.0 - 1.0
		low = lerpf(low, nz, 0.03)
		mid = lerpf(mid, nz, 0.18)
		var swell := sin(PI * clampf(t / length, 0.0, 1.0))
		var voices := 0.0
		for k in 3:
			voices += sin(TAU * (330.0 + k * 57.0) * t + k) * 0.12
		out[i] = (low * 2.2 + mid * 0.5 + voices) * swell * 0.5 * gain
	return out


func _make_crowd(length: float) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(53)
	var a := 0.0
	var b := 0.0
	for i in n:
		var nz := r.randf() * 2.0 - 1.0
		a = lerpf(a, nz, 0.02)
		b = lerpf(b, nz, 0.25)
		out[i] = (a * 1.6 + b * 0.25) * 0.32
	return out


func _make_chime(freqs: Array, length: float) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in freqs.size():
			var start := k * 0.09
			if t >= start:
				var tt := t - start
				v += sin(TAU * float(freqs[k]) * tt) * exp(-tt * 3.4) * 0.3
		out[i] = v * clampf(1.4 - t / length, 0.0, 1.0)
	return out


func _make_whistle() -> PackedFloat32Array:
	var n := int(RATE * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var trem := 1.0 + sin(TAU * 9.0 * t) * 0.25
		out[i] = (sin(TAU * 2100.0 * t) * 0.5 + sin(TAU * 2650.0 * t) * 0.25) * trem * _env(t, 0.02, 0.18) * 0.35
	return out


func _make_click() -> PackedFloat32Array:
	var n := int(RATE * 0.06)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * 1200.0 * t) * _env(t, 0.001, 0.008) * 0.3
	return out


func _make_whoosh() -> PackedFloat32Array:
	var n := int(RATE * 0.35)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(67)
	var a := 0.0
	for i in n:
		var t := float(i) / RATE
		a = lerpf(a, r.randf() * 2.0 - 1.0, 0.4)
		out[i] = a * sin(PI * clampf(t / 0.35, 0.0, 1.0)) * 0.25
	return out


func _make_run() -> PackedFloat32Array:
	var n := int(RATE * 0.2)
	var out := PackedFloat32Array()
	out.resize(n)
	var r := _rng(71)
	for i in n:
		var t := float(i) / RATE
		var thud := sin(TAU * 90.0 * t) * _env(t, 0.001, 0.05)
		out[i] = (thud + (r.randf() * 2.0 - 1.0) * 0.1 * _env(t, 0.001, 0.03)) * 0.35
	return out


func _start_crowd() -> void:
	crowd_player = AudioStreamPlayer.new()
	crowd_player.stream = streams["crowd_loop"]
	crowd_player.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	crowd_player.stream.loop_end = streams["crowd_loop"].data.size() / 2
	crowd_player.volume_db = -14.0
	add_child(crowd_player)
	if _allowed():
		crowd_player.play()


func _allowed() -> bool:
	return true


func play(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not players.has(name):
		return
	var p: AudioStreamPlayer = players[name]
	p.pitch_scale = pitch
	p.volume_db = volume_db + linear_to_db(maxf(float(_settings().get("sfx", 0.85)), 0.02))
	p.play()


## Settings live in the GameData autoload. Look it up by name so the bank also
## works in a headless test, where the autoload is not started.
func _settings() -> Dictionary:
	if settings_node == null or not is_instance_valid(settings_node):
		if get_tree() != null:
			settings_node = get_tree().root.get_node_or_null("GameData")
		if settings_node == null:
			var n := get_parent()
			while n != null:
				if n.name == "GameData":
					settings_node = n
					break
				n = n.get_parent()
	if settings_node == null:
		return {}
	var s = settings_node.get("settings")
	return s if s is Dictionary else {}


func play_ui() -> void:
	play("ui_click", -8.0)


func play_bat(quality: float, power: float) -> void:
	var vol := lerpf(-14.0, 1.0, clampf(power, 0.0, 1.0))
	if quality < 0.35:
		play("bat_edge", vol - 4.0, 1.05)
	else:
		play("bat_hit", vol, lerpf(1.08, 0.94, clampf(power, 0.0, 1.0)))


func stop_crowd() -> void:
	if crowd_player and crowd_player.playing:
		crowd_player.stop()


func crowd_level(db: float) -> void:
	if crowd_player:
		crowd_player.volume_db = db


# ---------------------------------------------------------------- voice
## Voice commentary is synthesized from the text with a formant speech synth,
## like the other sounds. Each word is made once, then cached.

const VOICE_GAP := 0.03

const NUM_SMALL := [
	"zero", "one", "two", "three", "four", "five", "six", "seven",
	"eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen",
	"fifteen", "sixteen", "seventeen", "eighteen", "nineteen",
]
const NUM_TENS := ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]

## type, f1, f2, f3, length in seconds. Vowels and voiced sounds use f1..f3,
## fricatives use f1 as the noise centre and f2 as the gain.
const PHONE := {
	"A": ["v", 730.0, 1090.0, 2440.0, 0.12],
	"E": ["v", 530.0, 1840.0, 2480.0, 0.10],
	"I": ["v", 300.0, 2200.0, 2950.0, 0.09],
	"O": ["v", 570.0, 860.0, 2410.0, 0.12],
	"U": ["v", 320.0, 880.0, 2250.0, 0.10],
	"_": ["v", 500.0, 1480.0, 2500.0, 0.05],
	"B": ["p", 700.0, 0.9, 0.0, 0.055],
	"D": ["p", 1600.0, 0.9, 0.0, 0.05],
	"G": ["p", 1400.0, 0.9, 0.0, 0.055],
	"K": ["p", 1900.0, 0.9, 0.0, 0.06],
	"P": ["p", 800.0, 0.9, 0.0, 0.055],
	"T": ["p", 1800.0, 0.9, 0.0, 0.05],
	"F": ["f", 2400.0, 0.5, 0.0, 0.08],
	"H": ["f", 1500.0, 0.25, 0.0, 0.05],
	"J": ["f", 2300.0, 0.45, 0.0, 0.07],
	"S": ["f", 4800.0, 0.55, 0.0, 0.085],
	"CH": ["f", 2800.0, 0.5, 0.0, 0.09],
	"SH": ["f", 2800.0, 0.5, 0.0, 0.09],
	"TH": ["f", 4200.0, 0.4, 0.0, 0.07],
	"V": ["f", 1900.0, 0.35, 0.0, 0.06],
	"Z": ["f", 3800.0, 0.45, 0.0, 0.07],
	"L": ["l", 360.0, 1200.0, 2600.0, 0.07],
	"R": ["l", 420.0, 1350.0, 1700.0, 0.07],
	"W": ["l", 300.0, 700.0, 2200.0, 0.06],
	"M": ["n", 260.0, 1000.0, 2300.0, 0.075],
	"N": ["n", 280.0, 1400.0, 2500.0, 0.07],
}

const DIGRAPHS := {
	"ch": "CH", "sh": "SH", "th": "TH", "ph": "F", "wh": "W",
	"ck": "K", "ng": "N", "oo": "U", "ee": "I", "ea": "I", "ie": "I",
	"ai": "E", "ay": "E", "ei": "E", "ou": "A", "ow": "A", "au": "O",
	"aw": "O", "oi": "OI", "oy": "OI", "qu": "KW",
}

const CONSONANT_CODES := {
	"b": "B", "c": "K", "d": "D", "f": "F", "g": "G", "h": "H",
	"j": "J", "k": "K", "l": "L", "m": "M", "n": "N", "p": "P",
	"q": "K", "r": "R", "s": "S", "t": "T", "v": "V", "w": "W",
	"x": "KS", "z": "Z",
}

const SHORT_VOWELS := {"a": "A", "e": "E", "i": "I", "o": "O", "u": "U", "y": "I"}

## Short forms that sound wrong when the synth reads the letters.
const SPEAK_FIX := {
	"ov": "overs", "ovs": "overs", "wkt": "wicket", "wkts": "wickets",
	"vs": "versus", "dls": "D L S", "lbw": "L B W", "odi": "one day",
	"t20": "t twenty", "t10": "t ten", "nr": "no result",
}


func _start_voice() -> void:
	voice_player = AudioStreamPlayer.new()
	voice_player.name = "Voice"
	voice_player.volume_db = -4.0
	add_child(voice_player)


func _process(delta: float) -> void:
	if voice_player == null or voice_queue.is_empty():
		return
	if voice_player.playing:
		return
	if voice_gap > 0.0:
		voice_gap -= delta
		return
	_next_word()


## Speak one commentary line. A new line replaces the line that is playing.
func speak(text: String) -> void:
	if voice_player == null:
		return
	if not bool(_settings().get("commentary", true)):
		return
	var line := _clean_text(text)
	if line == "":
		return
	voice_line = line
	voice_lines += 1
	if debug_voice:
		print("VOICE: ", line)
	voice_queue.clear()
	var words := line.split(" ", false)
	for i in words.size():
		voice_queue.append([words[i], i == words.size() - 1])
	if voice_player.playing:
		voice_player.stop()
	voice_gap = 0.0
	_next_word()


func _next_word() -> void:
	if voice_queue.is_empty():
		voice_line = ""
		return
	var item: Array = voice_queue.pop_front()
	voice_player.stream = _word_stream(String(item[0]), bool(item[1]))
	voice_player.volume_db = -3.0 + linear_to_db(maxf(float(_settings().get("sfx", 0.85)), 0.05))
	voice_player.play()
	voice_gap = VOICE_GAP


func _clean_text(text: String) -> String:
	var t := _expand_scores(text)
	for bad in ["\n", "\t", "!", "?", ".", ",", ";", ":", "'", "\"", "(", ")", "-", "/", "%", "*", "_"]:
		t = t.replace(bad, " ")
	var words: Array = []
	for part in t.split(" ", false):
		var low := String(part).to_lower()
		if SPEAK_FIX.has(low):
			words.append(String(SPEAK_FIX[low]))
			continue
		var digits := ""
		var rest := ""
		for ch in String(part):
			if ch >= "0" and ch <= "9":
				digits += ch
			else:
				rest += ch
		if digits != "":
			words.append(_number_words(int(digits)))
			if rest != "":
				words.append(rest)
		else:
			words.append(String(part))
	var line := " ".join(words).strip_edges()
	if line.length() > 110:
		line = line.substr(0, 110)
		var sp := line.rfind(" ")
		if sp > 40:
			line = line.substr(0, sp)
	return line


## "24/0" reads as "24 for 0" and "1.4" as "1 point 4" before the numbers
## become words. A score and an over count are spoken, not spelled out.
func _expand_scores(text: String) -> String:
	var out := ""
	var n := text.length()
	for i in n:
		var ch := text[i]
		if ch == "/" and i > 0 and i + 1 < n and _is_digit(text[i - 1]) and _is_digit(text[i + 1]):
			out += " for "
		elif ch == "." and i > 0 and i + 1 < n and _is_digit(text[i - 1]) and _is_digit(text[i + 1]):
			out += " point "
		else:
			out += ch
	return out


func _is_digit(ch: String) -> bool:
	return ch >= "0" and ch <= "9"


func _number_words(n: int) -> String:
	if n < 0:
		return "minus"
	if n < 20:
		return String(NUM_SMALL[n])
	if n < 100:
		var tens: String = NUM_TENS[n / 10]
		var rest := n % 10
		return tens if rest == 0 else tens + " " + String(NUM_SMALL[rest])
	if n < 1000:
		var head: String = String(NUM_SMALL[n / 100]) + " hundred"
		var rest := n % 100
		return head if rest == 0 else head + " " + _number_words(rest)
	return str(n)


func _word_phones(word: String) -> Array:
	var w := word.to_lower()
	var out: Array = []
	var n := w.length()
	var i := 0
	while i < n:
		var c := w.substr(i, 1)
		if c < "a" or c > "z":
			i += 1
			continue
		if w.substr(i, 3) == "igh":
			out.append("A")
			out.append("I")
			i += 3
			continue
		var two := w.substr(i, 2)
		if DIGRAPHS.has(two):
			var code: String = DIGRAPHS[two]
			if code == "OI":
				out.append("O")
				out.append("I")
			elif code == "KW":
				out.append("K")
				out.append("W")
			else:
				out.append(code)
			i += 2
			continue
		if SHORT_VOWELS.has(c):
			if c == "e" and i == n - 1 and n > 2:
				i += 1
				continue
			out.append(SHORT_VOWELS[c])
			i += 1
			continue
		if CONSONANT_CODES.has(c):
			var cc: String = CONSONANT_CODES[c]
			for k in cc.length():
				out.append(cc.substr(k, 1))
		if i + 1 < n and w.substr(i + 1, 1) == c:
			i += 2
		else:
			i += 1
	return out


func _word_stream(word: String, last: bool) -> AudioStreamWAV:
	var key := word.to_lower() + ("|1" if last else "|0")
	if voice_cache.has(key):
		return voice_cache[key]
	var phones := _word_phones(word)
	var samples := PackedFloat32Array()
	var rnd := _rng(absi(word.hash()) % 99991 + 7)
	var f0 := 104.0 if last else 118.0
	var count := phones.size()
	for idx in count:
		var code: String = phones[idx]
		if not PHONE.has(code):
			continue
		var d: Array = PHONE[code]
		var n := int(RATE * float(d[4]))
		if n <= 0:
			continue
		var drop := 1.0
		if last and idx >= count - 2:
			drop = 0.93
		match String(d[0]):
			"v":
				samples.append_array(_voiced_block(n, f0, f0 * drop, float(d[1]), float(d[2]), float(d[3]), 0.5, 0.015, rnd))
				f0 *= drop
			"l":
				samples.append_array(_voiced_block(n, f0, f0 * drop, float(d[1]), float(d[2]), float(d[3]), 0.32, 0.02, rnd))
			"n":
				samples.append_array(_voiced_block(n, f0, f0 * drop, float(d[1]), float(d[2]), float(d[3]), 0.28, 0.01, rnd))
			"f":
				samples.append_array(_noise_block(n, float(d[1]), 1200.0, float(d[2]) * 0.55, rnd))
			"p":
				samples.append_array(_silence(int(RATE * 0.02)))
				samples.append_array(_noise_block(n, float(d[1]), 1800.0, float(d[2]) * 0.7, rnd))
	var peak := 0.0
	for v in samples:
		peak = maxf(peak, absf(v))
	if peak > 0.0001:
		var k := 0.72 / peak
		for i in samples.size():
			samples[i] = samples[i] * k
	var st := _pack(samples)
	if voice_cache.size() > 700:
		voice_cache.clear()
	voice_cache[key] = st
	return st


func _silence(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(maxi(n, 0))
	out.fill(0.0)
	return out


func _voiced_block(n: int, f0_start: float, f0_end: float, f1: float, f2: float, f3: float, gain: float, breath: float, r: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var freq := [f1, f2, f3]
	var b1 := [0.0, 0.0, 0.0]
	var b2 := [0.0, 0.0, 0.0]
	var g := [0.0, 0.0, 0.0]
	var y1 := [0.0, 0.0, 0.0]
	var y2 := [0.0, 0.0, 0.0]
	var bw := [90.0, 110.0, 160.0]
	for k in 3:
		var a := exp(-PI * bw[k] / RATE)
		var th := TAU * clampf(freq[k], 150.0, RATE * 0.45) / RATE
		b1[k] = 2.0 * a * cos(th)
		b2[k] = -a * a
		g[k] = 1.0 - b1[k] - b2[k]
	var inv := 1.0 / float(maxi(n - 1, 1))
	var phase := 0.0
	for i in n:
		var t := float(i) * inv
		phase += lerpf(f0_start, f0_end, t) / RATE
		if phase >= 1.0:
			phase -= 1.0
		var src := -0.35
		if phase < 0.4:
			src = sin(PI * phase / 0.4) - 0.35
		if breath > 0.0:
			src += (r.randf() * 2.0 - 1.0) * breath
		var v := 0.0
		for k in 3:
			var y: float = g[k] * src + b1[k] * y1[k] + b2[k] * y2[k]
			y2[k] = y1[k]
			y1[k] = y
			v += y * (1.0 if k == 0 else 0.65)
		var env := 1.0
		if t < 0.1:
			env = t / 0.1
		elif t > 0.86:
			env = (1.0 - t) / 0.14
		out[i] = v * gain * env
	return out


func _noise_block(n: int, center: float, bw: float, gain: float, r: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var a := exp(-PI * bw / RATE)
	var th := TAU * clampf(center, 200.0, RATE * 0.45) / RATE
	var b1 := 2.0 * a * cos(th)
	var b2 := -a * a
	var g := (1.0 - b1 - b2) * 0.6
	var y1 := 0.0
	var y2 := 0.0
	var inv := 1.0 / float(maxi(n - 1, 1))
	for i in n:
		var t := float(i) * inv
		var y: float = g * (r.randf() * 2.0 - 1.0) + b1 * y1 + b2 * y2
		y2 = y1
		y1 = y
		var env := 1.0
		if t < 0.15:
			env = t / 0.15
		elif t > 0.6:
			env = (1.0 - t) / 0.4
		out[i] = y * gain * env
	return out
