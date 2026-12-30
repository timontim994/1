extends RefCounted
# Заброшка: двухэтажное здание кольцом, внутри двор

const M = preload("res://mesh.gd")
const Props = preload("res://map_extra.gd")
const OUT := 22.0    # внешняя стена
const YARD := 13.0   # стена двора
const MID := 17.5    # середина коридора

static func build(g):
	var plaster := _surface(Color(0.63, 0.6, 0.54), Color(0.42, 0.39, 0.34), 0.25)
	var concrete := _surface(Color(0.27, 0.26, 0.24), Color(0.13, 0.12, 0.11), 0.22)
	for s in [-1.0, 1.0]:
		for y in [0.0, 3.0]:
			var ground: bool = y == 0.0
			# внешние стены с окнами
			var win := []
			for x in [-19.0, -15.5, -9.0, -2.0, 2.0, 9.0, 15.5, 19.0]:
				win.append([x, 1.5, 0.95, 2.3])
			_wall(g, plaster, true, s * OUT, -OUT, OUT, y, win)
			_wall(g, plaster, false, s * OUT, -OUT, OUT, y, win)
			# стены во двор: на первом этаже двери, на втором только окна
			var yard := []
			for x in [-10.8, -8.75, -5.5, -2.8, 0.0, 2.8, 5.5, 8.75, 10.8]:
				var door: bool = ground and absf(x) in [0.0, 8.75]
				yard.append([x, 1.8 if door else 1.3, 0.0 if door else 0.9, 2.4 if door else 2.3])
			_wall(g, plaster, true, s * YARD, -YARD, YARD, y, yard)
			_wall(g, plaster, false, s * YARD, -YARD, YARD, y, yard)
			# перегородки между комнатами с проходами по центру коридора
			for at in [-13.0, -4.5, 4.5, 13.0]:
				var a: float = YARD if s > 0 else -OUT
				_wall(g, plaster, false, at, a, a + OUT - YARD, y, [[s * MID, 2.2, 0.0, 2.4]])
			for at in ([-4.5, 4.5] if ground else [0.0]) + [-13.0, 13.0]:
				var a: float = YARD if s > 0 else -OUT
				_wall(g, plaster, true, at, a, a + OUT - YARD, y, [[s * MID, 2.2, 0.0, 2.4]])
		# полы, перекрытия (с проёмами под лестницы) и крыша
		for r in [[-OUT, OUT, s * YARD, s * OUT], [s * YARD, s * OUT, -YARD, YARD]]:
			_slab(g, concrete, r[0], r[1], r[2], r[3], 0.02, 0.02, false)
			_slab(g, concrete, r[0], r[1], r[2], r[3], 6.0, 0.2, true)
			_slab(g, g.snow_mat, r[0], r[1], r[2], r[3], 6.14, 0.14, false)
		_slab(g, concrete, -19.9, 19.9, s * YARD, s * OUT, 3.0, 0.2, true)
		for sx in [-1.0, 1.0]:
			_slab(g, concrete, sx * 19.9, sx * OUT, s * YARD, s * 15.0, 3.0, 0.2, true)
			_slab(g, concrete, sx * 19.9, sx * OUT, s * 19.5, s * OUT, 3.0, 0.2, true)
			_stairs(g, concrete, sx * 20.75, s)
		_slab(g, concrete, s * YARD, s * OUT, -YARD, YARD, 3.0, 0.2, true)
		# снег не падает внутрь здания
		_no_snow(g, Vector3(0, 3.2, s * MID), Vector3(2 * OUT, 6.4, OUT - YARD))
		_no_snow(g, Vector3(s * MID, 3.2, 0), Vector3(OUT - YARD, 6.4, 2 * YARD))
	_lamps(g)
	_furniture(g)
	_debris(g)
	_courtyard(g)

# облезлая штукатурка / грязный бетон
static func _surface(base: Color, dirt: Color, scale: float) -> StandardMaterial3D:
	var big := FastNoiseLite.new()
	big.frequency = 0.018
	big.fractal_octaves = 5
	var small := FastNoiseLite.new()
	small.seed = 7
	small.frequency = 0.09
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var a := big.get_noise_2d(x, y)
			var c := base.lerp(dirt, clampf(small.get_noise_2d(x, y) * 0.8 + a, 0.0, 1.0))
			if a > 0.42: # отвалившийся кусок
				c = dirt.darkened(0.3 if a < 0.45 else 0.12)
			img.set_pixel(x, y, c * randf_range(0.93, 1.05))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m

