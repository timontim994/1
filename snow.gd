extends Node3D

const SIZE := 48.0      # метров
const RES := 512        # пикселей карты следов

var img: Image
var tex: ImageTexture
var dirty := false

func _ready():
	img = Image.create(RES, RES, false, Image.FORMAT_RGF) # R - вмятина, G - бортик
	tex = ImageTexture.create_from_image(img)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(SIZE, SIZE)
	mesh.subdivide_width = 479
	mesh.subdivide_depth = 479
	var m := ShaderMaterial.new()
	m.shader = preload("res://snow.gdshader")
	m.set_shader_parameter("trail", tex)
	var config = preload("res://config.gd")
	m.set_shader_parameter("yard", [0.0, 13.0, -1.0][config.map])
	m.set_shader_parameter("land", preload("res://terrain.gd").texture())
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.noise = noise
	m.set_shader_parameter("noise_tex", nt)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-SIZE / 2, -1, -SIZE / 2), Vector3(SIZE, 3, SIZE))
	add_child(mi)

func stamp(pos: Vector3, radius: float, strength: float):
	var cx := (pos.x / SIZE + 0.5) * RES
	var cy := (pos.z / SIZE + 0.5) * RES
	var r := radius / SIZE * RES
	var outer := int(ceil(r * 1.9))
	for y in range(max(0, int(cy) - outer), min(RES, int(cy) + outer + 1)):
		for x in range(max(0, int(cx) - outer), min(RES, int(cx) + outer + 1)):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / r
			if d > 1.9:
				continue
			var c := img.get_pixel(x, y)
			var press := strength * (1.0 - smoothstep(0.6, 1.15, d))
			# раздвинутый снег собирается валиком по краям, с комками
			var rim := strength * maxf(0.0, 1.0 - absf(d - 1.35) / 0.55) * randf_range(0.5, 1.0)
			c.r = maxf(c.r, press)
			c.g = maxf(c.g, rim)
			img.set_pixel(x, y, c)
	dirty = true

func _process(_delta):
	if dirty:
		tex.update(img)
		dirty = false
