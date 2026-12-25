extends RefCounted
class_name PlayerLook
## Dressing for the players. The model's kit was painted white with blue
## piping. This turns it into a real international kit:
##   * a limited-overs kit in the team's colours, with trim on the piping
##   * whites with the team's coloured trim for red-ball cricket
##   * the umpire's black trousers, light shirt and white hat
## and prints the player's name and number on the shirt. All drawn in code.

const KIT_SHADER := "res://shaders/kit_tint.gdshader"
const SKIN_SHADER := "res://shaders/skin_tint.gdshader"
const SHIRT_MESH := "Kit_ShirtTrousers"
const KIT_TEX_FALLBACK := "res://assets/players/player_cricket_anim_kit_basecolor.png"

## UV rectangles of the blue piping in the kit texture (u0, v0, u1, v1).
const RECT_BLOCK := Rect2(0.786, 0.004, 0.214, 0.246)
const RECT_WAISTBAND := Rect2(0.800, 0.852, 0.200, 0.078)
const RECT_SHIRT_PIPING := [
	Rect2(0.004, 0.200, 0.068, 0.240), Rect2(0.004, 0.440, 0.345, 0.048),
	Rect2(0.348, 0.200, 0.068, 0.240), Rect2(0.200, 0.014, 0.030, 0.050),
	Rect2(0.100, 0.014, 0.040, 0.034), Rect2(0.740, 0.200, 0.068, 0.240),
	Rect2(0.395, 0.200, 0.068, 0.240),
]
## UV rectangles of the trousers (pants colour).
const RECT_PANTS_A := Rect2(0.004, 0.480, 0.484, 0.520)
const RECT_PANTS_B := Rect2(0.492, 0.424, 0.254, 0.576)
## The blue block at the right of the shirt front: a crest in "trim" colour.
const RECT_BADGE := Rect2(0.800, 0.500, 0.200, 0.240)

## Complexions and hair colours, so a XI is not eleven copies of one man.
const SKINS := [
	Color(1.0, 1.0, 1.0), Color(0.90, 0.84, 0.78), Color(1.06, 1.02, 0.98),
	Color(0.80, 0.68, 0.58), Color(0.70, 0.58, 0.49), Color(1.10, 1.07, 1.04),
]
const HAIRS := [
	Color(1.0, 1.0, 1.0), Color(0.72, 0.66, 0.62), Color(1.9, 1.6, 1.35),
	Color(1.3, 1.25, 1.2), Color(0.85, 0.78, 0.72), Color(2.2, 2.1, 2.0),
]

static var _color_tex_cache := {}
static var _label_tex_cache := {}
static var _marks_cache := {}
static var _font: Font = null


static func _id(name: String) -> int:
	var h := 7
	for i in name.length():
		h = (h * 31 + name.unicode_at(i)) % 100003
	return h


## Deterministic look for one player: complexion, hair colour, shirt number.
static func look_for(player: Dictionary) -> Dictionary:
	var name := String(player.get("name", "Player"))
	var h := _id(name)
	var number := int(player.get("number", 0))
	if number <= 0:
		number = 1 + (h / 7) % 98
	var tones: Array = GameData.SKIN_TONES.get(String(player.get("team", "")), [0, 1, 2, 3, 4, 5])
	var tone := int(tones[(h / 3) % tones.size()])
	return {
		"skin": SKINS[tone],
		"hair": HAIRS[(h / 5 + 1) % HAIRS.size()],
		"number": number,
		"build": 0.96 + float((h / 11) % 9) * 0.01,
		"seed": h,
	}


