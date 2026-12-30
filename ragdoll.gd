extends Node3D
# Физика тела: твёрдые тела на суставах

# сегмент: [центр по Y от сустава, радиус, длина, масса]
const SHAPES := {
	hips = [0.0, 0.13, 0.28, 12.0], torso = [0.22, 0.15, 0.48, 24.0], head = [0.15, 0.11, 0.26, 6.0],
	uarm_l = [-0.13, 0.055, 0.3, 3.0], uarm_r = [-0.13, 0.055, 0.3, 3.0], farm_l = [-0.14, 0.045, 0.32, 2.0], farm_r = [-0.14, 0.045, 0.32, 2.0],
	thigh_l = [-0.22, 0.08, 0.44, 8.0], thigh_r = [-0.22, 0.08, 0.44, 8.0], shin_l = [-0.2, 0.065, 0.44, 5.0], shin_r = [-0.2, 0.065, 0.44, 5.0],
}
# [ребёнок, родитель, мах, скручивание]
const JOINTS := [["torso", "hips", 0.45, 0.3], ["head", "torso", 0.55, 0.5], ["uarm_l", "torso", 1.4, 0.6], ["uarm_r", "torso", 1.4, 0.6],
	["farm_l", "uarm_l", 1.1, 0.2], ["farm_r", "uarm_r", 1.1, 0.2], ["thigh_l", "hips", 0.9, 0.2], ["thigh_r", "hips", 0.9, 0.2],
	["shin_l", "thigh_l", 1.0, 0.1], ["shin_r", "thigh_r", 1.0, 0.1]]

var game
var bodies := {}

func _body(node: Node3D, shape: Shape3D, offset: Vector3, mass: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 4
	rb.collision_mask = 9
	rb.mass = mass
	rb.linear_damp = 0.3
	rb.angular_damp = 2.0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = offset
	rb.add_child(cs)
	add_child(rb)
	rb.global_transform = node.global_transform
	node.reparent(rb)
	return rb

func setup(model: Node3D, velocity: Vector3):
	var parts: Dictionary = model.get_meta("parts")
	var frames := {}
	for n in SHAPES:
		var s: Array = SHAPES[n]
		var c := CapsuleShape3D.new()
		c.radius = s[1]
		c.height = s[2]
		frames[n] = parts[n].global_transform
		bodies[n] = _body(parts[n], c, Vector3(0, s[0], 0), s[3])
		bodies[n].linear_velocity = velocity
	for j in JOINTS:
		var joint := ConeTwistJoint3D.new()
		add_child(joint)
		var t: Transform3D = frames[j[0]]
		joint.global_transform = Transform3D(t.basis.orthonormalized() * Basis(Vector3.BACK, -PI / 2), t.origin)
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, j[2])
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, j[3])
		joint.node_a = joint.get_path_to(bodies[j[1]])
		joint.node_b = joint.get_path_to(bodies[j[0]])
	# оружие выпадает из рук
	var box := BoxShape3D.new()
	box.size = Vector3(0.06, 0.14, 0.8)
	var gun := _body(parts.gun, box, Vector3(0, 0, -0.15), 3.5)
	gun.linear_velocity = velocity + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1))
	gun.angular_velocity = Vector3(randfn(0, 3), randfn(0, 3), randfn(0, 3))
	model.queue_free()
	get_tree().create_timer(1.3).timeout.connect(_press_snow)
	get_tree().create_timer(25).timeout.connect(queue_free)

func hit(point: Vector3, impulse: Vector3):
	var best: RigidBody3D = null
	var best_d := INF
	for b in bodies.values():
		var d: float = b.to_global(b.get_child(0).position).distance_to(point) # до центра сегмента
		if d < best_d:
			best_d = d
			best = b
	best.apply_impulse(impulse, (point - best.global_position).limit_length(0.3))

func _press_snow():
	for b in bodies.values():
		game.snow.stamp(b.global_position, 0.2, 0.55)
