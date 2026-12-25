extends Node3D
## debug helper: --snap-out=<prefix> --snap-shots=a,b,c --snap-cols=3
## Puts a studio scene around one of the player models and saves pictures of it.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "user://snap"
	var kind := "batsman"
	var team := "India"
	var team2 := "Australia"
	var scene := "lineup"
	var anim := "stance"
	var names := ""
	var extra := ""
	var cam := "front"
	for a in args:
		if a.begins_with("--snap-out="): out = a.get_slice("=", 1)
		elif a.begins_with("--snap-kind="): kind = a.get_slice("=", 1)
		elif a.begins_with("--snap-team="): team = a.get_slice("=", 1)
		elif a.begins_with("--snap-team2="): team2 = a.get_slice("=", 1)
		elif a.begins_with("--snap-scene="): scene = a.get_slice("=", 1)
		elif a.begins_with("--snap-anim="): anim = a.get_slice("=", 1)
		elif a.begins_with("--snap-names="): names = a.get_slice("=", 1)
		elif a.begins_with("--snap-extra="): extra = a.get_slice("=", 1)
		elif a.begins_with("--snap-cam="): cam = a.get_slice("=", 1)
	var env := Environment.new()
	if args.has("--snap-dbg"):
		env.glow_enabled = true
		env.ssao_enabled = true
	var we := WorldEnvironment.new()
	add_child(we)
	if args.has("--snap-fwd"):
		var mm0 := (load("res://scenes/Match.tscn") as PackedScene).instantiate()
		mm0.set_meta("fwd", true)
		add_child(mm0)
		for i in 6:
			await get_tree().process_frame
		print("FWD_TEST_OK")
		get_tree().quit(0)
		return
	if scene == "stadium" or scene == "match":
		var st: Dictionary = StadiumBuilder.build(self, {"pitch": "balanced", "weather": "Clear", "time_of_day": "Day", "crowd": true, "capacity": 60000, "shadows": true, "graphics": "Medium"})
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.30, 0.42, 0.55)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.75, 0.82, 0.95)
		env.ambient_light_energy = 0.75
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_white = 4.0
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.25, 0.45, 0.8)
		sky_mat.sky_horizon_color = Color(0.75, 0.85, 0.95)
		sky_mat.ground_bottom_color = Color(0.2, 0.25, 0.2)
		sky_mat.ground_horizon_color = Color(0.6, 0.7, 0.7)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env.sky = sky
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 1.0
		we.environment = env
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-48, 35, 0)
		sun.light_energy = 1.25
		sun.shadow_enabled = true
		add_child(sun)
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 60)
		ground.mesh = pm
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.16, 0.34, 0.15)
		gm.roughness = 0.95
		ground.material_override = gm
		add_child(ground)
	var cam3 := Camera3D.new()
	add_child(cam3)
	cam3.current = true
	var actors: Array = []
	if scene == "lineup":
		var list := names.split(",", false)
		var kinds := kind.split(",", false)
		var teams := team.split(",", false)
		for i in list.size():
			var nm: String = list[i]
			var tm: String = teams[i % teams.size()]
			var kd: String = kinds[i % kinds.size()]
			var pd := {"name": nm, "bat": 80, "bowl": 50}
			for p in GameData.squad(tm):
				if p["name"] == nm:
					pd = p
			var a := PlayerActor.new()
			add_child(a)
			a.setup(kd, GameData.team_kit_for(tm, extra if extra != "" else "coloured"), pd, 1.0, CharacterBuilder.M_SKIN, true, extra if extra != "" else "coloured")
			a.position = Vector3((i - (list.size() - 1) * 0.5) * 1.25, 0, 0)
			a.rotation.y = PI if cam == "back" else (PI * 0.35 if cam == "quarter" else 0.0)
			a.play(anim, 0.0)
			actors.append(a)
		var dist := 3.2 + list.size() * 0.75
		cam3.fov = 32.0
		cam3.position = Vector3(0, 1.25, dist)
		cam3.look_at(Vector3(0, 0.98, 0), Vector3.UP)
	elif scene == "closeup":
		var list := names.split(",", false)
		var kinds := kind.split(",", false)
		var teams := team.split(",", false)
		for i in list.size():
			var nm: String = list[i]
			var tm: String = teams[i % teams.size()]
			var kd: String = kinds[i % kinds.size()]
			var pd := {"name": nm, "bat": 80, "bowl": 50}
			for p in GameData.squad(tm):
				if p["name"] == nm:
					pd = p
			var a := PlayerActor.new()
			add_child(a)
			a.setup(kd, GameData.team_kit_for(tm, extra if extra != "" else "coloured"), pd, 1.0, CharacterBuilder.M_SKIN, true, extra if extra != "" else "coloured")
			a.position = Vector3((i - (list.size() - 1) * 0.5) * 1.3, 0, 0)
			a.rotation.y = PI if cam == "back" else (PI * 0.35 if cam == "quarter" else 0.0)
			a.play(anim, 0.0)
			actors.append(a)
		var dist2 := 1.9 + list.size() * 0.6
		cam3.fov = 34.0
		cam3.position = Vector3(0, 1.42, dist2)
		cam3.look_at(Vector3(0, 1.38, 0), Vector3.UP)
	elif scene == "match":
		# a normal match, auto-played, the match camera takes the pictures
		var mm := (load("res://scenes/Match.tscn") as PackedScene).instantiate()
		mm.set_meta("snap", out)
		add_child(mm)
		return
	var frames := 3
	for i in frames:
		await get_tree().process_frame
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out + ".png")
	print("SNAP_OK ", out, " ", img.get_size())
	if args.has("--snap-wait"):
		print("SNAP_WAIT")
		return
	get_tree().quit(0)
