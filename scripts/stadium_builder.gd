extends RefCounted
class_name StadiumBuilder
## Builds a full cricket stadium: mowed outfield, pitch and creases, stumps,
## boundary rope and ad boards, tiered stands with animated crowd, pavilion,
## floodlights, big screen, sky, weather and lighting.
## Returns a dictionary with the important nodes.

const PITCH_HALF := 10.06
const PITCH_WIDTH := 3.05
const BOUNDARY_R := 66.0

const GRASS_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 grass_dark : source_color = vec3(0.11, 0.30, 0.10);
uniform vec3 grass_light : source_color = vec3(0.17, 0.40, 0.14);
uniform float stripe_width = 7.0;
uniform float wetness = 0.0;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// smooth value noise: fine grass grain instead of hard squares
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	// mowed stripes, soft edges, the way a real outfield is cut
	float s = abs(fract(world_pos.z / stripe_width) - 0.5) * 2.0;
	vec3 col = mix(grass_dark, grass_light, smoothstep(0.25, 0.95, s));
	// two scales of grain keep the surface from looking flat
	float n = grain(world_pos.xz * 1.4) * 0.6 + grain(world_pos.xz * 9.0) * 0.4;
	col *= 0.9 + n * 0.2;
	// the far ground is a little paler in real light
	float dist = length(world_pos.xz);
	col = mix(col, col * 1.1, smoothstep(30.0, 85.0, dist));
	// worn, drier ground in front of each batting crease: a soft round patch,
	// the way bowlers' follow-through and batters' feet thin the grass out
	float wear = 1.0 - smoothstep(1.0, 11.0, distance(world_pos.xz, vec2(0.0, 9.5)));
	wear = max(wear, 1.0 - smoothstep(1.0, 11.0, distance(world_pos.xz, vec2(0.0, -9.5))));
	col = mix(col, col * vec3(0.97, 0.975, 0.92), wear * 0.22);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.5, wetness);
	SPECULAR = 0.25;
}
"""

const CROWD_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying float phase;

void vertex() {
	phase = float(INSTANCE_ID % 131) * 0.73;
	float h = VERTEX.y;
	VERTEX.y += sin(TIME * (1.4 + fract(phase) * 1.6) + phase) * 0.05 * smoothstep(0.0, 0.9, h);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
}
"""


