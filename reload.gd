extends RefCounted
# Анимации перезарядки: поворот оружия, магазин, левая рука

const M = preload("res://mesh.gd")
# где магазин и где затвор у каждого оружия
const MAG := {ak = Vector3(0, -0.14, -0.1), svd = Vector3(0, -0.09, -0.07), m4 = Vector3(0, -0.13, -0.08), glock = Vector3(0, -0.11, 0.05)}
const BOLT := {ak = Vector3(0.03, 0.035, -0.05), svd = Vector3(0.03, 0.035, -0.05), m4 = Vector3(0, 0.05, 0.15), glock = Vector3(0, 0.035, 0.04)}

static func _track(t: float, keys: Array) -> Vector3:
	for i in range(1, keys.size()):
		if t <= keys[i][0]:
			var k := smoothstep(keys[i - 1][0], keys[i][0], t)
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], k)
	return keys[-1][1]

static func update(p, d: Dictionary):
	var mag: Node3D = p.gun.get_node("mag")
	var shell: Node3D = p.hand.get_node("shell")
	if p.reload_t <= 0:
		p.hand.position = Vector3.ZERO
		mag.position = Vector3.ZERO
		mag.visible = true
		shell.visible = false
		p.dropped = false
		return
	var t: float = 1.0 - p.reload_t / d.reload
	var o := Vector3.ZERO
	if d.id == "shotgun":
		# патроны по одному, потом передёрнуть цевьё
		var port: Vector3 = Vector3(0, -0.06, -0.06) - d.fore
		if t < 0.8:
			var n: int = maxi(1, d.mag - p.ammo[p.slot])
			var f := fmod(t / 0.8 * n, 1.0)
			p.hand.position = _track(f, [[0.0, Vector3(-0.08, -0.3, 0.2)], [0.55, port + Vector3(0, -0.05, 0)], [0.75, port + Vector3(0, 0, -0.05)], [1.0, Vector3(-0.08, -0.3, 0.2)]])
			shell.visible = f < 0.72
		else:
			p.hand.position = _track(t, [[0.8, port], [0.86, Vector3.ZERO], [0.92, Vector3(0, 0, 0.11)], [1.0, Vector3.ZERO]])
			shell.visible = false
		o = _track(t, [[0.0, Vector3.ZERO], [0.1, Vector3(0.3, 0.4, -0.9)], [0.8, Vector3(0.3, 0.4, -0.9)], [0.92, Vector3(0.12, 0, 0)], [1.0, Vector3.ZERO]])
	else:
		var to_mag: Vector3 = MAG[d.id] - d.fore
		var to_bolt: Vector3 = BOLT[d.id] - d.fore
		var away := Vector3(-0.12, -0.45, 0.15)
		p.hand.position = _track(t, [[0.0, Vector3.ZERO], [0.14, to_mag], [0.28, to_mag + Vector3(0, -0.14, 0)], [0.42, to_mag + away], [0.58, to_mag + Vector3(0, -0.14, 0)],
			[0.67, to_mag], [0.77, to_bolt], [0.85, to_bolt + Vector3(0, 0, 0.09)], [1.0, Vector3.ZERO]])
		mag.position = _track(t, [[0.14, Vector3.ZERO], [0.28, Vector3(0, -0.14, 0)], [0.42, away], [0.58, Vector3(0, -0.14, 0)], [0.67, Vector3.ZERO]])
		# старый магазин падает в снег
		if t > 0.3 and not p.dropped:
			p.dropped = true
			_drop(p, mag)
		mag.visible = t < 0.3 or t > 0.45
		o = _track(t, [[0.0, Vector3.ZERO], [0.14, Vector3(0.35, 0.45, -0.85)], [0.64, Vector3(0.3, 0.45, -0.85)], [0.67, Vector3(0.45, 0.45, -0.8)],
			[0.77, Vector3(0.1, 0.2, 0.55)], [0.85, Vector3(0.2, 0.2, 0.65)], [1.0, Vector3.ZERO]])
	p.gun.rotation += o

static func _drop(p, mag: Node3D):
	var rb := RigidBody3D.new()
	rb.collision_layer = 4
	rb.collision_mask = 9
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.04, 0.12, 0.07)
	cs.shape = box
	cs.position = MAG[gun_id(p)]
	rb.add_child(cs)
	var copy: Node3D = mag.duplicate()
	copy.position = Vector3.ZERO
	rb.add_child(copy)
	p.game.add_child(rb)
	rb.global_transform = mag.global_transform
	rb.angular_velocity = Vector3(randfn(0, 3), randfn(0, 3), randfn(0, 3))
	p.game.get_tree().create_timer(12).timeout.connect(rb.queue_free)

static func gun_id(p) -> String:
	return preload("res://guns.gd").DATA[p.slot].id
