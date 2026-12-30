extends RefCounted
# Боец из отдельных сегментов: их же использует регдол

const M = preload("res://mesh.gd")
const Guns = preload("res://guns.gd")

static func _part(root: Node3D, parts: Dictionary, name: String, pos: Vector3, to = null) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	root.add_child(n)
	if to != null: # ось -Y сегмента направлена по кости
		n.quaternion = Quaternion(Vector3.DOWN, (to - pos).normalized())
	parts[name] = n
	return n

static func soldier(weapon: String) -> Node3D:
	var root := Node3D.new()
	var parts := {}
	var camo := M.textured("camo", [Color(0.12, 0.13, 0.08), Color(0.24, 0.27, 0.17), Color(0.36, 0.33, 0.23), Color(0.19, 0.15, 0.1)], 0.045, Vector3(2.2, 2.2, 2.2))
	var gear := M.textured("gear", [Color(0.085, 0.095, 0.065), Color(0.12, 0.13, 0.09)], 0.3, Vector3(9, 9, 9))
	var black := M.mat(Color(0.035, 0.035, 0.035), 0.8)
	var skin := M.mat(Color(0.6, 0.42, 0.33), 0.65)
	var lens := M.mat(Color(0.05, 0.07, 0.08), 0.08, 0.8)

	var hips := _part(root, parts, "hips", Vector3(0, 0.95, 0))
	M.add(hips, M.loft([[-0.1, 0.085, 0.07, 0], [-0.04, 0.155, 0.105, 0.005], [0.04, 0.155, 0.11, 0], [0.11, 0.14, 0.098, 0]]), camo)
	M.add(hips, M.loft([[0.035, 0.162, 0.118, 0], [0.09, 0.158, 0.114, 0]]), black)
	M.add(hips, M.block(0.09, 0.13, 0.06, 0.018), gear, Vector3(-0.17, -0.01, 0.02))
	M.add(hips, M.block(0.06, 0.16, 0.08, 0.016), black, Vector3(0.18, -0.09, 0)) # кобура

	var torso := _part(root, parts, "torso", Vector3(0, 1.05, 0))
	M.add(torso, M.loft([[-0.02, 0.142, 0.1, 0], [0.08, 0.14, 0.1, 0], [0.22, 0.17, 0.125, -0.008], [0.34, 0.195, 0.122, 0], [0.42, 0.19, 0.1, 0.005], [0.47, 0.09, 0.07, 0.005]]), camo)
	M.add(torso, M.loft([[0.08, 0.152, 0.13, -0.006], [0.11, 0.162, 0.142, -0.01], [0.3, 0.182, 0.148, -0.008], [0.39, 0.15, 0.128, 0], [0.43, 0.11, 0.1, 0]]), gear) # бронежилет
	for i in 3:
		M.add(torso, M.block(0.085, 0.13, 0.05, 0.012), gear, Vector3(-0.095 + i * 0.095, 0.15, -0.165))
		M.add(torso, M.block(0.087, 0.025, 0.056, 0.006), black, Vector3(-0.095 + i * 0.095, 0.21, -0.166))
	M.add(torso, M.block(0.13, 0.07, 0.035, 0.01), gear, Vector3(0, 0.31, -0.158))
	M.add(torso, M.block(0.27, 0.32, 0.13, 0.045), gear, Vector3(0, 0.22, 0.18)) # рюкзак
	M.add(torso, M.block(0.05, 0.11, 0.04, 0.008), black, Vector3(-0.13, 0.34, -0.13)) # рация
	M.limb(torso, Vector3(-0.14, 0.39, -0.12), Vector3(-0.14, 0.55, -0.1), 0.004, 0.004, 0.005, black)
	for s in [-1.0, 1.0]:
		M.limb(torso, Vector3(0.05 * s, 0.43, 0), Vector3(0.2 * s, 0.38, 0), 0.075, 0.075, 0.06, camo) # плечи

	var head := _part(root, parts, "head", Vector3(0, 1.52, 0))
	M.add(head, M.loft([[-0.04, 0.052, 0.054, 0.005], [0.05, 0.05, 0.052, 0]]), skin)
	M.add(head, M.loft([[0.04, 0.03, 0.03, -0.045], [0.06, 0.055, 0.065, -0.018], [0.11, 0.076, 0.09, -0.004], [0.16, 0.083, 0.098, 0], [0.21, 0.078, 0.092, 0.004], [0.245, 0.045, 0.055, 0.006]], 20), skin)
	M.add(head, M.loft([[0.03, 0.042, 0.042, -0.046], [0.06, 0.066, 0.078, -0.02], [0.11, 0.086, 0.103, -0.006], [0.138, 0.09, 0.106, -0.003]], 20), black) # балаклава
	M.add(head, M.block(0.135, 0.046, 0.024, 0.014), black, Vector3(0, 0.168, -0.09)) # очки
	M.add(head, M.block(0.118, 0.032, 0.012, 0.006), lens, Vector3(0, 0.169, -0.103))
	for s in [-1.0, 1.0]:
		M.add(head, M.block(0.035, 0.085, 0.065, 0.016), black, Vector3(0.1 * s, 0.13, 0.008)) # наушники
	M.add(head, M.loft([[0.175, 0.112, 0.128, 0.004], [0.19, 0.11, 0.127, 0.004], [0.235, 0.098, 0.113, 0.006], [0.27, 0.066, 0.078, 0.008], [0.285, 0.025, 0.03, 0.01]], 20), camo)
	M.add(head, M.block(0.04, 0.04, 0.025, 0.006), black, Vector3(0, 0.215, -0.125))

	# ноги
	for s in [-1.0, 1.0]:
		var side := "l" if s < 0 else "r"
		var hip := Vector3(0.09 * s, 0.93, 0)
		var knee := Vector3(0.105 * s, 0.5, -0.015)
		var thigh := _part(root, parts, "thigh_" + side, hip, knee)
		var l1 := hip.distance_to(knee)
		M.limb(thigh, Vector3.ZERO, Vector3(0, -l1, 0), 0.092, 0.085, 0.063, camo)
		M.add(thigh, M.block(0.05, 0.14, 0.11, 0.018), camo, Vector3(0.077 * s, -0.24, 0)) # карман
		var shin := _part(root, parts, "shin_" + side, knee)
		M.limb(shin, Vector3.ZERO, Vector3(0, -0.34, 0.01), 0.064, 0.068, 0.052, camo)
		M.add(shin, M.block(0.11, 0.12, 0.05, 0.022), black, Vector3(0, -0.01, -0.062)) # наколенник
		M.add(shin, M.loft([[-0.445, 0.064, 0.08, -0.015], [-0.4, 0.063, 0.072, -0.008], [-0.3, 0.059, 0.062, 0.008]]), black)
		M.add(shin, M.loft([[-0.5, 0.064, 0.14, -0.05], [-0.468, 0.067, 0.142, -0.05], [-0.43, 0.056, 0.11, -0.035], [-0.4, 0.05, 0.065, -0.005]]), black) # ботинок

	# оружие и руки
	var gpos := Vector3(0.085, 1.33, -0.29)
	var gun := _part(root, parts, "gun", gpos)
	gun.add_child(Guns.build(weapon))
	var d: Dictionary = Guns.DATA.filter(func(w): return w.id == weapon)[0]
	Guns.glove(gun, d.grip)
	Guns.glove(gun, d.fore)
	for s in [-1.0, 1.0]:
		var side := "l" if s < 0 else "r"
		var shoulder := Vector3(0.22 * s, 1.43, 0)
		var elbow := Vector3(0.3, 1.19, -0.03) if s > 0 else Vector3(-0.19, 1.19, -0.25)
		var hand: Vector3 = gpos + (d.grip if s > 0 else d.fore) + Vector3(0.015 * s, -0.01, 0.035)
		var up := _part(root, parts, "uarm_" + side, shoulder, elbow)
		var l1 := shoulder.distance_to(elbow)
		M.limb(up, Vector3.ZERO, Vector3(0, -l1, 0), 0.066, 0.059, 0.047, camo)
		var fore := _part(root, parts, "farm_" + side, elbow, hand)
		var l2 := elbow.distance_to(hand)
		M.limb(fore, Vector3.ZERO, Vector3(0, -l2, 0), 0.05, 0.047, 0.033, camo)
	root.set_meta("parts", parts)
	return root

# походка и присед
static func walk(root: Node3D, phase: float, amount: float, crouch := 0.0):
	var parts: Dictionary = root.get_meta("parts")
	if not root.has_meta("base"):
		var base := {}
		for n in parts:
			base[n] = parts[n].position
		root.set_meta("base", base)
	var home: Dictionary = root.get_meta("base")
	var drop := Vector3(0, -0.42 * crouch, 0)
	for n in ["hips", "torso", "head", "gun", "uarm_l", "uarm_r", "farm_l", "farm_r", "thigh_l", "thigh_r"]:
		parts[n].position = home[n] + drop
	for side in ["l", "r"]:
		var p := phase + (PI if side == "r" else 0.0)
		var thigh: Node3D = parts["thigh_" + side]
		var shin: Node3D = parts["shin_" + side]
		thigh.rotation.x = sin(p) * 0.5 * amount + 0.03 + 1.2 * crouch
		shin.position = thigh.position + thigh.basis * Vector3(0, -0.43, 0)
		shin.rotation.x = thigh.rotation.x - maxf(0.0, cos(p)) * 0.85 * amount - 2.2 * crouch
