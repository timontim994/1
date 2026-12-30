extends RefCounted
# Город: перекрёсток, многоэтажки, дворовые проходы и баррикады из машин

const M = preload("res://mesh.gd")
const Cars = preload("res://vehicles.gd")

static func build(g):
	var facades := []
	for c in [Color(0.5, 0.47, 0.42), Color(0.42, 0.44, 0.47), Color(0.52, 0.37, 0.28), Color(0.55, 0.53, 0.46)]:
		facades.append(_facade(c))
	var i := 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			# угловой дом и два больших: между ними проход шириной 3 м для обхода
			_house(g, facades[i % 4], sx * 7.0, sx * 12.0, sz * 7.0, sz * 12.0, 9.0)
			_house(g, facades[(i + 1) % 4], sx * 15.0, sx * 24.0, sz * 7.0, sz * 24.0, 21.0 + 3.0 * (i % 3))
			_house(g, facades[(i + 2) % 4], sx * 7.0, sx * 15.0, sz * 15.0, sz * 24.0, 15.0 + 3.0 * (i % 2))
			i += 1
	# многоэтажки вдали
	for k in 28:
		var a := TAU * k / 28.0
		var p := Vector3(cos(a), 0, sin(a)) * randf_range(46, 58)
		var h := 3.0 * randi_range(6, 11)
		g.box(p + Vector3(0, h / 2, 0), Vector3(randf_range(8, 13), h, randf_range(8, 13)), facades[k % 4], false)
	for s in [-1, 1]:
		g.box(Vector3(42 * s, 0.1, 0), Vector3(36, 0.2, 120), g.snow_mat, false)
		g.box(Vector3(0, 0.1, 42 * s), Vector3(48, 0.2, 36), g.snow_mat, false)

	# автобусы поперёк: из одного спавна другой не виден
	Cars.build(g, "bus", Vector3(-2.0, 0, 13.5), PI / 2)
	Cars.build(g, "bus", Vector3(2.0, 0, -13.5), -PI / 2)
	Cars.build(g, "bus", Vector3(0.0, 0, 0.0), PI / 2 + 0.1)
	# укрытия: [тип, x, z, поворот]
	for c in [["sedan", 4.8, 9.0, 0.2], ["sedan", -4.8, -9.0, 0.2], ["van", -4.0, 6.0, 1.9], ["van", 4.0, -6.0, 1.9],
			["sedan", -4.2, 17.0, 1.4], ["sedan", 4.2, -17.0, 1.4], ["van", 11.0, 3.0, 1.75], ["van", -11.0, -3.0, 1.75],
			["sedan", 14.0, -3.5, 0.3], ["sedan", -14.0, 3.5, 0.3], ["bus", 18.5, 1.5, 0.15], ["bus", -18.5, -1.5, 0.15]]:
		Cars.build(g, c[0], Vector3(c[1], 0, c[2]), c[3])
	# забор из разбитых машин в два яруса
	for s in [-1.0, 1.0]:
		for k in 3:
			var o := -4.7 + k * 4.7
			for layer in 2:
				var a := Cars.build(g, "sedan", Vector3(o + layer * 0.6, layer * 1.35, s * 23.0), PI / 2 + randf_range(-0.12, 0.12))
				a.rotation.z = randf_range(-0.08, 0.08) * (1 + layer)
				var b := Cars.build(g, "sedan", Vector3(s * 23.0, layer * 1.35, o + layer * 0.6), randf_range(-0.12, 0.12))
				b.rotation.z = randf_range(-0.08, 0.08) * (1 + layer)
		for b in [g.box(Vector3(23.9 * s, 4, 0), Vector3(0.5, 8, 15), g.metal_mat), g.box(Vector3(0, 4, 23.9 * s), Vector3(15, 8, 0.5), g.metal_mat)]:
			b.mesh = null

	# фонари, светофоры и обломки
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_light(g, Vector3(sx * 6.5, 0, sz * 6.5), sx)
			for n in 4:
				g.box(Vector3(sx * randf_range(5.8, 6.7), 0.3, sz * randf_range(14.5, 21.0)), Vector3(0.5, 0.25, 0.35), g.brick_mat, false).rotation = Vector3(randf(), randf() * TAU, randf())
		g.wall(sx * 5.9, sx * 11.0, 1.6, 1.0, 0.5)
		g.wall(sx * 9.5, sx * -6.2, 2.2, 1.0, 0.5)

	for n in g.get_children():
		if n is DirectionalLight3D:
			n.rotation_degrees = Vector3(-52, -40, 0) # солнце выше, чтобы дома не затеняли всё

# фасад: 4x4 окна на плитке 12x12 м
static func _facade(base: Color) -> StandardMaterial3D:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var panes := []
	for i in 16:
		var r := randf()
		panes.append(Color(0.95, 0.72, 0.38) if r < 0.1 else (Color(0.02, 0.02, 0.02) if r < 0.3 else Color(0.16, 0.21, 0.27)))
	for y in 256:
		for x in 256:
			var cx := x % 64
			var cy := y % 64
			var c := base * randf_range(0.9, 1.06)
			if cx > 17 and cx < 47 and cy > 14 and cy < 49:
				c = panes[(y / 64) * 4 + x / 64]
				if cx == 32 or cy == 26 or cx < 20 or cx > 44 or cy < 17 or cy > 46:
					c = Color(0.72, 0.72, 0.7)
			elif cy >= 49 and cy < 53 and cx > 14 and cx < 50:
				c = Color(0.82, 0.84, 0.87) # снег на подоконнике
			elif cy < 3:
				c = base.darkened(0.25)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.85
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 12.0
	return m

static func _house(g, m: Material, x0: float, x1: float, z0: float, z1: float, h: float):
	var pos := Vector3((x0 + x1) / 2, h / 2, (z0 + z1) / 2)
	var size := Vector3(absf(x1 - x0), h, absf(z1 - z0))
	g.box(pos, size, m)
	var trim: StandardMaterial3D = g.mat(Color(0.25, 0.24, 0.23))
	g.box(Vector3(pos.x, h + 0.1, pos.z), Vector3(size.x + 0.3, 0.2, size.z + 0.3), trim, false)
	g.box(Vector3(pos.x, h + 0.28, pos.z), Vector3(size.x, 0.16, size.z), g.snow_mat, false)
	g.box(Vector3(pos.x, 0.5, pos.z), Vector3(size.x + 0.12, 1.0, size.z + 0.12), trim, false) # цоколь

static func _light(g, pos: Vector3, side: float):
	var metal := M.mat(Color(0.08, 0.09, 0.1), 0.5, 0.7)
	g.box(pos + Vector3(0, 2.5, 0), Vector3(0.16, 5.0, 0.16), metal)
	g.box(pos + Vector3(-side * 0.6, 4.95, 0), Vector3(1.3, 0.1, 0.1), metal, false)
	g.box(pos + Vector3(-side * 1.2, 4.75, 0), Vector3(0.22, 0.55, 0.22), metal, false)
	var lamp := OmniLight3D.new()
	lamp.position = pos + Vector3(-side * 1.2, 4.3, 0)
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 0.8
	lamp.omni_range = 7.0
	g.add_child(lamp)