static func shader_material(code: String, params: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params.keys():
		m.set_shader_parameter(k, params[k])
	return m


static func mesh_instance(mesh: Mesh, mat: Material, parent: Node3D, pos: Vector3, rot: Vector3 = Vector3.ZERO, name: String = "Mesh", shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.name = name
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func label3d(text: String, size: int, color: Color, parent: Node3D, pos: Vector3, rot: Vector3 = Vector3.ZERO, pixel: float = 0.01, billboard: bool = false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = color
	l.outline_size = 0
	l.pixel_size = pixel
	l.position = pos
	l.rotation_degrees = rot
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(l)
	return l


static func build(parent: Node3D, cfg: Dictionary = {}) -> Dictionary:
	# a fixed seed, so a ground looks the same every time it is built
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var pitch_kind: String = cfg.get("pitch", "balanced")
	var night: bool = String(cfg.get("time_of_day", "Day")) == "Night"
	var evening: bool = String(cfg.get("time_of_day", "Day")) == "Evening"
	var weather: String = cfg.get("weather", "Clear")
	var crowd_on: bool = cfg.get("crowd", true)
	var capacity: int = cfg.get("capacity", 60000)
	var shadows: bool = cfg.get("shadows", true)
	var out := {}

	# ---------- environment ----------
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	if night:
		sky_mat.sky_top_color = Color(0.01, 0.02, 0.06)
		sky_mat.sky_horizon_color = Color(0.05, 0.06, 0.12)
		sky_mat.ground_horizon_color = Color(0.03, 0.04, 0.06)
	elif evening:
		sky_mat.sky_top_color = Color(0.12, 0.2, 0.42)
		sky_mat.sky_horizon_color = Color(0.95, 0.58, 0.32)
		sky_mat.ground_horizon_color = Color(0.35, 0.28, 0.24)
		sky_mat.ground_bottom_color = Color(0.1, 0.14, 0.1)
	else:
		sky_mat.sky_top_color = Color(0.1, 0.28, 0.6)
		sky_mat.sky_horizon_color = Color(0.6, 0.72, 0.85)
		sky_mat.ground_horizon_color = Color(0.35, 0.45, 0.45)
		sky_mat.ground_bottom_color = Color(0.1, 0.18, 0.12)
	if weather in ["Overcast", "Drizzle"]:
		sky_mat.sky_top_color = Color(0.35, 0.38, 0.42)
		sky_mat.sky_horizon_color = Color(0.62, 0.64, 0.67)
	sky_mat.sun_angle_max = 12.0
	sky_mat.sky_energy_multiplier = 1.0 if weather == "Clear" else 0.7
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9 if not night else 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.12
	env.ssao_enabled = shadows
	env.ssao_radius = 2.4
	env.ssao_intensity = 1.6
	env.ssil_enabled = shadows
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.78, 0.85) if not night else Color(0.05, 0.06, 0.1)
	env.fog_density = 0.0012 if weather == "Clear" else 0.005
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.0
	we.environment = env
	parent.add_child(we)
	out["env"] = env

	# ---------- lights ----------
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 0.15 if night else (1.5 if not evening else 1.1)
	sun.light_color = Color(0.85, 0.9, 1.0) if night else (Color(1.0, 0.72, 0.45) if evening else Color(1.0, 0.97, 0.9))
	sun.rotation_degrees = Vector3(-52, 40, 0) if not evening else Vector3(-16, 62, 0)
	var gfx_light: String = cfg.get("graphics", "High")
	sun.shadow_enabled = shadows and not night and gfx_light != "Low"
	sun.directional_shadow_max_distance = 40.0 if gfx_light == "Medium" else 120.0
	sun.directional_shadow_blend_splits = true
	parent.add_child(sun)
	out["sun"] = sun

	# ---------- ground ----------
	var grass_mat := shader_material(GRASS_SHADER, {})
	var ground := mesh_instance(CylinderMesh.new(), grass_mat, parent, Vector3.ZERO, Vector3.ZERO, "Outfield")
	var gm: CylinderMesh = ground.mesh
	gm.top_radius = 86.0
	gm.bottom_radius = 86.0
	gm.height = 0.6
	gm.radial_segments = 96
	gm.rings = 2
	ground.position.y = -0.3
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	out["ground"] = ground

	# distance grass skirt (bigger, darker)
	var skirt := mesh_instance(CylinderMesh.new(), _standard(Color(0.07, 0.2, 0.09), 0.95), parent, Vector3(0, -0.62, 0), Vector3.ZERO, "GrassSkirt", false)
	skirt.mesh.top_radius = 160.0
	skirt.mesh.bottom_radius = 160.0
	skirt.mesh.height = 0.2

	# ---------- pitch ----------
	var pitch_root := Node3D.new()
	pitch_root.name = "Pitch"
	parent.add_child(pitch_root)
	var pitch_col := Color(0.48, 0.4, 0.27)
	match pitch_kind:
		"spin": pitch_col = Color(0.53, 0.44, 0.3)
		"pace": pitch_col = Color(0.38, 0.35, 0.23)
		"batting": pitch_col = Color(0.56, 0.47, 0.32)
	var pitch_mat := _standard(pitch_col, 0.95)
	var pitch := mesh_instance(BoxMesh.new(), pitch_mat, pitch_root, Vector3(0, 0.005, 0), Vector3.ZERO, "PitchSurface")
	pitch.mesh.size = Vector3(PITCH_WIDTH, 0.01, PITCH_HALF * 2.0 + 4.0)
	# worn foot marks
	var wear := _standard(pitch_col.darkened(0.12), 1.0)
	for z in [PITCH_HALF - 1.2, -PITCH_HALF + 1.2]:
		var foot := mesh_instance(BoxMesh.new(), wear, pitch_root, Vector3(0.55, 0.012, z), Vector3.ZERO, "Wear", false)
		foot.mesh.size = Vector3(0.9, 0.005, 2.4)
	# crease lines
	var line_mat := _standard(Color(0.95, 0.95, 0.92), 0.6)
	for z in [PITCH_HALF, -PITCH_HALF]:
		var bowling := mesh_instance(BoxMesh.new(), line_mat, pitch_root, Vector3(0, 0.014, z), Vector3.ZERO, "Crease", false)
		bowling.mesh.size = Vector3(PITCH_WIDTH, 0.002, 0.05)
		var popping := mesh_instance(BoxMesh.new(), line_mat, pitch_root, Vector3(0, 0.014, z + (1.22 if z > 0 else -1.22)), Vector3.ZERO, "PoppingCrease", false)
		popping.mesh.size = Vector3(PITCH_WIDTH, 0.002, 0.05)
		# return creases
		for x in [-0.6, 0.6]:
			var rc := mesh_instance(BoxMesh.new(), line_mat, pitch_root, Vector3(x, 0.014, z + (0.6 if z > 0 else -0.6)), Vector3.ZERO, "ReturnCrease", false)
			rc.mesh.size = Vector3(0.05, 0.002, 1.4)
	out["pitch"] = pitch_root
	out["pitch_y"] = 0.01

	# stumps at both ends
	var stump_mat := _standard(Color(0.92, 0.9, 0.85), 0.35)
	var stumps := {}
	for end in [1, -1]:
		var holder := Node3D.new()
		holder.name = "Stumps" + ("Batsman" if end > 0 else "Bowler")
		holder.position = Vector3(0, 0, PITCH_HALF * end)
		pitch_root.add_child(holder)
		for i in 3:
			var sm := CylinderMesh.new()
			sm.top_radius = 0.02
			sm.bottom_radius = 0.022
			sm.height = 0.72
			sm.radial_segments = 10
			var sp := mesh_instance(sm, stump_mat, holder, Vector3((i - 1) * 0.1, 0.36, 0), Vector3.ZERO, "Stump")
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in 2:
			var bm := CylinderMesh.new()
			bm.top_radius = 0.012
			bm.bottom_radius = 0.012
			bm.height = 0.11
			bm.radial_segments = 8
			mesh_instance(bm, stump_mat, holder, Vector3((i - 0.5) * 0.1, 0.735, 0), Vector3(0, 0, 90), "Bail")
		stumps[end] = holder
	out["stumps"] = stumps

	# ---------- boundary and advertising ----------
	var rope_mat := _standard(Color(0.95, 0.95, 0.95), 0.6)
	var torus := TorusMesh.new()
	torus.inner_radius = BOUNDARY_R - 0.12
	torus.outer_radius = BOUNDARY_R + 0.12
	torus.rings = 128
	torus.ring_segments = 10
	mesh_instance(torus, rope_mat, parent, Vector3(0, 0.09, 0), Vector3.ZERO, "BoundaryRope", false)

	var ad_colors := [Color(0.05, 0.3, 0.7), Color(0.8, 0.1, 0.15), Color(0.95, 0.6, 0.1), Color(0.1, 0.55, 0.3), Color(0.5, 0.1, 0.6)]
	var ad_texts := ["MAHADEV", "CRICKET 3D", "T20 BLAST", "PLAY HARD", "STADIUM", "GOLD CUP"]
	for i in 20:
		var ang := TAU * i / 20.0
		var pos := Vector3(sin(ang) * (BOUNDARY_R + 3.4), 0.55, cos(ang) * (BOUNDARY_R + 3.4))
		var board := mesh_instance(BoxMesh.new(), _standard(ad_colors[i % ad_colors.size()], 0.55, 0.1), parent, pos, Vector3(0, rad_to_deg(ang), 0), "AdBoard", false)
		board.mesh.size = Vector3(11.0, 1.0, 0.25)
		board.rotation = Vector3(0, ang, 0)
		# the text faces the middle of the ground, so it is not seen mirrored
		label3d(ad_texts[i % ad_texts.size()] + "   " + ad_texts[(i + 3) % ad_texts.size()], 48, Color(1, 1, 1), board, Vector3(0, 0, -0.22), Vector3(0, 180, 0), 0.012)

	# ---------- stands ----------
	var stand_root := Node3D.new()
	stand_root.name = "Stands"
	parent.add_child(stand_root)
	var tiers := 14
	var seats := 0
	var seat_cap: int = mini(capacity, 4200)
	var gfx: String = cfg.get("graphics", "High")
	if gfx == "Low":
		seat_cap = mini(seat_cap, 700)
	elif gfx == "Medium":
		seat_cap = mini(seat_cap, 5200)
	var tier_boxes: Array[MultiMeshInstance3D] = []
	var body_mm := _person_multimesh(stand_root, false)
	var head_mm := _person_multimesh(stand_root, true)
	var crowd_bodies: MultiMesh = body_mm.multimesh
	var crowd_heads: MultiMesh = head_mm.multimesh
	var crowd_transforms: Array[Transform3D] = []
	var crowd_colors: Array[Color] = []

	for tier in tiers:
		var radius := BOUNDARY_R + 12.0 + tier * 1.35
		var y := 0.4 + tier * 0.62
		var segs := 64
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var bm := BoxMesh.new()
		bm.size = Vector3(TAU * radius / segs * 1.04, 0.62, 1.4)
		mm.mesh = bm
		mm.instance_count = segs
		mmi.multimesh = mm
		var stand_mat := _standard(Color(1, 1, 1), 0.85)
		stand_mat.vertex_color_use_as_albedo = true
		mmi.material_override = stand_mat
		stand_root.add_child(mmi)
		tier_boxes.append(mmi)
		for s in segs:
			var a := TAU * s / segs
			var t := Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * radius, y, cos(a) * radius))
			mm.set_instance_transform(s, t)
			# each tier is a little lighter, so the stand shows its steps
			var shade := float(tier) / float(maxi(tiers - 1, 1))
			mm.set_instance_color(s, Color(0.17, 0.18, 0.21).lerp(Color(0.35, 0.35, 0.37), shade))
			# four rows of spectators per tier, with the rows broken up so the
			# crowd reads as people rather than rings of seats
			if crowd_on and seats < seat_cap:
				for row in 4:
					var r2 := radius - 0.75 + row * 0.36 + rng.randf_range(-0.12, 0.12)
					for k in 6:
						if seats >= seat_cap:
							break
						if rng.randf() < 0.07:
							continue
						var a2 := a + (k - 2.5) * 0.0085 + rng.randf_range(-0.004, 0.004)
						var cp := Vector3(sin(a2) * r2, y + 0.55 + rng.randf_range(-0.05, 0.08), cos(a2) * r2)
						var face := atan2(-cp.x, -cp.z)
						crowd_transforms.append(Transform3D(Basis(Vector3.UP, face), cp))
						crowd_colors.append(_shirt_color(seats))
						seats += 1

	var total := crowd_transforms.size()
	crowd_bodies.instance_count = total
	crowd_heads.instance_count = total
	for i in total:
		var tr := crowd_transforms[i]
		crowd_bodies.set_instance_transform(i, tr)
		crowd_bodies.set_instance_color(i, crowd_colors[i])
		crowd_heads.set_instance_transform(i, tr.translated(Vector3(0, 0.62, 0)))
		crowd_heads.set_instance_color(i, Color(0.78, 0.62, 0.5).lerp(crowd_colors[i], 0.15))
	out["crowd_visible"] = crowd_on
	out["seats"] = seats

	# low concrete wall around the field, in front of the stands
	var wall := CylinderMesh.new()
	wall.top_radius = BOUNDARY_R + 10.5
	wall.bottom_radius = BOUNDARY_R + 10.5
	wall.height = 3.2
	wall.radial_segments = 96
	wall.cap_top = false
	wall.cap_bottom = false
	var perimeter_mat := _standard(Color(0.62, 0.62, 0.64), 0.85)
	var wall_mi := mesh_instance(wall, perimeter_mat, stand_root, Vector3(0, 1.6, 0), Vector3.ZERO, "PerimeterWall")
	wall_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# slim canopy ring over the top row of seats
	var canopy := CylinderMesh.new()
	canopy.top_radius = BOUNDARY_R + 12.0 + tiers * 1.35 + 3.0
	canopy.bottom_radius = BOUNDARY_R + 12.0 + tiers * 1.35 + 3.0
	canopy.height = 0.4
	canopy.radial_segments = 96
	canopy.cap_top = false
	canopy.cap_bottom = false
	mesh_instance(canopy, _standard(Color(0.1, 0.12, 0.16), 0.6), stand_root, Vector3(0, 0.4 + tiers * 0.62 + 2.2, 0), Vector3.ZERO, "Canopy", false)

	# ---------- pavilion ----------
	var pav := Node3D.new()
	pav.name = "Pavilion"
	pav.position = Vector3(0, 0, -(BOUNDARY_R + 30.0))
	parent.add_child(pav)
	var wall_mat := _standard(Color(0.82, 0.8, 0.76), 0.7)
	var glass := _glass_mat()
	var main := mesh_instance(BoxMesh.new(), wall_mat, pav, Vector3(0, 9.0, 0), Vector3.ZERO, "PavilionBlock")
	main.mesh.size = Vector3(64.0, 18.0, 22.0)
	var upper := mesh_instance(BoxMesh.new(), _standard(Color(0.2, 0.24, 0.32), 0.3, 0.2), pav, Vector3(0, 19.5, 0), Vector3.ZERO, "PavilionRoof")
	upper.mesh.size = Vector3(70.0, 1.6, 26.0)
	for f in 8:
		for row in 3:
			var win := mesh_instance(BoxMesh.new(), glass, pav, Vector3(-28.0 + f * 8.0, 4.0 + row * 5.0, 11.2), Vector3.ZERO, "Window", false)
			win.mesh.size = Vector3(5.0, 2.6, 0.3)
	# balcony and dressing room
	var balcony := mesh_instance(BoxMesh.new(), _standard(Color(0.9, 0.9, 0.88), 0.6), pav, Vector3(0, 12.5, 12.4), Vector3.ZERO, "Balcony")
	balcony.mesh.size = Vector3(30.0, 0.4, 4.0)
	for i in 10:
		var rail := mesh_instance(CylinderMesh.new(), _standard(Color(0.75, 0.77, 0.8), 0.3, 0.6), pav, Vector3(-13.5 + i * 3.0, 13.3, 14.2), Vector3.ZERO, "Rail", false)
		rail.mesh.top_radius = 0.05
		rail.mesh.bottom_radius = 0.05
		rail.mesh.height = 1.2
	# team names on the pavilion
	var ptext := label3d("MAHADEV  NATIONAL  STADIUM", 140, Color(0.95, 0.85, 0.45), pav, Vector3(0, 17.0, 11.4), Vector3.ZERO, 0.022)
	ptext.outline_size = 0
	out["pavilion_text"] = ptext

	# ---------- floodlights ----------
	var lamps: Array[Node3D] = []
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var base := Vector3(sin(a) * (BOUNDARY_R + 42.0), 0, cos(a) * (BOUNDARY_R + 42.0))
		var tower := Node3D.new()
		tower.name = "Floodlight"
		parent.add_child(tower)
		tower.position = base
		var pole := mesh_instance(CylinderMesh.new(), _standard(Color(0.55, 0.57, 0.6), 0.45, 0.7), tower, Vector3(0, 21.0, 0), Vector3.ZERO, "Pole", false)
		pole.mesh.top_radius = 0.35
		pole.mesh.bottom_radius = 0.55
		pole.mesh.height = 42.0
		var rig := Node3D.new()
		tower.add_child(rig)
		rig.global_position = base + Vector3(0, 42.0, 0)
		rig.look_at(Vector3(0, 1.0, 0), Vector3.UP)
		var lamp_mat := _emissive(Color(1, 1, 0.96), 4.0 if night else 0.7)
		for c in 4:
			for r in 2:
				var panel := mesh_instance(BoxMesh.new(), lamp_mat, rig, Vector3((c - 1.5) * 1.6, (r - 0.5) * 1.4, 0), Vector3.ZERO, "Lamp", false)
				panel.mesh.size = Vector3(1.4, 1.2, 0.3)
		var spot := SpotLight3D.new()
		spot.light_energy = 0.0 if not night else 9.0
		spot.light_color = Color(0.98, 0.98, 1.0)
		spot.spot_range = 160.0
		spot.spot_angle = 38.0
		spot.shadow_enabled = false
		rig.add_child(spot)
		lamps.append(spot)
	out["floodlights"] = lamps
	out["night"] = night

	# ---------- big screens ----------
	# real grounds have two screens, set square of the pitch. Both faces are lit
	# panels, so whichever end the camera is at the screen never reads as a black
	# slab across the view.
	var scr_text: Label3D = null
	var scr_score: Label3D = null
	var screen_angles := [45.0, 225.0]
	for si in screen_angles.size():
		var ang_deg := float(screen_angles[si])
		var a := deg_to_rad(ang_deg)
		var root := Node3D.new()
		root.name = "BigScreen%d" % si
		root.position = Vector3(sin(a) * (BOUNDARY_R + 34.0), 12.0, cos(a) * (BOUNDARY_R + 34.0))
		root.rotation_degrees = Vector3(0, ang_deg + 180.0, 0)
		parent.add_child(root)
		var frame := mesh_instance(BoxMesh.new(), _standard(Color(0.30, 0.32, 0.36), 0.5, 0.3), root, Vector3.ZERO, Vector3.ZERO, "ScreenFrame")
		frame.mesh.size = Vector3(24.0, 12.0, 0.7)
		for side in [1.0, -1.0]:
			var panel := mesh_instance(BoxMesh.new(), _emissive(Color(0.16, 0.34, 0.62), 1.3), root, Vector3(0, 0, 0.40 * side), Vector3.ZERO, "ScreenPanel", false)
			panel.mesh.size = Vector3(22.6, 10.6, 0.1)
		if si == 0:
			var t1 := label3d("MAHADEV CRICKET 3D", 120, Color(0.95, 0.95, 0.98), root, Vector3(0, 2.2, 0.48), Vector3.ZERO, 0.02)
			t1.name = "ScreenText"
			var t2 := label3d("0 / 0", 220, Color(1.0, 0.86, 0.35), root, Vector3(0, -1.6, 0.48), Vector3.ZERO, 0.02)
			t2.name = "ScreenScore"
			scr_text = t1
			scr_score = t2
		for i in 4:
			var leg := mesh_instance(CylinderMesh.new(), _standard(Color(0.4, 0.42, 0.45), 0.4, 0.6), root, Vector3((i - 1.5) * 7.0, -8.0, 0), Vector3.ZERO, "ScreenLeg", false)
			leg.mesh.top_radius = 0.3
			leg.mesh.bottom_radius = 0.4
			leg.mesh.height = 5.5
	out["screen_text"] = scr_text
	out["screen_score"] = scr_score

	# ---------- weather ----------
	if weather == "Drizzle":
		var rain := CPUParticles3D.new()
		rain.name = "Rain"
		rain.amount = 2600
		rain.lifetime = 1.4
		rain.preprocess = 1.0
		rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain.emission_box_extents = Vector3(60, 1, 60)
		rain.direction = Vector3(0.1, -1, 0)
		rain.gravity = Vector3(0, -12, 0)
		rain.initial_velocity_min = 12.0
		rain.initial_velocity_max = 18.0
		rain.position = Vector3(0, 24, 0)
		var drop := BoxMesh.new()
		drop.size = Vector3(0.02, 0.5, 0.02)
		rain.mesh = drop
		rain.material_override = _standard(Color(0.75, 0.82, 0.9), 0.2, 0.0)
		parent.add_child(rain)
		out["rain"] = rain

	# ---------- sightscreen ----------
	# sightscreen: a dark blue panel in a pale frame on short legs, straight
	# behind the bowler's arm at both ends
	for zs in [PITCH_HALF + 26.0, -(PITCH_HALF + 26.0)]:
		var sight_root := Node3D.new()
		sight_root.name = "Sightscreen"
		sight_root.position = Vector3(0, 0, zs)
		sight_root.rotation_degrees = Vector3(0, 180.0 if zs > 0.0 else 0.0, 0)
		parent.add_child(sight_root)
		var sframe := mesh_instance(BoxMesh.new(), _standard(Color(0.10, 0.12, 0.18), 0.8), sight_root, Vector3(0, 2.9, 0.0), Vector3.ZERO, "SightFrame")
		sframe.mesh.size = Vector3(12.4, 6.0, 0.45)
		# a dark sighting panel on both faces, so neither end shows a pale slab
		for side in [1.0, -1.0]:
			var sface := mesh_instance(BoxMesh.new(), _standard(Color(0.09, 0.14, 0.26), 0.9), sight_root, Vector3(0, 2.9, 0.30 * side), Vector3.ZERO, "SightFace", false)
			sface.mesh.size = Vector3(11.6, 5.2, 0.10)
		for lx in [-4.6, 4.6]:
			var leg := mesh_instance(CylinderMesh.new(), _standard(Color(0.6, 0.62, 0.66), 0.5), sight_root, Vector3(lx, 0.6, 0.0), Vector3.ZERO, "SightLeg", false)
			leg.mesh.top_radius = 0.22
			leg.mesh.bottom_radius = 0.26
			leg.mesh.height = 1.4
	return out


