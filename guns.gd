extends RefCounted
# Оружие: характеристики и модели. Ствол смотрит в -Z.

const M = preload("res://mesh.gd")

const DATA := [
	{id = "ak", name = "АК-74", mag = 30, dmg = 34.0, rate = 0.1, auto = true, pellets = 1, spread = 0.014, kick = 0.045, reload = 2.2, pitch = 1.0,
		muzzle = -0.73, grip = Vector3(0, -0.085, 0.1), fore = Vector3(0, -0.035, -0.27), sight = 0.083, fov = 70.0},
	{id = "m4", name = "M4A1", mag = 30, dmg = 28.0, rate = 0.075, auto = true, pellets = 1, spread = 0.01, kick = 0.032, reload = 2.0, pitch = 1.2,
		muzzle = -0.66, grip = Vector3(0, -0.085, 0.1), fore = Vector3(0, -0.03, -0.28), sight = 0.108, fov = 65.0},
	{id = "glock", name = "Glock 17", mag = 17, dmg = 24.0, rate = 0.16, auto = false, pellets = 1, spread = 0.012, kick = 0.055, reload = 1.4, pitch = 1.5,
		muzzle = -0.13, grip = Vector3(0, -0.055, 0.045), fore = Vector3(-0.02, -0.075, 0.04), sight = 0.042, fov = 75.0},
	{id = "shotgun", name = "Remington 870", mag = 6, dmg = 15.0, rate = 0.85, auto = false, pellets = 9, spread = 0.045, kick = 0.13, reload = 3.0, pitch = 0.65,
		muzzle = -0.74, grip = Vector3(0, -0.065, 0.13), fore = Vector3(0, -0.045, -0.35), sight = 0.05, fov = 75.0},
	{id = "svd", name = "СВД", mag = 10, dmg = 95.0, rate = 0.5, auto = false, pellets = 1, spread = 0.001, kick = 0.11, reload = 2.8, pitch = 0.8,
		muzzle = -0.98, grip = Vector3(0, -0.085, 0.11), fore = Vector3(0, -0.035, -0.3), sight = 0.108, fov = 22.0},
]

static func _p(a: Array) -> Array:
	var out := []
	for i in range(0, a.size(), 2):
		out.append(Vector2(a[i], a[i + 1]))
	return out

static func _part(g: Node3D, m: Material, w: float, pts: Array, bevel := 0.004):
	M.add(g, M.extrude(_p(pts), w, bevel), m)

static func _tube(g: Node3D, m: Material, r: float, z0: float, z1: float, y: float):
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = absf(z1 - z0)
	c.radial_segments = 14
	M.add(g, c, m, Vector3(0, y, (z0 + z1) / 2)).rotation.x = PI / 2

static func _trigger(g: Node3D, m: Material, z: float, y: float):
	_part(g, m, 0.012, [z - 0.055, y, z + 0.02, y, z + 0.02, y - 0.008, z - 0.035, y - 0.04, z - 0.055, y - 0.035, z - 0.05, y - 0.03, z - 0.035, y - 0.032, z + 0.005, y - 0.008, z - 0.055, y - 0.008], 0.001)
	_part(g, m, 0.006, [z - 0.02, y, z - 0.01, y, z - 0.018, y - 0.026, z - 0.026, y - 0.024], 0.001)

