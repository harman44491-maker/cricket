extends RefCounted
class_name CharacterBuilder
## Builds a detailed human cricket player with a joint hierarchy.
## The mesh is made from shaped primitives (tapered limbs, capsule torso,
## sculpted head, helmet, pads, gloves) and can be animated by the rig.

const M_SKIN := Color(0.78, 0.58, 0.42)
const M_WHITE := Color(0.93, 0.93, 0.9)

static var _mat_cache := {}


static func mat(key: String, color: Color, rough: float = 0.55, metal: float = 0.0, rim: bool = false) -> StandardMaterial3D:
	var id := key + str(color) + str(rough) + str(metal)
	if _mat_cache.has(id):
		return _mat_cache[id]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if rim:
		m.rim_enabled = true
		m.rim = 0.5
		m.rim_tint = 0.6
	_mat_cache[id] = m
	return m


static func mesh_node(mesh: Mesh, material: Material, parent: Node3D, pos: Vector3, rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE, name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scale
	mi.name = name if name != "" else "Mesh"
	parent.add_child(mi)
	return mi


static func pivot(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n


static func sphere(material: Material, parent: Node3D, pos: Vector3, scale: Vector3, name: String = "") -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 24
	m.rings = 12
	return mesh_node(m, material, parent, pos, Vector3.ZERO, scale, name)


static func capsule(material: Material, parent: Node3D, pos: Vector3, radius: float, height: float, name: String = "", rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.05)
	m.radial_segments = 20
	m.rings = 6
	return mesh_node(m, material, parent, pos, rot, Vector3.ONE, name)


static func taper(material: Material, parent: Node3D, top_r: float, bottom_r: float, height: float, name: String = "") -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = 20
	m.rings = 4
	return mesh_node(m, material, parent, Vector3(0, -height * 0.5, 0), Vector3.ZERO, Vector3.ONE, name)


static func box(material: Material, parent: Node3D, pos: Vector3, size: Vector3, name: String = "", rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh_node(m, material, parent, pos, rot, Vector3.ONE, name)


## kind: batsman | bowler | keeper | fielder | umpire | allrounder
## kit: GameData.team_kit() dictionary
static func build(kind: String, kit: Dictionary, skin_color: Color = M_SKIN, scale_factor: float = 1.0, detail: bool = true) -> Node3D:
	var root := Node3D.new()
	root.name = "Player"
	var skin := mat("skin" + str(skin_color), skin_color, 0.62, 0.0, true)
	var shirt := mat("shirt" + str(kit["shirt"]), kit["shirt"], 0.62)
	var trim := mat("trim" + str(kit["trim"]), kit["trim"], 0.5, 0.15)
	var pants := mat("pants" + str(kit["pants"]), kit["pants"], 0.72)
	var white := mat("white", M_WHITE, 0.55)
	var dark := mat("dark", Color(0.06, 0.06, 0.08), 0.45)
	var shoe := mat("shoe", Color(0.9, 0.9, 0.92), 0.4, 0.05)
	var hair := mat("hair", Color(0.05, 0.04, 0.035), 0.8)

	var ump := kind == "umpire"
	if ump:
		shirt = mat("ump_shirt", Color(0.92, 0.94, 0.98), 0.6)
		pants = mat("ump_pants", Color(0.08, 0.08, 0.1), 0.7)
		trim = mat("ump_trim", Color(0.1, 0.1, 0.12), 0.6)

	# ---- joints ----
	var hips := pivot("hips", root, Vector3(0, 0.98, 0))
	var spine := pivot("spine", hips, Vector3(0, 0.1, 0))
	var chest := pivot("chest", spine, Vector3(0, 0.2, 0))
	var neck := pivot("neck", chest, Vector3(0, 0.22, 0))
	var head := pivot("head", neck, Vector3(0, 0.09, 0))

	# ---- torso: pelvis, waist and ribcage blended like a real body ----
	var pelvis := capsule(shirt, hips, Vector3(0, 0.02, 0), 0.155, 0.26, "Pelvis")
	pelvis.scale = Vector3(1.12, 0.9, 0.78)
	taper(shirt, spine, 0.17, 0.15, 0.26, "Waist")
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.185
	torso_mesh.height = 0.5
	torso_mesh.radial_segments = 28
	torso_mesh.rings = 12
	mesh_node(torso_mesh, shirt, chest, Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.02, 0.86, 0.66), "Chest")
	# deltoids: round the shoulders, so the arms do not look pinned on
	sphere(shirt, chest, Vector3(0.17, 0.12, 0), Vector3(0.21, 0.21, 0.19), "DeltoidR")
	sphere(shirt, chest, Vector3(-0.17, 0.12, 0), Vector3(0.21, 0.21, 0.19), "DeltoidL")
	# collar and trim stripes
	var collar := CapsuleMesh.new()
	collar.radius = 0.105
	collar.height = 0.05
	mesh_node(collar, trim, neck, Vector3(0, -0.04, 0), Vector3.ZERO, Vector3(1.0, 1.4, 1.0), "Collar")
	box(trim, chest, Vector3(0.0, 0.0, -0.145), Vector3(0.3, 0.02, 0.01), "ChestTrim")
	if detail:
		box(trim, spine, Vector3(0, -0.06, -0.15), Vector3(0.26, 0.015, 0.01), "WaistTrim")
		# sponsor badge
		box(white, chest, Vector3(0.11, 0.05, -0.152), Vector3(0.07, 0.03, 0.005), "Badge")
		# back number
		box(trim, chest, Vector3(0, 0.03, 0.152), Vector3(0.09, 0.12, 0.005), "BackNo")

	# ---- head ----
	var head_r := 0.105
	var skull := SphereMesh.new()
	skull.radius = head_r
	skull.height = head_r * 2.0
	skull.radial_segments = 32
	skull.rings = 18
	mesh_node(skull, skin, head, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 1.16, 1.02), "Skull")
	# jaw / chin
	sphere(skin, head, Vector3(0, -0.055, -0.028), Vector3(0.145, 0.1, 0.13), "Jaw")
	# nose
	var nose := CylinderMesh.new()
	nose.top_radius = 0.012
	nose.bottom_radius = 0.02
	nose.height = 0.05
	mesh_node(nose, skin, head, Vector3(0, 0.005, -head_r * 1.02), Vector3(78, 0, 0), Vector3.ONE, "Nose")
	# ears
	sphere(skin, head, Vector3(head_r * 0.95, 0.0, 0), Vector3(0.045, 0.07, 0.045), "EarR")
	sphere(skin, head, Vector3(-head_r * 0.95, 0.0, 0), Vector3(0.045, 0.07, 0.045), "EarL")
	if detail:
		# eyes
		for s in [-1.0, 1.0]:
			sphere(white, head, Vector3(head_r * 0.38 * s, 0.022, -head_r * 0.86), Vector3(0.042, 0.04, 0.02), "Eye")
			sphere(dark, head, Vector3(head_r * 0.38 * s, 0.02, -head_r * 0.95), Vector3(0.019, 0.02, 0.012), "Iris")
			box(hair, head, Vector3(head_r * 0.38 * s, 0.06, -head_r * 0.9), Vector3(0.05, 0.012, 0.015), "Brow", Vector3(0, 0, -4.0 * s))
		# mouth
		box(mat("lips", Color(0.55, 0.3, 0.28), 0.6), head, Vector3(0, -0.045, -head_r * 0.93), Vector3(0.045, 0.008, 0.01), "Mouth")
		# hair
		var hair_cap := SphereMesh.new()
		hair_cap.radius = head_r * 1.02
		hair_cap.height = head_r * 1.05
		hair_cap.is_hemisphere = true
		mesh_node(hair_cap, hair, head, Vector3(0, 0.02, 0.012), Vector3(-8, 0, 0), Vector3(1.04, 1.1, 1.06), "Hair")
	# neck
	capsule(skin, neck, Vector3(0, -0.03, 0), 0.055, 0.12, "Neck")

	# ---- arms ----
	var arm_joints := {}
	for s in [-1.0, 1.0]:
		var side := "R" if s > 0 else "L"
		var sh := pivot("shoulder_" + side, chest, Vector3(0.195 * s, 0.12, 0))
		# full sleeve over the upper arm, so the limb reads as one smooth shape
		capsule(shirt, sh, Vector3(0, -0.145, 0), 0.063, 0.3, "UpperArm")
		var el := pivot("elbow_" + side, sh, Vector3(0, -0.3, 0))
		sphere(skin, el, Vector3.ZERO, Vector3(0.092, 0.092, 0.092), "Elbow")
		capsule(skin, el, Vector3(0, -0.135, 0), 0.047, 0.28, "Forearm")
		var wr := pivot("wrist_" + side, el, Vector3(0, -0.27, 0))
		var glove_color := white
		sphere(glove_color, wr, Vector3(0, -0.045, -0.01), Vector3(0.085, 0.1, 0.075), "Glove")
		box(glove_color, wr, Vector3(0, -0.09, -0.05), Vector3(0.075, 0.09, 0.055), "GloveFingers")
		box(trim, wr, Vector3(0, -0.03, 0), Vector3(0.075, 0.02, 0.09), "GloveTrim")
		arm_joints[side] = {"shoulder": sh, "elbow": el, "wrist": wr}

	# ---- legs ----
	for s in [-1.0, 1.0]:
		var side := "R" if s > 0 else "L"
		var hip := pivot("hip_" + side, hips, Vector3(0.095 * s, -0.06, 0))
		capsule(pants, hip, Vector3(0, -0.2, 0), 0.083, 0.4, "Thigh")
		var kn := pivot("knee_" + side, hip, Vector3(0, -0.42, 0))
		sphere(pants, kn, Vector3.ZERO, Vector3(0.105, 0.1, 0.105), "Knee")
		capsule(pants, kn, Vector3(0, -0.19, 0), 0.058, 0.38, "Shin")
		var an := pivot("ankle_" + side, kn, Vector3(0, -0.4, 0))
		box(shoe, an, Vector3(0, -0.03, -0.05), Vector3(0.11, 0.08, 0.26), "Shoe", Vector3(-3, 0, 0))
		sphere(shoe, an, Vector3(0, -0.04, -0.16), Vector3(0.1, 0.07, 0.08), "Toe")
		box(trim, an, Vector3(0, 0.0, 0.01), Vector3(0.112, 0.02, 0.06), "ShoeStripe")

	# ---- kit extras ----
	var hand_r: Node3D = arm_joints["R"]["wrist"]
	var hand_l: Node3D = arm_joints["L"]["wrist"]

	if kind == "batsman" or kind == "keeper":
		# batting pads: front of shins and thighs
		for s in [-1.0, 1.0]:
			var side := "R" if s > 0 else "L"
			var knee: Node3D = hips.get_node("hip_" + side + "/knee_" + side)
			var ankle: Node3D = knee.get_node("ankle_" + side)
			var pad := CapsuleMesh.new()
			pad.radius = 0.075
			pad.height = 0.56
			mesh_node(pad, white, knee, Vector3(0, -0.12, -0.06), Vector3.ZERO, Vector3(1.0, 1.0, 0.62), "Pad")
			box(white, knee, Vector3(0, 0.06, -0.075), Vector3(0.16, 0.18, 0.06), "ThighPad")
			box(trim, knee, Vector3(0, -0.02, -0.135), Vector3(0.13, 0.03, 0.01), "PadStrap")
			box(white, ankle, Vector3(0, 0.02, -0.06), Vector3(0.14, 0.16, 0.06), "AnklePad")

	if kind == "keeper":
		# bigger keeper gloves
		for h in [hand_l, hand_r]:
			sphere(mat("keeper_glove", Color(0.95, 0.48, 0.1), 0.5), h, Vector3(0, -0.09, -0.03), Vector3(0.15, 0.17, 0.1), "KeeperGlove")
		sphere(white, head, Vector3(0, 0.01, -0.02), Vector3(0.26, 0.27, 0.27), "KeeperHelmet")
		box(white, head, Vector3(0, -0.02, -0.29), Vector3(0.12, 0.14, 0.08), "KeeperMask")

	if kind == "batsman" or kind == "fielding" or kind == "bowler":
		# helmet with peak and grill
		var helm := SphereMesh.new()
		helm.radius = 0.14
		helm.height = 0.29
		helm.is_hemisphere = true
		var helm_mat := mat("helmet", kit.get("helmet", kit["shirt"]), 0.32, 0.1)
		mesh_node(helm, helm_mat, head, Vector3(0, 0.03, 0.01), Vector3(0, 0, 0), Vector3(1.05, 0.95, 1.12), "Helmet")
		box(helm_mat, head, Vector3(0, 0.022, -0.15), Vector3(0.2, 0.02, 0.12), "Peak", Vector3(-12, 0, 0))
		if detail:
			for i in 3:
				box(dark, head, Vector3(0, 0.03 - i * 0.032, -0.172), Vector3(0.2, 0.008, 0.012), "GrillBar")
			box(dark, head, Vector3(0.1, -0.015, -0.165), Vector3(0.008, 0.1, 0.012), "GrillSide")
			box(dark, head, Vector3(-0.1, -0.015, -0.165), Vector3(0.008, 0.1, 0.012), "GrillSide")

	if kind == "umpire":
		# white hat and long coat
		var hat_mesh := CylinderMesh.new()
		hat_mesh.top_radius = 0.1
		hat_mesh.bottom_radius = 0.115
		hat_mesh.height = 0.11
		mesh_node(hat_mesh, mat("ump_hat", Color(0.95, 0.95, 0.95), 0.6), head, Vector3(0, 0.11, 0), Vector3.ZERO, Vector3.ONE, "Hat")
		box(mat("ump_hat", Color(0.95, 0.95, 0.95), 0.6), head, Vector3(0, 0.075, -0.09), Vector3(0.19, 0.014, 0.09), "HatPeak")
		box(pants, hips, Vector3(0, -0.12, 0.0), Vector3(0.34, 0.5, 0.24), "Coat")

	# ---- bat ----
	if kind == "batsman" or kind == "keeper":
		var bat := Node3D.new()
		bat.name = "Bat"
		hand_r.add_child(bat)
		bat.position = Vector3(0, -0.06, 0)
		bat.rotation_degrees = Vector3(0, 0, 0)
		var handle_mat := mat("bat_handle", Color(0.22, 0.14, 0.08), 0.75)
		var blade_mat := mat("bat_blade", Color(0.86, 0.75, 0.55), 0.6)
		var handle := CylinderMesh.new()
		handle.top_radius = 0.016
		handle.bottom_radius = 0.018
		handle.height = 0.28
		mesh_node(handle, handle_mat, bat, Vector3(0, 0.06, 0), Vector3.ZERO, Vector3.ONE, "Handle")
		var blade := BoxMesh.new()
		blade.size = Vector3(0.115, 0.56, 0.038)
		mesh_node(blade, blade_mat, bat, Vector3(0, -0.34, 0), Vector3.ZERO, Vector3.ONE, "Blade")
		box(blade_mat, bat, Vector3(0, -0.06, 0), Vector3(0.05, 0.06, 0.04), "Shoulder")
		box(trim, bat, Vector3(0, -0.36, -0.021), Vector3(0.11, 0.16, 0.004), "Sticker")
		root.set_meta("bat", bat)

	# ---- metadata ----
	root.set_meta("hips", hips)
	root.set_meta("chest", chest)
	root.set_meta("head", head)
	root.set_meta("hand_r", hand_r)
	root.set_meta("hand_l", hand_l)
	root.set_meta("joints", arm_joints)
	root.set_meta("kind", kind)
	root.set_meta("height", 1.83 * scale_factor)
	if scale_factor != 1.0:
		root.scale = Vector3.ONE * scale_factor
	return root


## Freeze the static pose used between animations.
static func rest_pose(root: Node3D) -> void:
	for n in root.get_children():
		pass