static func _person_multimesh(parent: Node3D, heads: bool) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	if heads:
		var s := SphereMesh.new()
		s.radius = 0.115
		s.height = 0.23
		s.radial_segments = 8
		s.rings = 4
		mm.mesh = s
	else:
		var c := CylinderMesh.new()
		c.top_radius = 0.17
		c.bottom_radius = 0.2
		c.height = 0.74
		c.radial_segments = 8
		c.rings = 2
		mm.mesh = c
	mmi.multimesh = mm
	mmi.material_override = shader_material(CROWD_SHADER)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 320.0
	parent.add_child(mmi)
	return mmi


static func _shirt_color(seed_value: int) -> Color:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value * 7919 + 13
	var palette := [
		Color(0.9, 0.9, 0.92), Color(0.15, 0.3, 0.65), Color(0.75, 0.15, 0.15), Color(0.15, 0.5, 0.25),
		Color(0.95, 0.7, 0.2), Color(0.4, 0.15, 0.45), Color(0.1, 0.1, 0.12), Color(0.85, 0.5, 0.2),
	]
	return palette[r.randi() % palette.size()].lightened(r.randf_range(-0.08, 0.08))


static func _standard(color: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


static func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if energy > 2.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return m


static func _glass_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.4, 0.55, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.6
	m.roughness = 0.12
	return m