static func _wall(g, m: Material, along_x: bool, at: float, a: float, b: float, y: float, holes: Array):
	var piece := func(p0: float, p1: float, y0: float, y1: float):
		if p1 - p0 < 0.01 or y1 - y0 < 0.01:
			return
		var mid := (p0 + p1) / 2
		var pos := Vector3(mid, y + (y0 + y1) / 2, at) if along_x else Vector3(at, y + (y0 + y1) / 2, mid)
		var size := Vector3(p1 - p0, y1 - y0, 0.3) if along_x else Vector3(0.3, y1 - y0, p1 - p0)
		g.box(pos, size, m)
	var cur := a
	for o in holes:
		var left: float = o[0] - o[1] / 2.0
		var right: float = o[0] + o[1] / 2.0
		if left < cur or right > b:
			continue
		piece.call(cur, left, 0.0, 2.8)
		piece.call(left, right, 0.0, o[2])
		piece.call(left, right, o[3], 2.8)
		cur = right
	piece.call(cur, b, 0.0, 2.8)

# плита по границам x и z, top - высота верхней грани
static func _slab(g, m: Material, x0: float, x1: float, z0: float, z1: float, top: float, thick: float, solid: bool):
	g.box(Vector3((x0 + x1) / 2, top - thick / 2, (z0 + z1) / 2), Vector3(absf(x1 - x0), thick, absf(z1 - z0)), m, solid)

static func _stairs(g, m: Material, x: float, s: float):
	var angle := atan2(3.0, 4.5)
	var normal := Vector3(0, cos(angle), -s * sin(angle))
	var ramp: Node3D = g.box(Vector3(x, 1.5, s * 17.25) - normal * 0.1, Vector3(1.6, 0.2, 5.41), m)
	ramp.rotation.x = -s * angle
	ramp.mesh = null
	for i in 15:
		var top := 0.2 * (i + 1)
		g.box(Vector3(x, top / 2, s * (15.15 + 0.3 * i)), Vector3(1.6, top, 0.3), m, false)

static func _no_snow(g, pos: Vector3, size: Vector3):
	var stop := GPUParticlesCollisionBox3D.new()
	stop.position = pos
	stop.size = size
	g.add_child(stop)

static func _lamps(g):
	var black := M.mat(Color(0.03, 0.035, 0.04), 0.4, 0.6)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.82, 0.55)
	glow.emission_energy_multiplier = 4.0
	var spots := []
	for a in [-17.5, -8.75, 0.0, 8.75, 17.5]:
		spots.append(Vector2(a, -MID))
		spots.append(Vector2(a, MID))
	for a in [-8.75, 0.0, 8.75]:
		spots.append(Vector2(-MID, a))
		spots.append(Vector2(MID, a))
	for y in [0.0, 3.0]:
		for p in spots:
			var lamp := Node3D.new()
			lamp.position = Vector3(p.x, y + 2.45, p.y)
			g.add_child(lamp)
			M.add(lamp, M.loft([[0.0, 0.26, 0.26, 0.0], [0.08, 0.2, 0.2, 0.0], [0.17, 0.05, 0.05, 0.0]]), black)
			M.add(lamp, M.loft([[-0.04, 0.03, 0.03, 0.0], [0.0, 0.07, 0.07, 0.0]]), glow)
			M.add(lamp, M.block(0.012, 0.2, 0.012, 0.002), black, Vector3(0, 0.26, 0))
			var light := OmniLight3D.new()
			light.position.y = -0.25
			light.light_color = Color(1.0, 0.82, 0.6)
			light.light_energy = 1.9
			light.omni_range = 8.5
			light.distance_fade_enabled = true
			light.distance_fade_begin = 30.0
			lamp.add_child(light)

static func _barrel(g, pos: Vector3, lying := false):
	var rust := M.textured("rust", [Color(0.09, 0.07, 0.06), Color(0.24, 0.1, 0.045), Color(0.17, 0.2, 0.22), Color(0.19, 0.22, 0.24)], 0.035, Vector3(1.3, 1.3, 1.3), 0.6)
	var c := CylinderMesh.new()
	c.top_radius = 0.3
	c.bottom_radius = 0.3
	c.height = 0.9
	var body: Node3D = g.box(pos + Vector3(0, 0.3 if lying else 0.45, 0), Vector3(0.55, 0.9, 0.55), rust)
	body.mesh = c
	if lying:
		body.rotation = Vector3(PI / 2, randf() * TAU, 0)

static func _table(g, pos: Vector3, turn: float, fallen: bool):
	var wood := M.textured("wood", [Color(0.24, 0.09, 0.03), Color(0.34, 0.14, 0.05), Color(0.43, 0.2, 0.08)], 0.05, Vector3(14, 14, 1.6), 0.45)
	var top: Node3D = g.box(pos + Vector3(0, 0.45 if fallen else 0.75, 0), Vector3(1.4, 0.07, 0.8), wood)
	top.rotation = Vector3(PI / 2 if fallen else 0.0, turn, 0)
	for x in [-0.62, 0.62]:
		for z in [-0.33, 0.33]:
			M.add(top, M.block(0.07, 0.72, 0.07), wood, Vector3(x, -0.38, z))

