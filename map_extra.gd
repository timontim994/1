extends RefCounted
# Двухэтажное здание, разбитая машина, ящики

const M = preload("res://mesh.gd")

static func build(g):
	_building(g)
	_car(g, Vector3(10.0, 0, -1.0), 0.45)
	for c in [[-10, 2], [-9.1, 2.1], [-9.6, 2.05, 0.9], [7.5, 11], [7.6, 10.1], [-13, -11], [-12, -11.2], [-12.5, -11.1, 0.9],
			[13, 2], [3.5, -13], [-3, 8], [-2.1, 8.2], [6.5, 4.5], [-15, 12], [2.8, -2.6], [2.8, -2.6, 0.9], [-0.5, -3.1], [3.2, -2.8, 3.0]]:
		_crate(g, Vector3(c[0], c[2] if c.size() > 2 else 0.0, c[1]))

static func _crate(g, pos: Vector3):
	var wood := M.textured("crate", [Color(0.32, 0.22, 0.11), Color(0.42, 0.3, 0.15), Color(0.5, 0.37, 0.2)], 0.04, Vector3(2, 12, 2))
	var dark := M.mat(Color(0.2, 0.13, 0.07))
	var box: Node3D = g.box(pos + Vector3(0, 0.45, 0), Vector3(0.88, 0.9, 0.88), wood)
	box.rotation.y = randf_range(-0.2, 0.2)
	for a in [-0.42, 0.42]:
		for b in [-0.42, 0.42]:
			M.add(box, M.block(0.09, 0.91, 0.09), dark, Vector3(a, 0, b))
			M.add(box, M.block(0.91, 0.09, 0.09), dark, Vector3(0, a, b))
			M.add(box, M.block(0.09, 0.09, 0.91), dark, Vector3(a, b, 0))

# стена с проёмами: along_x - вдоль X, at - позиция по другой оси, holes = [центр, ширина, низ, верх]
static func _wall(g, along_x: bool, at: float, a: float, b: float, y: float, h: float, holes: Array):
	var piece := func(p0: float, p1: float, y0: float, y1: float):
		if p1 - p0 < 0.01 or y1 - y0 < 0.01:
			return
		var mid := (p0 + p1) / 2
		var pos := Vector3(mid, y + (y0 + y1) / 2, at) if along_x else Vector3(at, y + (y0 + y1) / 2, mid)
		var size := Vector3(p1 - p0, y1 - y0, 0.3) if along_x else Vector3(0.3, y1 - y0, p1 - p0)
		g.box(pos, size, g.brick_mat)
	var cur := a
	for o in holes:
		var left: float = o[0] - o[1] / 2.0
		var right: float = o[0] + o[1] / 2.0
		piece.call(cur, left, 0.0, h)
		piece.call(left, right, 0.0, o[2])
		piece.call(left, right, o[3], h)
		cur = right
	piece.call(cur, b, 0.0, h)

static func _building(g):
	var concrete: StandardMaterial3D = g.mat(Color(0.36, 0.35, 0.33))
	g.box(Vector3(0, 0.015, -0.5), Vector3(9.0, 0.01, 7.0), concrete, false)
	# первый этаж
	_wall(g, true, 3.0, -4.65, 4.65, 0, 2.8, [[-1.6, 1.2, 1.0, 2.1], [1.0, 1.7, 0.0, 2.3]])
	_wall(g, true, -4.0, -4.65, 4.65, 0, 2.8, [[-1.8, 1.2, 1.0, 2.1], [1.5, 1.6, 0.0, 2.3]])
	_wall(g, false, -4.5, -3.85, 2.85, 0, 2.8, [])
	_wall(g, false, 4.5, -3.85, 2.85, 0, 2.8, [[-0.5, 1.6, 0.0, 2.3]])
	# перекрытие с проёмом под лестницу
	g.box(Vector3(0.975, 2.9, -0.5), Vector3(7.35, 0.2, 7.3), concrete)
	g.box(Vector3(-3.675, 2.9, -3.325), Vector3(1.95, 0.2, 1.65), concrete)
	g.box(Vector3(-3.675, 2.9, 2.575), Vector3(1.95, 0.2, 1.15), concrete)
	# второй этаж
	for z in [3.0, -4.0]:
		_wall(g, true, z, -4.65, 4.65, 3.0, 2.8, [[-1.8, 1.4, 0.9, 2.1], [1.8, 1.4, 0.9, 2.1]])
	for x in [-4.5, 4.5]:
		_wall(g, false, x, -3.85, 2.85, 3.0, 2.8, [[-0.5, 1.4, 0.9, 2.1]])
	# крыша со снегом
	g.box(Vector3(0, 5.9, -0.5), Vector3(9.5, 0.2, 7.5), concrete)
	g.box(Vector3(0, 6.08, -0.5), Vector3(9.6, 0.16, 7.6), g.snow_mat, false)
	# лестница: ступени для вида, гладкий скат для ходьбы
	var angle := atan2(3.0, 4.5)
	var ramp: Node3D = g.box(Vector3(-3.55, 1.5, -0.25) - Vector3(0, cos(angle), sin(angle)) * 0.1, Vector3(1.4, 0.2, 5.41), concrete)
	ramp.rotation.x = angle
	ramp.mesh = null
	for i in 15:
		var top := 0.2 * (i + 1)
		g.box(Vector3(-3.55, top / 2, 2.0 - 0.3 * i - 0.15), Vector3(1.4, top, 0.3), concrete, false)
	for y in [2.3, 5.3]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, y, -0.5)
		lamp.light_color = Color(1.0, 0.8, 0.55)
		lamp.light_energy = 0.8
		lamp.omni_range = 7.0
		g.add_child(lamp)
	# чтобы снег не падал внутрь
	var stop := GPUParticlesCollisionBox3D.new()
	stop.size = Vector3(9.4, 6.2, 7.4)
	stop.position = Vector3(0, 3.1, -0.5)
	g.add_child(stop)

