extends RefCounted
# Сетка проходимости: строится по коллизиям любой карты

const Terrain = preload("res://terrain.gd")
const HALF := 22
const N := 45

static func build(space: PhysicsDirectSpaceState3D) -> AStar3D:
	var nav := AStar3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.1, 0.7)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	for i in N:
		for j in N:
			var x := i - HALF
			var z := j - HALF
			var h: float = Terrain.height(x, z)
			q.transform.origin = Vector3(x, h + 1.15, z)
			if space.intersect_shape(q, 1).is_empty():
				nav.add_point(i * N + j, Vector3(x, h, z))
	for id in nav.get_point_ids():
		var i: int = id / N
		var j: int = id % N
		for d in [[1, 0], [0, 1], [1, 1], [1, -1]]:
			var a: int = i + d[0]
			var b: int = j + d[1]
			if a >= N or b < 0 or b >= N or not nav.has_point(a * N + b):
				continue
			if d[0] != 0 and d[1] != 0 and not (nav.has_point(a * N + j) and nav.has_point(i * N + b)):
				continue # не срезать углы
			var up := Vector3.UP * 0.9
			var ray := PhysicsRayQueryParameters3D.create(nav.get_point_position(id) + up, nav.get_point_position(a * N + b) + up, 1)
			if space.intersect_ray(ray).is_empty():
				nav.connect_points(id, a * N + b)
	return nav
