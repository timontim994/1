extends RefCounted
# Разбитые машины, минивэны и автобусы: укрытия и забор карты

const M = preload("res://mesh.gd")

const PAINT := [Color(0.35, 0.06, 0.04), Color(0.08, 0.14, 0.3), Color(0.55, 0.56, 0.54), Color(0.07, 0.07, 0.08),
	Color(0.5, 0.36, 0.05), Color(0.1, 0.22, 0.16), Color(0.24, 0.13, 0.07)]

static func _prof(a: Array) -> Array:
	var out := []
	for i in range(0, a.size(), 2):
		out.append(Vector2(a[i], a[i + 1]))
	return out

static func _solid(car: Node3D, pos: Vector3, size: Vector3):
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.position = pos
	body.add_child(cs)
	car.add_child(body)

static func _wheel(car: Node3D, pos: Vector3, r: float):
	var tire := CylinderMesh.new()
	tire.top_radius = r
	tire.bottom_radius = r
	tire.height = 0.26
	M.add(car, tire, M.mat(Color(0.03, 0.03, 0.03), 0.9), pos).rotation.z = PI / 2
	var hub := CylinderMesh.new()
	hub.top_radius = r * 0.5
	hub.bottom_radius = r * 0.5
	hub.height = 0.28
	M.add(car, hub, M.mat(Color(0.2, 0.18, 0.16), 0.5, 0.7), pos).rotation.z = PI / 2