static func build(id: String) -> Node3D:
	var g := Node3D.new()
	var mag := Node3D.new()
	mag.name = "mag"
	g.add_child(mag)
	var steel := M.mat(Color(0.09, 0.09, 0.1), 0.38, 0.75)
	var dark := M.mat(Color(0.045, 0.045, 0.05), 0.5, 0.5)
	var poly := M.mat(Color(0.06, 0.06, 0.062), 0.7)
	var wood := M.textured("wood", [Color(0.24, 0.09, 0.03), Color(0.34, 0.14, 0.05), Color(0.43, 0.2, 0.08)], 0.05, Vector3(14, 14, 1.6), 0.45)
	match id:
		"ak", "svd":
			var long := id == "svd"
			_part(g, steel, 0.046, [-0.17, -0.03, 0.17, -0.03, 0.17, 0.028, 0.12, 0.04, -0.17, 0.04])
			_part(g, dark, 0.04, [-0.12, 0.04, 0.13, 0.04, 0.16, 0.048, 0.12, 0.063, -0.11, 0.063], 0.009)
			_part(g, wood, 0.058, [-0.36, -0.032, -0.17, -0.032, -0.17, 0.016, -0.36, 0.012], 0.014)
			_part(g, wood, 0.042, [-0.34, 0.028, -0.18, 0.028, -0.18, 0.058, -0.33, 0.056], 0.011)
			var mz: float = -0.98 if long else -0.73
			_tube(g, steel, 0.0095, -0.17, mz + 0.06, 0.006)
			_tube(g, steel, 0.008, -0.34, -0.5, 0.043)
			_tube(g, dark, 0.016, mz + 0.07, mz, 0.006)
			_part(g, steel, 0.018, [-0.52, -0.005, -0.48, -0.005, -0.49, 0.055, -0.51, 0.055])
			_part(g, steel, 0.02, [mz + 0.12, 0.0, mz + 0.15, 0.0, mz + 0.14, 0.066, mz + 0.128, 0.066])
			_part(g, dark, 0.004, [mz + 0.132, 0.06, mz + 0.14, 0.06, mz + 0.14, 0.083, mz + 0.132, 0.083], 0.001)
			for s in [-0.009, 0.009]:
				M.add(g, M.block(0.006, 0.02, 0.014, 0.001), dark, Vector3(s, 0.073, -0.135))
			_trigger(g, steel, 0.075, -0.03)
			_part(g, poly if long else wood, 0.032, [0.075, -0.03, 0.12, -0.03, 0.15, -0.135, 0.108, -0.145], 0.009)
			if long:
				_part(mag, dark, 0.03, [-0.11, -0.03, -0.02, -0.03, -0.035, -0.13, -0.125, -0.12])
				_part(g, wood, 0.042, [0.17, 0.028, 0.45, 0.02, 0.46, -0.115, 0.40, -0.11, 0.26, -0.045, 0.2, -0.095, 0.155, -0.09, 0.17, -0.03], 0.012)
				_tube(g, dark, 0.019, 0.09, -0.12, 0.108)
				_tube(g, dark, 0.028, -0.12, -0.2, 0.108)
				_tube(g, dark, 0.024, 0.09, 0.14, 0.108)
				_tube(g, M.mat(Color(0.15, 0.3, 0.45), 0.05, 0.9), 0.024, -0.2, -0.202, 0.108)
				for z in [-0.08, 0.06]:
					M.add(g, M.block(0.02, 0.035, 0.022, 0.003), steel, Vector3(0, 0.08, z))
			else:
				_part(mag, M.mat(Color(0.2, 0.07, 0.035), 0.45, 0.2), 0.03, [-0.115, -0.03, -0.035, -0.03, -0.05, -0.1, -0.085, -0.17, -0.14, -0.23, -0.21, -0.195, -0.16, -0.14, -0.128, -0.085], 0.006)
				_part(g, wood, 0.038, [0.17, 0.022, 0.43, -0.008, 0.44, -0.125, 0.39, -0.122, 0.17, -0.03], 0.012)
		"m4":
			_part(g, steel, 0.044, [-0.14, -0.005, 0.17, -0.005, 0.17, 0.045, -0.14, 0.045])
			_part(g, steel, 0.042, [-0.12, -0.05, -0.02, -0.05, 0.02, -0.035, 0.15, -0.035, 0.17, -0.005, -0.12, -0.005])
			_part(g, dark, 0.056, [-0.44, -0.02, -0.14, -0.02, -0.14, 0.043, -0.44, 0.043], 0.015)
			for i in 14:
				M.add(g, M.block(0.022, 0.008, 0.012, 0.001), dark, Vector3(0, 0.05, -0.43 + i * 0.023))
			_tube(g, steel, 0.0095, -0.44, -0.6, 0.012)
			_tube(g, dark, 0.015, -0.59, -0.66, 0.012)
			_part(mag, poly, 0.028, [-0.11, -0.045, -0.04, -0.045, -0.052, -0.2, -0.128, -0.19, -0.118, -0.12])
			_trigger(g, steel, 0.07, -0.035)
			_part(g, poly, 0.03, [0.07, -0.035, 0.115, -0.035, 0.155, -0.14, 0.11, -0.15], 0.008)
			_tube(g, steel, 0.017, 0.17, 0.32, 0.018)
			_part(g, poly, 0.042, [0.23, 0.04, 0.42, 0.038, 0.43, -0.095, 0.39, -0.095, 0.29, -0.012, 0.23, -0.008], 0.01)
			# коллиматор
			M.add(g, M.block(0.032, 0.022, 0.07, 0.004), dark, Vector3(0, 0.064, 0.02))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.022
			ring.outer_radius = 0.029
			M.add(g, ring, dark, Vector3(0, 0.103, 0.0)).rotation.x = PI / 2
			var red := StandardMaterial3D.new()
			red.albedo_color = Color(1, 0.05, 0.02)
			red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var dot := SphereMesh.new()
			dot.radius = 0.0016
			dot.height = 0.0032
			M.add(g, dot, red, Vector3(0, 0.108, 0.0))
		"glock":
			_part(g, steel, 0.028, [-0.125, 0.0, 0.065, 0.0, 0.065, 0.03, 0.058, 0.035, -0.12, 0.035, -0.125, 0.028], 0.005)
			_part(g, poly, 0.026, [-0.12, 0.0, 0.06, 0.0, 0.062, -0.012, 0.045, -0.02, 0.075, -0.11, 0.028, -0.115, 0.01, -0.035, -0.05, -0.028, -0.055, -0.016, -0.118, -0.016], 0.005)
			_trigger(g, poly, 0.015, -0.016)
			_part(mag, dark, 0.018, [0.035, -0.04, 0.062, -0.04, 0.08, -0.122, 0.045, -0.127], 0.003)
			_tube(g, dark, 0.006, -0.12, -0.13, 0.018)
			M.add(g, M.block(0.004, 0.01, 0.008, 0.001), dark, Vector3(0, 0.039, -0.11))
			for s in [-0.007, 0.007]:
				M.add(g, M.block(0.006, 0.01, 0.01, 0.001), dark, Vector3(s, 0.039, 0.052))
		"shotgun":
			_part(g, steel, 0.046, [-0.14, -0.035, 0.15, -0.035, 0.17, 0.02, 0.12, 0.038, -0.14, 0.038], 0.008)
			_tube(g, steel, 0.0135, -0.14, -0.74, 0.02)
			_tube(g, dark, 0.012, -0.14, -0.62, -0.012)
			_part(g, wood, 0.052, [-0.45, -0.042, -0.25, -0.042, -0.25, 0.008, -0.45, 0.008], 0.018)
			for i in 6:
				M.add(g, M.block(0.056, 0.03, 0.008, 0.002), dark, Vector3(0, -0.022, -0.42 + i * 0.027))
			M.add(g, M.block(0.007, 0.012, 0.007, 0.002), M.mat(Color(0.8, 0.65, 0.3), 0.3, 0.9), Vector3(0, 0.042, -0.725))
			_trigger(g, steel, 0.085, -0.035)
			_part(g, wood, 0.04, [0.15, 0.022, 0.22, 0.0, 0.44, -0.012, 0.45, -0.13, 0.40, -0.128, 0.19, -0.075, 0.13, -0.08, 0.1, -0.035], 0.013)
	return g

# рука в перчатке, обхватывающая рукоять в точке h
static func glove(parent: Node3D, h: Vector3):
	var m := M.mat(Color(0.055, 0.055, 0.045), 0.9)
	M.add(parent, M.block(0.052, 0.07, 0.062, 0.018), m, h)
	for i in 4:
		M.limb(parent, h + Vector3(0.028, 0.026 - i * 0.017, -0.012), h + Vector3(-0.026, 0.022 - i * 0.017, -0.036), 0.009, 0.0095, 0.01, m)
	M.limb(parent, h + Vector3(-0.03, 0.02, 0.015), h + Vector3(-0.022, 0.045, -0.03), 0.01, 0.011, 0.012, m)