static func _car(g, pos: Vector3, turn: float):
	var car := Node3D.new()
	car.position = pos
	car.rotation = Vector3(0, turn, 0.04)
	g.add_child(car)
	var rust := M.textured("rust", [Color(0.09, 0.07, 0.06), Color(0.24, 0.1, 0.045), Color(0.17, 0.2, 0.22), Color(0.19, 0.22, 0.24)], 0.035, Vector3(1.3, 1.3, 1.3), 0.6)
	var black := M.mat(Color(0.03, 0.03, 0.03), 0.9)
	var prof := func(a: Array) -> Array:
		var out := []
		for i in range(0, a.size(), 2):
			out.append(Vector2(a[i], a[i + 1]))
		return out
	M.add(car, M.extrude(prof.call([-2.1, 0.42, -1.7, 0.36, -1.5, 0.66, -1.1, 0.66, -0.9, 0.36, 0.9, 0.36, 1.1, 0.66, 1.5, 0.66, 1.7, 0.36, 2.05, 0.45,
		2.1, 0.95, 1.4, 1.02, -0.8, 1.0, -2.0, 0.82]), 1.7, 0.08), rust)
	M.add(car, M.extrude(prof.call([-0.35, 1.5, 0.85, 1.52, 0.95, 1.44, -0.42, 1.42]), 1.5, 0.05), rust) # крыша
	for x in [-0.73, 0.73]:
		for p in [[-0.82, 1.0, -0.38, 1.46], [0.2, 1.0, 0.2, 1.46], [1.38, 1.0, 0.9, 1.48]]:
			M.limb(car, Vector3(x, p[1], p[0]), Vector3(x, p[3], p[2]), 0.035, 0.035, 0.035, rust)
	M.add(car, M.extrude(prof.call([-2.05, 0.84, -0.85, 1.02, -0.95, 1.55, -1.02, 1.54, -0.95, 1.07, -2.0, 0.9]), 1.5, 0.02), rust) # вырванный капот
	for w in [[-0.86, -1.3], [0.86, -1.3], [-0.86, 1.3]]:
		var tire := CylinderMesh.new()
		tire.top_radius = 0.33
		tire.bottom_radius = 0.33
		tire.height = 0.24
		M.add(car, tire, black, Vector3(w[0], 0.33, w[1])).rotation.z = PI / 2
		var hub := tire.duplicate()
		hub.top_radius = 0.17
		hub.bottom_radius = 0.17
		hub.height = 0.26
		M.add(car, hub, rust, Vector3(w[0], 0.33, w[1])).rotation.z = PI / 2
	var loose := CylinderMesh.new() # оторванное колесо
	loose.top_radius = 0.33
	loose.bottom_radius = 0.33
	loose.height = 0.24
	M.add(car, loose, black, Vector3(1.6, 0.25, 1.7)).rotation.z = 0.2
	for part in [[Vector3(0, 0.7, 0), Vector3(1.75, 0.7, 4.2)], [Vector3(0, 1.3, 0.25), Vector3(1.5, 0.5, 1.5)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = part[1]
		cs.shape = shape
		body.position = part[0]
		body.add_child(cs)
		car.add_child(body)