## Flat colours for each region of the kit texture.
static func color_texture(kit: Dictionary) -> ImageTexture:
	var shirt: Color = kit["shirt"]
	var pants: Color = kit["pants"]
	var trim: Color = kit["trim"]
	var sleeve: Color = kit.get("sleeve", shirt)
	var key := "%s|%s|%s|%s" % [shirt, pants, trim, sleeve]
	if _color_tex_cache.has(key):
		return _color_tex_cache[key]
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var uv := Vector2((x + 0.5) / 64.0, (y + 0.5) / 64.0)
			var c := shirt
			if uv.y < 0.23 and uv.x < 0.49:
				c = sleeve
			if RECT_PANTS_A.has_point(uv) or RECT_PANTS_B.has_point(uv):
				c = pants
			if RECT_WAISTBAND.has_point(uv) or RECT_BLOCK.has_point(uv) or RECT_BADGE.has_point(uv):
				c = trim
			for r in RECT_SHIRT_PIPING:
				if (r as Rect2).has_point(uv):
					c = trim
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_color_tex_cache[key] = tex
	return tex


## The kit shader on a mesh instance, replacing its painted material.
static func apply_kit(mi: MeshInstance3D, kit: Dictionary) -> ShaderMaterial:
	if mi == null or mi.mesh == null:
		return null
	var old := mi.get_active_material(0) as StandardMaterial3D
	var m := ShaderMaterial.new()
	m.shader = load(KIT_SHADER)
	# the cloth detail is the imported copy of the painted kit, by file name
	var has_tex := ResourceLoader.exists(KIT_TEX_FALLBACK)
	if old != null and old.albedo_texture != null:
		m.set_shader_parameter("tex", old.albedo_texture)
	elif has_tex:
		m.set_shader_parameter("tex", load(KIT_TEX_FALLBACK))
	else:
		m.set_shader_parameter("tex", color_texture(kit))
	m.set_shader_parameter("color_map", color_texture(kit))
	m.set_shader_parameter("shirt", kit["shirt"])
	m.set_shader_parameter("pants", kit["pants"])
	m.set_shader_parameter("trim", kit["trim"])
	m.set_shader_parameter("map_mode", 0.0 if has_tex else 1.0)
	m.set_shader_parameter("fabric", 0.08)
	m.set_shader_parameter("gradient", float(kit.get("gradient", 0.0)))
	mi.material_override = m
	return m


## Skin or hair: tint the painted texture.
static func apply_tint(mi: MeshInstance3D, tint: Color, rough: float = 0.75) -> ShaderMaterial:
	if mi == null or mi.mesh == null:
		return null
	var old := mi.get_active_material(0) as StandardMaterial3D
	var m := ShaderMaterial.new()
	m.shader = load(SKIN_SHADER)
	var has_tex := old != null and old.albedo_texture != null
	if has_tex:
		m.set_shader_parameter("tex", old.albedo_texture)
	m.set_shader_parameter("use_tex", 1.0 if has_tex else 0.0)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("roughness_value", rough)
	mi.material_override = m
	return m


static func font() -> Font:
	if _font == null:
		_font = ThemeDB.fallback_font
	return _font


## Prints text centred on the baseline into an image, with an outline so it
## reads on any shirt. The text is drawn on a small canvas and read back.
static func draw_text(img: Image, text: String, size: int, cx: float, baseline: float, color: Color, outline: Color, outline_r: int = 2) -> void:
	var f := font()
	var w := img.get_width()
	var h := img.get_height()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var origin := Vector2(roundf(cx - tw * 0.5), roundf(baseline))
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var ci := _TextDraw.new()
	ci.font = f
	ci.text = text
	ci.origin = origin
	ci.size = size
	ci.color = color
	ci.outline = outline
	ci.outline_r = outline_r
	var canvas := _label_canvas(tree, Vector2i(w, h))
	if canvas == null:
		ci.free()
		return
	for c in canvas.get_children():
		c.queue_free()
	canvas.add_child(ci)
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false, 0.0)
	var snap := canvas.get_texture().get_image()
	if snap == null or snap.get_width() != w or snap.get_height() != h:
		return
	snap.convert(Image.FORMAT_RGBA8)
	img.blend_rect(snap, Rect2i(0, 0, w, h), Vector2i.ZERO)


