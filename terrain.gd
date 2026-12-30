extends RefCounted
# Неровности земли: сугробы и холмики на открытых местах

const Config = preload("res://config.gd")
const SIZE := 48.0
const CELL := 0.5
const TALL := 1.55 # общая высота рельефа: 0 - ровно

# x, z, радиус, высота
const MOUNDS := [
	[ # полигон
		[-12.0, -13.0, 4.0, 0.65], [0.0, -14.0, 3.6, 0.55], [9.0, -5.0, 3.0, 0.45], [-14.0, 1.0, 4.2, 0.7],
		[-8.0, 9.0, 3.4, 0.4], [3.0, 8.0, 2.8, 0.35], [15.0, 11.0, 4.5, 0.75], [-18.0, 13.0, 4.0, 0.6],
		[17.0, -2.0, 3.0, 0.4], [-7.5, -13.0, 2.2, 0.3], [19.0, -18.0, 4.0, 0.7], [-19.0, -18.0, 3.5, 0.6],
	],
	[ # двор заброшки (внутри здания пол ровный)
		[-6.0, 7.0, 3.8, 0.65], [7.5, -1.0, 3.2, 0.5], [-1.0, 4.0, 2.6, 0.35], [4.5, -7.5, 3.0, 0.45],
		[8.0, 8.0, 2.8, 0.55], [-7.5, -8.0, 3.0, 0.5], [-2.0, -5.0, 2.0, 0.25], [2.0, 9.5, 2.0, 0.3],
	],
	[ # город: сугробы у домов и на перекрёстке
		[6.0, 5.5, 2.6, 0.35], [-6.0, -5.5, 2.6, 0.35], [-6.5, 10.0, 2.2, 0.45], [6.5, -10.0, 2.2, 0.45],
		[20.0, 5.5, 3.0, 0.45], [-20.0, -5.5, 3.0, 0.45], [13.5, 13.5, 2.0, 0.3], [-13.5, -13.5, 2.0, 0.3],
		[9.0, -1.0, 2.4, 0.25], [-9.0, 1.0, 2.4, 0.25],
	],
]

static func height(x: float, z: float) -> float:
	var h := 0.0
	for m in MOUNDS[Config.map]:
		var d: float = Vector2(x - m[0], z - m[1]).length() / m[2]
		if d < 1.0:
			h = maxf(h, m[3] * TALL * (1.0 - d * d) * (1.0 - d * d))
	return h

# карта высот для шейдера снега
static func texture() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RF)
	for y in 256:
		for x in 256:
			var h := height((x + 0.5) / 256.0 * SIZE - SIZE / 2, (y + 0.5) / 256.0 * SIZE - SIZE / 2)
			img.set_pixel(x, y, Color(h, 0, 0))
	return ImageTexture.create_from_image(img)

# твёрдая земля под снегом: для ходьбы и отдельно для тел
static func build(g):
	var faces := PackedVector3Array()
	var n := int(SIZE / CELL)
	var at := func(i: int, j: int) -> Vector3:
		var x := i * CELL - SIZE / 2
		var z := j * CELL - SIZE / 2
		return Vector3(x, height(x, z), z)
	for i in n:
		for j in n:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i + 1, j)
			var c: Vector3 = at.call(i + 1, j + 1)
			var d: Vector3 = at.call(i, j + 1)
			if a.y + b.y + c.y + d.y > 0.001:
				faces.append_array([a, b, c, a, c, d])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	for layer in [[1, 0.0], [8, 0.08]]:
		var body := StaticBody3D.new()
		body.collision_layer = layer[0]
		body.position.y = layer[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		g.add_child(body)
