extends RefCounted
# Тело игрока от первого лица

const Human = preload("res://human.gd")

static func create(owner: Node3D) -> Node3D:
	var body := Human.soldier("ak")
	var parts: Dictionary = body.get_meta("parts")
	# голову, руки и чужое оружие убираем: руки от первого лица уже есть
	for n in ["head", "gun", "uarm_l", "uarm_r", "farm_l", "farm_r"]:
		parts[n].queue_free()
	# бронежилет перекрыл бы обзор: верх корпуса убираем, остаются пояс и ноги
	for c in parts.torso.get_children():
		c.queue_free()
	owner.add_child(body)
	return body

static func pose(body: Node3D, phase: float, amp: float, crouch: float, lean: float):
	var parts: Dictionary = body.get_meta("parts")
	var drop := 0.4 * crouch
	parts.hips.position.y = 0.95 - drop
	parts.torso.position.y = 1.05 - drop
	parts.torso.rotation = Vector3(-0.25 * crouch, 0, -lean * 0.3)
	for side in ["l", "r"]:
		var p := phase + (PI if side == "r" else 0.0)
		var thigh: Node3D = parts["thigh_" + side]
		var shin: Node3D = parts["shin_" + side]
		thigh.position.y = 0.93 - drop
		thigh.rotation = Vector3(sin(p) * 0.5 * amp + 1.1 * crouch, 0, 0)
		shin.position = thigh.position + thigh.basis * Vector3(0, -0.43, 0)
		shin.rotation = Vector3(thigh.rotation.x - maxf(0.0, cos(p)) * 0.85 * amp - 1.9 * crouch, 0, 0)