## One hidden canvas for every label, hung off the window (not the root), so it
## can be used while a scene is still being built.
static func _label_canvas(tree: SceneTree, size: Vector2i) -> SubViewport:
	var host := tree.root
	var win := tree.root.get_child(0) if tree.root.get_child_count() > 0 else null
	if win is Window and not (win is SubViewport):
		host = win
	var cv := host.get_node_or_null("LabelCanvas") as SubViewport
	if cv == null:
		cv = SubViewport.new()
		cv.name = "LabelCanvas"
		cv.transparent_bg = true
		cv.disable_3d = true
		cv.render_target_update_mode = SubViewport.UPDATE_ONCE
		host.add_child(cv)
	cv.size = size
	return cv


class _TextDraw extends Node2D:
	var font: Font
	var text: String = ""
	var origin := Vector2.ZERO
	var size: int = 20
	var color := Color.WHITE
	var outline := Color.BLACK
	var outline_r: int = 2

	func _draw() -> void:
		for dy in range(-outline_r, outline_r + 1):
			for dx in range(-outline_r, outline_r + 1):
				if dx == 0 and dy == 0:
					continue
				draw_string(font, origin + Vector2(dx, dy), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline)
		draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func _fit_size(text: String, size: int, max_w: float, min_size: int) -> int:
	var f := font()
	var s := size
	while f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > max_w and s > min_size:
		s -= 2
	return s


## Shirt label: the name over the number, transparent background.
static func back_label(name: String, number: int, color: Color, outline: Color, w: int = 256, h: int = 256) -> ImageTexture:
	var key := "%s|%d|%s|%s|%d|%d" % [name, number, color, outline, w, h]
	if _label_tex_cache.has(key):
		return _label_tex_cache[key]
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var nm := name.to_upper()
	if nm.length() > 13:
		var parts := nm.split(" ", false)
		if parts.size() > 1:
			nm = parts[0].substr(0, 1) + " " + parts[parts.size() - 1]
	var outline_r := 2 if w >= 200 else 1
	if nm != "":
		var s := _fit_size(nm, int(h * 0.2), w * 0.94, 12)
		draw_text(img, nm, s, w * 0.5, h * 0.30, color, outline, outline_r)
	var ns := _fit_size(str(number), int(h * (0.56 if nm != "" else 0.9)), w * 0.9, 12)
	draw_text(img, str(number), ns, w * 0.5, h * (0.92 if nm != "" else 0.82), color, outline, outline_r)
	var tex := ImageTexture.create_from_image(img)
	_label_tex_cache[key] = tex
	return tex


## Where the shirt's back and front are, in the kit mesh's own space.
static func shirt_marks(mi: MeshInstance3D) -> Dictionary:
	if mi == null or mi.mesh == null:
		return {"ok": false}
	var id := mi.mesh.get_instance_id()
	if _marks_cache.has(id):
		return _marks_cache[id]
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var back := {}
	var front := {}
	var chest_n := 0
	var chest_y := 1.40
	var chest_x := 0.0
	for i in verts.size():
		if absf(verts[i].y - chest_y) < 0.04:
			chest_x += verts[i].x
			chest_n += 1
	chest_x /= maxf(chest_n, 1)
	for i in verts.size():
		var v := verts[i]
		if absf(v.x - chest_x) > 0.03:
			continue
		var n := norms[i]
		var dy := absf(v.y - chest_y)
		if n.z < -0.25:
			if back.is_empty() or dy < float(back["dy"]):
				back = {"dy": dy, "pos": v}
		elif n.z > 0.25:
			if front.is_empty() or dy < float(front["dy"]):
				front = {"dy": dy, "pos": v}
	var out := {"ok": false}
	if not back.is_empty() and not front.is_empty():
		var bp: Vector3 = back["pos"]
		var fp: Vector3 = front["pos"]
		bp.x = chest_x
		fp.x = chest_x
		out = {"ok": true, "back_pos": bp, "front_pos": fp, "center_x": chest_x}
	_marks_cache[id] = out
	return out