static func _furniture(g):
	var metal := M.mat(Color(0.09, 0.1, 0.11), 0.5, 0.6)
	var cloth := M.textured("mattress", [Color(0.25, 0.22, 0.17), Color(0.36, 0.33, 0.27), Color(0.2, 0.14, 0.09)], 0.05, Vector3(1, 1, 1))
	# всё стоит у стен, чтобы проходы оставались свободными
	for s in [-1.0, 1.0]:
		for c in [[-11.5, 21.2], [-10.5, 21.2], [-3.2, 14.0], [3.3, 14.1], [3.3, 14.1, 0.9], [12.0, 21.2], [14.2, 21.0], [-14.2, 14.0], [-6.0, 14.0], [6.5, 14.0, 0.0], [21.0, 5.5], [21.0, 6.5], [14.0, -6.0]]:
			Props._crate(g, Vector3(c[0], c[2] if c.size() > 2 else 0.0, c[1] * s))
			Props._crate(g, Vector3(c[1] * s, 3.0, c[0] * 0.9))
		_barrel(g, Vector3(11.0, 0, s * 14.0))
		_barrel(g, Vector3(10.3, 0, s * 14.2))
		_barrel(g, Vector3(-12.0, 0, s * 14.3), true)
		_barrel(g, Vector3(s * 21.2, 0, -2.0))
		_barrel(g, Vector3(s * 14.0, 0, 3.0), true)
		_barrel(g, Vector3(7.0, 3.0, s * 21.0))
		_table(g, Vector3(-7.0, 0, s * 21.0), 0.1, false)
		_table(g, Vector3(6.0, 0, s * 20.9), 0.6, true)
		_table(g, Vector3(s * 20.9, 0, 9.0), PI / 2, false)
		_table(g, Vector3(s * 15.0, 3.0, -8.0), 1.0, true)
		_table(g, Vector3(2.0, 3.0, s * 20.8), 0.0, false)
		# тёмные шкафы
		for p in [Vector3(1.5, 0, s * 21.4), Vector3(-15.5, 3.0, s * 21.4), Vector3(9.5, 3.0, s * 21.4)]:
			g.box(p + Vector3(0, 0.95, 0), Vector3(1.1, 1.9, 0.5), metal)
		# полустенки, как на фото
		g.box(Vector3(s * 15.3, 0.55, -10.0), Vector3(3.0, 1.1, 0.3), g.brick_mat)
		g.box(Vector3(s * 19.7, 0.55, 10.5), Vector3(3.0, 1.1, 0.3), g.brick_mat)
		# матрасы
		var bed: Node3D = g.box(Vector3(s * 20.8, 0.1, -10.5), Vector3(0.9, 0.16, 1.9), cloth, false)
		bed.rotation.y = 0.2 * s

# мусор: обломки, бумага, доски
static func _scatter(g, mesh: Mesh, m: Material, count: int, lift: float):
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var along := randf_range(-OUT + 0.6, OUT - 0.6)
		var across := randf_range(YARD + 0.5, OUT - 0.5) * (1.0 if randf() < 0.5 else -1.0)
		var floor_y: float = [0.02, 3.0][i % 2]
		if floor_y > 1.0 and absf(along) > 19.5: # не над лестничным проёмом
			along *= 0.8
		var p := Vector3(along, floor_y + lift, across) if i % 4 < 2 else Vector3(across, floor_y + lift, along)
		var b := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, randf_range(-0.15, 0.15))
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * randf_range(0.5, 1.4)), p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	g.add_child(mi)

static func _debris(g):
	_scatter(g, M.block(0.12, 0.07, 0.16, 0.02), M.mat(Color(0.28, 0.27, 0.25)), 1400, 0.03)
	_scatter(g, M.block(0.23, 0.07, 0.11, 0.008), M.mat(Color(0.36, 0.17, 0.11)), 350, 0.035)
	_scatter(g, M.block(0.21, 0.003, 0.3, 0.001), M.mat(Color(0.66, 0.63, 0.55)), 600, 0.006)
	_scatter(g, M.block(0.11, 0.035, 1.1, 0.008), M.mat(Color(0.23, 0.15, 0.08)), 220, 0.03)

static func _courtyard(g):
	Props._car(g, Vector3(2.5, 0, -2.0), 0.9)
	for c in [[-4, 3], [-3.1, 3.2], [-3.6, 3.1, 0.9], [6, 5], [-7, -6], [-6.1, -6.3], [0.5, 7], [8, -5]]:
		Props._crate(g, Vector3(c[0], c[2] if c.size() > 2 else 0.0, c[1]))
	for p in [[5.0, 1.5], [-2.0, -7.0], [-1.3, -7.2]]:
		_barrel(g, Vector3(p[0], 0, p[1]))
	g.wall(-6.5, 0.5, 0.4, 1.3, 3.5)
	g.wall(4.0, 7.5, 3.0, 1.2, 0.4)
	g.wall(7.0, -8.0, 2.5, 1.5, 0.4)
	var st := SurfaceTool.new()
	g._branch(st, Vector3.ZERO, Vector3.UP, 2.8, 0.18, 4)
	var tree := M.add(g, st.commit(), M.mat(Color(0.17, 0.12, 0.09)), Vector3(-2.5, 0, -2.5))
	tree.name = "tree"
