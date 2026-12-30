extends RefCounted
# Построение гладких и фасонных мешей кодом

static var cache := {}

static func mat(color: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var key := [color, rough, metal]
	if not cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		cache[key] = m
	return cache[key]

# фактурный материал: камуфляж, дерево, ткань
static func textured(id: String, colors: Array, freq: float, scale: Vector3, rough := 0.95) -> StandardMaterial3D:
	if not cache.has(id):
		var n := FastNoiseLite.new()
		n.frequency = freq
		n.fractal_octaves = 3
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		for y in 128:
			for x in 128:
				var v := clampf(n.get_noise_2d(x, y) * 1.6 + 0.5, 0.0, 0.999)
				img.set_pixel(x, y, colors[int(v * colors.size())] * randf_range(0.9, 1.08))
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.roughness = rough
		m.uv1_triplanar = true
		m.uv1_scale = scale
		cache[id] = m
	return cache[id]

static func add(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3):
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	if n.dot(out) > 0:
		var t := b
		b = c
		c = t
	n = n.normalized()
	if n.dot(out) < 0:
		n = -n
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)

# боковой профиль (x = вдоль ствола Z, y = высота), выдавленный в ширину с фаской
static func extrude(pts: Array, width: float, bevel := 0.004) -> ArrayMesh:
	var poly := PackedVector2Array(pts)
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	var count := poly.size()
	var inner := PackedVector2Array()
	for i in count:
		var p := poly[i]
		var n1 := (p - poly[(i - 1 + count) % count]).normalized().orthogonal()
		var n2 := (poly[(i + 1) % count] - p).normalized().orthogonal()
		var miter := (n1 + n2) / maxf(0.5, 1.0 + n1.dot(n2))
		inner.append(p - miter * bevel)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := width / 2.0
	var idx := Geometry2D.triangulate_polygon(poly)
	for s in [-1.0, 1.0]:
		for i in range(0, idx.size(), 3):
			var v := []
			for k in 3:
				var q := inner[idx[i + k]]
				v.append(Vector3(s * h, q.y, q.x))
			_tri(st, v[0], v[1], v[2], Vector3(s, 0, 0))
	for i in count:
		var j := (i + 1) % count
		var e := (poly[j] - poly[i]).normalized().orthogonal()
		var out := Vector3(0, e.y, e.x)
		var a := Vector3(-h + bevel, poly[i].y, poly[i].x)
		var b := Vector3(-h + bevel, poly[j].y, poly[j].x)
		var c := Vector3(h - bevel, poly[j].y, poly[j].x)
		var d := Vector3(h - bevel, poly[i].y, poly[i].x)
		_tri(st, a, b, c, out)
		_tri(st, a, c, d, out)
		for s in [-1.0, 1.0]:
			var e1 := Vector3(s * (h - bevel), poly[i].y, poly[i].x)
			var e2 := Vector3(s * (h - bevel), poly[j].y, poly[j].x)
			var f1 := Vector3(s * h, inner[i].y, inner[i].x)
			var f2 := Vector3(s * h, inner[j].y, inner[j].x)
			_tri(st, e1, e2, f2, out + Vector3(s, 0, 0))
			_tri(st, e1, f2, f1, out + Vector3(s, 0, 0))
	return st.commit()

static func block(x: float, y: float, z: float, bevel := 0.008) -> ArrayMesh:
	return extrude([Vector2(-z / 2, -y / 2), Vector2(z / 2, -y / 2), Vector2(z / 2, y / 2), Vector2(-z / 2, y / 2)], x, bevel)

# гладкое тело по сечениям [y, радиус_x, радиус_z, смещение_z], снизу вверх
static func loft(rings: Array, seg := 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var pt := func(i: int, k: int) -> Vector3:
		var r: Array = rings[i]
		var a := TAU * (k % seg) / seg
		return Vector3(cos(a) * r[1], r[0], sin(a) * r[2] + r[3])
	for i in rings.size() - 1:
		for k in seg:
			for v in [pt.call(i, k), pt.call(i + 1, k + 1), pt.call(i + 1, k), pt.call(i, k), pt.call(i, k + 1), pt.call(i + 1, k + 1)]:
				st.add_vertex(v)
	for end in [0, rings.size() - 1]:
		var c := Vector3(0, rings[end][0], rings[end][3])
		for k in seg:
			var a: Vector3 = pt.call(end, k)
			var b: Vector3 = pt.call(end, k + 1)
			if end == 0:
				for v in [c, b, a]:
					st.add_vertex(v)
			else:
				for v in [c, a, b]:
					st.add_vertex(v)
	st.index()
	st.generate_normals()
	return st.commit()

# конечность от точки a к точке b с мышечным утолщением
static func limb(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, r2: float, m: Material) -> MeshInstance3D:
	var l := a.distance_to(b)
	var mesh := loft([[-r2 * 0.7, r2 * 0.6, r2 * 0.6, 0.0], [0.0, r2, r2, 0.0], [l * 0.3, (r2 + r1) * 0.5, (r2 + r1) * 0.5, 0.0],
		[l * 0.65, r1, r1, 0.0], [l, r0, r0, 0.0], [l + r0 * 0.7, r0 * 0.6, r0 * 0.6, 0.0]], 14)
	var mi := add(parent, mesh, m, b)
	mi.quaternion = Quaternion(Vector3.UP, (a - b).normalized())
	return mi