## Name and number printed on the shirt, as curved plates that share the
## shirt's skinning so they bend with the cloth. Returns the new nodes.
static func add_shirt_print(mi: MeshInstance3D, marks: Dictionary, name: String, number: int, color: Color, outline: Color) -> Array:
	var made: Array = []
	if mi == null or not bool(marks.get("ok", false)):
		return made
	var info := _skin_info(mi)
	if info.is_empty():
		return made
	var bp: Vector3 = marks["back_pos"]
	var plate := _decal_plate(info, bp + Vector3(0.0, 0.015, -0.012), 0.26, 0.25, false, 10, 10)
	made.append(_decal_instance(mi, plate, back_label(name, number, color, outline)))
	var fp: Vector3 = marks["front_pos"]
	var plate2 := _decal_plate(info, fp + Vector3(-0.045, 0.03, 0.012), 0.10, 0.10, true, 4, 4)
	made.append(_decal_instance(mi, plate2, back_label("", number, color, outline, 128, 128)))
	return made


## Vertices and skin weights of the kit mesh.
static func _skin_info(mi: MeshInstance3D) -> Dictionary:
	var arrays := mi.mesh.surface_get_arrays(0)
	var bones = arrays[Mesh.ARRAY_BONES]
	var weights = arrays[Mesh.ARRAY_WEIGHTS]
	if bones == null or weights == null or bones.size() == 0:
		return {}
	var n: int = arrays[Mesh.ARRAY_VERTEX].size()
	if n == 0:
		return {}
	var per: int = int(bones.size() / n)
	if per < 1 or per > 8:
		return {}
	return {"verts": arrays[Mesh.ARRAY_VERTEX], "bones": bones, "weights": weights, "per": per}