# kind: "sedan", "van", "bus"
static func build(g, kind: String, pos: Vector3, turn: float) -> Node3D:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = turn
	g.add_child(car)
	var paint := M.mat(PAINT[randi() % PAINT.size()], 0.45, 0.35)
	var burnt := randf() < 0.4 # сгоревшая и ржавая
	if burnt:
		paint = M.textured("rust", [Color(0.09, 0.07, 0.06), Color(0.24, 0.1, 0.045), Color(0.17, 0.2, 0.22), Color(0.19, 0.22, 0.24)], 0.035, Vector3(1.3, 1.3, 1.3), 0.6)
	var glass := M.mat(Color(0.03, 0.05, 0.06), 0.1, 0.6)
	var black := M.mat(Color(0.03, 0.03, 0.03), 0.9)
	var snow: Material = g.snow_mat
	if kind == "sedan":
		M.add(car, M.extrude(_prof([-2.2, 0.42, -1.75, 0.36, -1.55, 0.68, -1.1, 0.68, -0.9, 0.36, 0.9, 0.36, 1.1, 0.68, 1.55, 0.68, 1.75, 0.36, 2.15, 0.45,
			2.2, 0.98, 1.5, 1.05, -0.9, 1.02, -2.1, 0.86]), 1.8, 0.08), paint)
		M.add(car, M.extrude(_prof([-0.95, 1.0, -0.4, 1.46, 0.85, 1.48, 1.45, 1.02]), 1.6, 0.04), glass)
		M.add(car, M.extrude(_prof([-0.45, 1.44, 0.9, 1.45, 0.82, 1.54, -0.37, 1.53]), 1.66, 0.03), paint)
		for x in [-0.8, 0.8]:
			M.limb(car, Vector3(x, 1.0, 0.25), Vector3(x, 1.48, 0.25), 0.04, 0.04, 0.04, paint)
		M.add(car, M.block(1.45, 0.07, 1.2, 0.03), snow, Vector3(0, 1.57, 0.22))
		if randf() < 0.5: # сорванный капот торчком
			M.add(car, M.block(1.6, 0.04, 1.0, 0.015), paint, Vector3(0, 1.42, -1.15)).rotation.x = randf_range(0.8, 1.2)
			M.add(car, M.block(1.4, 0.03, 0.85, 0.01), black, Vector3(0, 0.99, -1.55))
		else:
			M.add(car, M.block(1.5, 0.05, 0.8, 0.02), snow, Vector3(0, 1.0, -1.5))
		if randf() < 0.45: # распахнутая дверь
			var door := M.add(car, M.block(0.05, 0.62, 0.95, 0.015), paint, Vector3(1.22, 0.72, -0.6))
			door.rotation.y = 0.75
		for w in [[-0.9, -1.33], [0.9, -1.33], [-0.9, 1.33], [0.9, 1.33]]:
			if randf() > 0.22:
				_wheel(car, Vector3(w[0], 0.34, w[1]), 0.34)
		_solid(car, Vector3(0, 0.53, 0), Vector3(1.85, 1.06, 4.4))
		_solid(car, Vector3(0, 1.3, 0.25), Vector3(1.6, 0.48, 1.9))
	elif kind == "van":
		M.add(car, M.extrude(_prof([-2.4, 0.45, -1.9, 0.38, -1.7, 0.72, -1.25, 0.72, -1.05, 0.38, 1.2, 0.38, 1.4, 0.72, 1.85, 0.72, 2.05, 0.38, 2.4, 0.45,
			2.4, 1.85, 2.2, 1.98, -0.9, 1.98, -1.75, 1.25, -2.35, 1.08]), 1.9, 0.1), paint)
		for x in [-0.956, 0.956]:
			for z in [-0.6, 0.45, 1.5]:
				M.add(car, M.block(0.02, 0.5, 0.92, 0.006), glass, Vector3(x, 1.52, z))
			M.add(car, M.block(0.025, 0.06, 4.3, 0.008), black, Vector3(x, 0.9, 0.1))
		M.add(car, M.block(1.6, 0.9, 0.04, 0.01), glass, Vector3(0, 1.6, -1.36)).rotation.x = 0.88
		M.add(car, M.block(1.6, 0.5, 0.03, 0.01), glass, Vector3(0, 1.55, 2.41))
		M.add(car, M.block(1.75, 0.09, 2.9, 0.04), snow, Vector3(0, 2.01, 0.65))
		for w in [[-0.95, -1.48], [0.95, -1.48], [-0.95, 1.63], [0.95, 1.63]]:
			_wheel(car, Vector3(w[0], 0.36, w[1]), 0.36)
		_solid(car, Vector3(0, 0.99, 0.1), Vector3(1.95, 1.98, 4.6))
	else:
		M.add(car, M.extrude(_prof([-5.0, 0.5, -3.9, 0.42, -3.7, 0.9, -3.0, 0.9, -2.8, 0.42, 2.4, 0.42, 2.6, 0.9, 3.3, 0.9, 3.5, 0.42, 5.0, 0.5,
			5.0, 2.85, 4.8, 3.0, -4.7, 3.0, -5.0, 2.7]), 2.55, 0.12), paint)
		var trim := M.mat(Color(0.6, 0.6, 0.57), 0.5, 0.3)
		for x in [-1.285, 1.285]:
			for i in 7:
				var broken := randf() < 0.3
				M.add(car, M.block(0.02, 0.9, 1.05, 0.006), black if broken else glass, Vector3(x, 2.1, -3.75 + i * 1.25))
			M.add(car, M.block(0.025, 0.14, 9.7, 0.008), trim, Vector3(x, 1.45, 0))
		for z in [-2.2, 1.7]:
			M.add(car, M.block(0.03, 2.1, 1.0, 0.01), black, Vector3(1.29, 1.55, z))
		M.add(car, M.block(2.2, 1.2, 0.03, 0.01), glass, Vector3(0, 2.0, -5.0))
		M.add(car, M.block(2.2, 0.8, 0.03, 0.01), glass, Vector3(0, 2.15, 5.0))
		M.add(car, M.block(2.35, 0.12, 9.2, 0.05), snow, Vector3(0, 3.05, 0.05))
		for w in [[-1.22, -3.35], [1.22, -3.35], [-1.22, 2.95], [1.22, 2.95]]:
			_wheel(car, Vector3(w[0], 0.48, w[1]), 0.48)
		_solid(car, Vector3(0, 1.5, 0), Vector3(2.6, 3.0, 10.0))
	if kind != "bus": # просевшая подвеска
		car.rotation.z = randf_range(-0.07, 0.07)
		car.rotation.x = randf_range(-0.03, 0.03)
	return car