## Skin weights of the shirt vertex nearest to a point.
static func _weights_at(info: Dictionary, p: Vector3) -> Array:
	var verts: PackedVector3Array = info["verts"]
	var best := 0
	var best_d := 1e9
	for i in verts.size():
		var d := verts[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	var per: int = info["per"]
	var bones = info["bones"]
	var weights = info["weights"]
	var jb := PackedInt32Array([0, 0, 0, 0])
	var jw := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var total := 0.0
	for k in mini(per, 4):
		jb[k] = int(bones[best * per + k])
		jw[k] = float(weights[best * per + k])
		total += jw[k]
	if total > 0.0:
		for k in 4:
			jw[k] /= total
	else:
		jw[0] = 1.0
	return [jb, jw]


## A gently curved plate on the shirt's surface, already skinned.
static func _decal_plate(info: Dictionary, center: Vector3, w: float, h: float, front: bool, nx: int, ny: int) -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hh := h * 0.5
	var pts: Array = []
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / float(nx)
			var v := float(j) / float(ny)
			var x := lerpf(-hw, hw, u)
			var y := lerpf(hh, -hh, v)
			# the chest and back curve away toward the sides
			var curve := (x * x) * (1.1 if front else 1.5)
			var z := (center.z + curve) if front else (center.z - curve)
			var p := Vector3(center.x + x, center.y + y, z)
			pts.append([p, Vector2(u, v), _weights_at(info, p)])
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			var order := [a, b, c, b, d, c] if front else [a, c, b, b, c, d]
			for k in order:
				var e: Array = pts[k]
				st.set_uv(e[1])
				st.set_bones(e[2][0])
				st.set_weights(e[2][1])
				st.add_vertex(e[0])
	st.generate_normals()
	return {"mesh": st.commit()}


static func _decal_instance(mi: MeshInstance3D, plate: Dictionary, tex: Texture2D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "ShirtPrint"
	node.mesh = plate["mesh"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.roughness = 0.88
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(node)
	node.transform = Transform3D.IDENTITY
	node.skeleton = NodePath("..")
	node.skin = mi.skin
	node.extra_cull_margin = 3.0
	return node


# ---------------------------------------------------------------- dressing

## Dress for one person.
## style: "coloured" (limited overs), "whites" (red-ball cricket), "umpire".
## kind: batsman | bowler | keeper | fielder | umpire. Returns the nodes made.
static func dress(body: Node3D, skel: Skeleton3D, kind: String, team_kit: Dictionary, style: String, player: Dictionary, made_headgear: bool = true) -> Array:
	var made: Array = []
	var meshes := {}
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		meshes[str(mi.name)] = mi
	var look := look_for(player)
	var umpire := kind == "umpire" or style == "umpire"
	var wk := Color(0.95, 0.95, 0.93)
	var k := {
		"shirt": wk, "pants": wk, "trim": team_kit.get("trim", Color(0.9, 0.9, 0.9)),
		"sleeve": wk, "collar": team_kit.get("trim", Color(0.9, 0.9, 0.9)), "gradient": 0.0,
	}
	var print_col: Color = team_kit.get("shirt", Color(0.1, 0.2, 0.6))
	var print_outline := Color(0.96, 0.96, 0.94)
	if style == "coloured" and not umpire:
		k["shirt"] = team_kit.get("shirt", Color(0.1, 0.2, 0.6))
		k["pants"] = team_kit.get("pants", Color(0.1, 0.15, 0.4))
		k["trim"] = team_kit.get("trim", Color(0.95, 0.6, 0.1))
		k["sleeve"] = k["shirt"]
		k["collar"] = k["trim"]
		k["gradient"] = 0.6
		print_col = Color(0.98, 0.98, 0.98)
		print_outline = Color(0.05, 0.06, 0.1)
	if umpire:
		var black := Color(0.035, 0.035, 0.045)
		k = {"shirt": Color(0.93, 0.94, 0.96), "pants": black, "trim": black, "sleeve": Color(0.93, 0.94, 0.96), "collar": black, "gradient": 0.0}
		print_col = Color(0.93, 0.94, 0.96)
		print_outline = Color(0.93, 0.94, 0.96)
	var kit_mi: MeshInstance3D = meshes.get(SHIRT_MESH)
	apply_kit(kit_mi, k)
	var body_mi: MeshInstance3D = meshes.get("Player_Body")
	var hair_mi: MeshInstance3D = meshes.get("Player_Hair")
	var skin: Color = look["skin"]
	if umpire:
		# older umpires: greying hair, a little lighter skin
		skin = Color(1.04, 1.02, 1.0)
		apply_tint(hair_mi, Color(3.2, 3.1, 3.0), 0.6)
	else:
		apply_tint(hair_mi, look["hair"], 0.62)
	apply_tint(body_mi, skin, 0.66)
	_apply_face(body_mi, skin, umpire)
	var is_bat := kind == "batsman"
	for n in ["Helmet", "Pad_Left", "Pad_Right", "Gear_Gloves"]:
		if meshes.has(n):
			(meshes[n] as MeshInstance3D).visible = is_bat
	if meshes.has("Helmet"):
		_paint_gear(meshes["Helmet"], team_kit.get("shirt", Color(0.1, 0.2, 0.6)) if style == "coloured" else Color(0.05, 0.07, 0.2), Color(0.9, 0.9, 0.92))
	for n in ["Pad_Left", "Pad_Right", "Gear_Gloves"]:
		if meshes.has(n):
			_paint_gear(meshes[n], Color(0.95, 0.95, 0.93), team_kit.get("trim", Color(0.9, 0.3, 0.2)) if not umpire else Color(0.2, 0.2, 0.2))
	# name and number
	if kit_mi != null and not umpire:
		var marks := shirt_marks(kit_mi)
		made.append_array(add_shirt_print(kit_mi, marks, String(player.get("name", "")), int(look["number"]), print_col, print_outline))
	if made_headgear and skel != null:
		if umpire:
			var red := bool(player.get("square_leg_umpire", false))
			made.append(add_hat(skel, red))
		elif kind == "keeper":
			made.append(add_keeper_cap(skel, team_kit, style))
		elif kind == "bowler" or kind == "fielder" or kind == "allrounder":
			var cap_col: Color = Color(0.95, 0.95, 0.93) if style != "coloured" else (team_kit.get("shirt", Color(0.1, 0.2, 0.6)) as Color)
			var roll: int = int(look["seed"]) % 10
			if roll < 6:
				made.append(add_cap(skel, cap_col, team_kit.get("trim", Color(0.9, 0.3, 0.2)) if style == "coloured" else team_kit.get("shirt", Color(0.1, 0.2, 0.6)), false))
			elif roll < 8:
				made.append(add_band(skel, team_kit.get("shirt", Color(0.1, 0.2, 0.6)) if style == "coloured" else Color(0.95, 0.95, 0.93)))
	return made


## The eyes, brows and lashes keep their own colours (only tinted skin tone).
static func _apply_face(body_mi: MeshInstance3D, skin: Color, umpire: bool) -> void:
	if body_mi == null or body_mi.mesh == null:
		return
	var mesh := body_mi.mesh
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat == null or not (mat is StandardMaterial3D):
			continue
		var nm := mat.resource_name
		if nm == "Skin":
			continue
		var m := mat.duplicate() as StandardMaterial3D
		if umpire and nm == "Brows":
			m.albedo_color = Color(0.55, 0.55, 0.55)
		body_mi.set_surface_override_material(s, m)


## Paints helmet, pads and gloves: white shell with a coloured edge, like the
## real kit. The gear texture is plain white with blue panels.
static func _paint_gear(mi: MeshInstance3D, main: Color, trim: Color) -> void:
	if mi == null:
		return
	var old := mi.get_active_material(0) as StandardMaterial3D
	var m := StandardMaterial3D.new()
	if old and old.albedo_texture:
		m.albedo_texture = old.albedo_texture
	m.albedo_color = main
	m.roughness = 0.5 if str(mi.name) == "Helmet" else 0.68
	m.metallic = 0.0
	mi.material_override = m
	m.set_meta("trim", trim)


static func _bone_attach(skel: Skeleton3D, bone: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.name = "Wear_" + bone
	skel.add_child(ba)
	ba.bone_name = bone
	return ba


static func _flat(col: Color, rough: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


## Fielder's cap or the baggy cap: a crown and a curved peak, in the team colour.
## The head bone's own frame: y is up, -z is the face.
static func add_cap(skel: Skeleton3D, col: Color, trim: Color, baggy: bool) -> Node3D:
	var ba := _bone_attach(skel, "Head")
	var head_y := 0.172 if not baggy else 0.168
	var crown := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.112 if not baggy else 0.128
	sm.height = (0.17 if not baggy else 0.14)
	sm.is_hemisphere = true
	sm.radial_segments = 20
	sm.rings = 8
	crown.mesh = sm
	crown.material_override = _flat(col, 0.8)
	ba.add_child(crown)
	crown.position = Vector3(0, head_y, 0.012)
	crown.scale = Vector3(1.0, 1.0, 1.1)
	var band := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.111 if not baggy else 0.127
	cm.bottom_radius = 0.113 if not baggy else 0.13
	cm.height = 0.03
	cm.radial_segments = 20
	band.mesh = cm
	band.material_override = _flat(trim, 0.7)
	ba.add_child(band)
	band.position = Vector3(0, head_y + 0.012, 0.012)
	band.scale = Vector3(1.0, 1.0, 1.1)
	var peak := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.17, 0.012, 0.11)
	peak.mesh = pm
	peak.material_override = _flat(col, 0.75)
	ba.add_child(peak)
	peak.position = Vector3(0, head_y + 0.004, -0.128)
	peak.rotation.x = deg_to_rad(-8.0)
	return ba


## Sun hat of the umpire: white wide-brimmed, or the red one under lights.
static func add_hat(skel: Skeleton3D, red: bool) -> Node3D:
	var ba := _bone_attach(skel, "Head")
	var col := Color(0.8, 0.06, 0.06) if red else Color(0.95, 0.95, 0.93)
	var crown := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.095
	cm.bottom_radius = 0.11
	cm.height = 0.1
	cm.radial_segments = 20
	crown.mesh = cm
	crown.material_override = _flat(col, 0.85)
	ba.add_child(crown)
	crown.position = Vector3(0, 0.215, 0.012)
	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.215
	bm.bottom_radius = 0.225
	bm.height = 0.014
	bm.radial_segments = 24
	brim.mesh = bm
	brim.material_override = _flat(col, 0.85)
	ba.add_child(brim)
	brim.position = Vector3(0, 0.172, 0.0)
	brim.scale = Vector3(1.0, 1.0, 1.08)
	var band := MeshInstance3D.new()
	var bd := CylinderMesh.new()
	bd.top_radius = 0.112
	bd.bottom_radius = 0.113
	bd.height = 0.026
	bd.radial_segments = 20
	band.mesh = bd
	band.material_override = _flat(Color(0.1, 0.1, 0.12), 0.7)
	ba.add_child(band)
	band.position = Vector3(0, 0.186, 0.012)
	return ba


## The keeper's helmet: a dark shell and a grille in front of the face.
static func add_keeper_cap(skel: Skeleton3D, team_kit: Dictionary, style: String) -> Node3D:
	var ba := _bone_attach(skel, "Head")
	var col: Color = team_kit.get("shirt", Color(0.05, 0.06, 0.1)) if style == "coloured" else Color(0.05, 0.07, 0.2)
	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.128
	sm.height = 0.22
	sm.is_hemisphere = true
	sm.radial_segments = 22
	sm.rings = 8
	shell.mesh = sm
	shell.material_override = _flat(col, 0.4)
	ba.add_child(shell)
	shell.position = Vector3(0, 0.155, 0.018)
	shell.scale = Vector3(1.0, 1.0, 1.14)
	var edge := MeshInstance3D.new()
	var em := CylinderMesh.new()
	em.top_radius = 0.128
	em.bottom_radius = 0.132
	em.height = 0.045
	em.radial_segments = 22
	edge.mesh = em
	edge.material_override = _flat(col, 0.4)
	ba.add_child(edge)
	edge.position = Vector3(0, 0.148, 0.018)
	edge.scale = Vector3(1.0, 1.0, 1.14)
	var steel := _flat(Color(0.72, 0.74, 0.78), 0.35)
	steel.metallic = 0.9
	for i in 4:
		var bar := MeshInstance3D.new()
		var gm := CylinderMesh.new()
		gm.top_radius = 0.0045
		gm.bottom_radius = 0.0045
		gm.height = 0.17
		gm.radial_segments = 6
		bar.mesh = gm
		bar.material_override = steel
		ba.add_child(bar)
		bar.rotation.z = PI * 0.5
		var yy := 0.085 - i * 0.03
		var zz := -0.155 + i * i * 0.004
		bar.position = Vector3(0, yy, zz)
	for sx in [-1.0, 1.0]:
		var side := MeshInstance3D.new()
		var gm2 := CylinderMesh.new()
		gm2.top_radius = 0.005
		gm2.bottom_radius = 0.005
		gm2.height = 0.13
		gm2.radial_segments = 6
		side.mesh = gm2
		side.material_override = steel
		ba.add_child(side)
		side.position = Vector3(0.083 * sx, 0.04, -0.13)
		side.rotation.x = deg_to_rad(-12.0)
	return ba


## Sweatband round the forehead.
static func add_band(skel: Skeleton3D, col: Color) -> Node3D:
	var ba := _bone_attach(skel, "Head")
	var band := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.082
	tm.outer_radius = 0.098
	tm.rings = 20
	tm.ring_segments = 8
	band.mesh = tm
	band.material_override = _flat(col, 0.9)
	ba.add_child(band)
	band.position = Vector3(0, 0.125, 0.014)
	band.scale = Vector3(1.0, 1.0, 1.12)
	band.rotation.x = deg_to_rad(-6.0)
	return ba
