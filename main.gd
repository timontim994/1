extends Node3D

var snow
var player
var brick_mat: StandardMaterial3D
var metal_mat: StandardMaterial3D
var snow_mat: StandardMaterial3D
var shot_sound: AudioStreamWAV

const Config = preload("res://config.gd")
var menu_cam: Camera3D
var nav: AStar3D
var nav_built := false
var smoke_clouds := [] # [позиция, время исчезновения в мс]
const Terrain = preload("res://terrain.gd")
const Grenade = preload("res://grenade.gd")

func _ready():
	randomize()
	_make_materials()
	_make_sky()
	_make_ground()
	if Config.map == 0:
		_make_range()
		preload("res://map_extra.gd").build(self)
	elif Config.map == 1:
		preload("res://map_ruin.gd").build(self)
	else:
		preload("res://map_city.gd").build(self)
	if Config.map != 2:
		_make_forest()
	_make_ragdoll_floor()
	Terrain.build(self)
	snow = preload("res://snow.gd").new()
	add_child(snow)
	shot_sound = _make_shot_sound()
	if Config.started:
		start()
	else:
		menu_cam = Camera3D.new()
		add_child(menu_cam)
		menu_cam.current = true
		var menu = preload("res://menu.gd").new()
		menu.game = self
		add_child(menu)

func _process(_delta):
	if is_instance_valid(menu_cam):
		var a := Time.get_ticks_msec() * 0.00006
		var far: float = [19.0, 11.0, 6.0][Config.map]
		menu_cam.position = Vector3(sin(a) * far, [6.5, 8.5, 11.0][Config.map], cos(a) * far)
		menu_cam.look_at(Vector3(-5, 2, 0) if Config.map != 2 else Vector3(0, 1, 0))

func start():
	if is_instance_valid(menu_cam):
		menu_cam.queue_free()
	player = preload("res://player.gd").new()
	player.game = self
	player.team = Config.team
	add_child(player)
	player.respawn()
	for i in Config.allies:
		_spawn_bot(Config.team, i + 5)
	for i in Config.enemies:
		_spawn_bot(1 - Config.team, i)
	_make_snowfall()

func _spawn_bot(team: int, i: int):
	var bot = preload("res://bot.gd").new()
	bot.game = self
	bot.team = team
	bot.spawn = Config.spawn_point(team, i)
	add_child(bot)

func mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _noise_tex(freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	var t := NoiseTexture2D.new()
	t.noise = n
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 6.0
	return t

func _make_materials():
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		var row := y / 32
		for x in 256:
			var bx: int = (x + (32 if row % 2 else 0)) % 256
			var c := Color(0.55, 0.52, 0.48)
			if y % 32 > 3 and bx % 64 > 3:
				var h := float(hash(Vector2i(bx / 64, row)) % 100) / 100.0
				c = Color(0.46, 0.23, 0.15).lerp(Color(0.66, 0.40, 0.25), h)
			img.set_pixel(x, y, c * randf_range(0.85, 1.1))
	img.generate_mipmaps()
	brick_mat = mat(Color.WHITE)
	brick_mat.albedo_texture = ImageTexture.create_from_image(img)
	brick_mat.uv1_triplanar = true
	brick_mat.uv1_world_triplanar = true
	brick_mat.uv1_scale = Vector3(0.75, 0.75, 0.75)
	brick_mat.normal_enabled = true
	brick_mat.normal_texture = _noise_tex(0.05)
	metal_mat = mat(Color(0.09, 0.075, 0.065), 0.55, 0.7)
	snow_mat = mat(Color(0.72, 0.75, 0.8), 0.7)
	snow_mat.normal_enabled = true
	snow_mat.normal_texture = _noise_tex(0.02)
	snow_mat.uv1_triplanar = true

func box(pos: Vector3, size: Vector3, m: Material, solid := true) -> Node3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi

# стена со снежной шапкой
func wall(x: float, z: float, w: float, h: float, d: float):
	box(Vector3(x, h / 2, z), Vector3(w, h, d), brick_mat)
	box(Vector3(x, h + 0.05, z), Vector3(w + 0.06, 0.1, d + 0.06), snow_mat, false)

func _make_sky():
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.55, 0.6, 0.67)
	sky.sky_horizon_color = Color(0.76, 0.78, 0.8)
	sky.ground_horizon_color = Color(0.76, 0.78, 0.8)
	sky.ground_bottom_color = Color(0.4, 0.4, 0.42)
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	e.ssil_enabled = true
	e.glow_enabled = true
	e.fog_enabled = true
	e.fog_light_color = Color(0.72, 0.75, 0.79)
	e.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -55, 0)
	sun.light_energy = 0.7
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.shadow_enabled = true
	add_child(sun)

func _make_ground():
	box(Vector3(0, -0.5, 0), Vector3(120, 1, 120), mat(Color(0.2, 0.17, 0.13)))
	# тротуарная плитка под снегом
	var tile := mat(Color(0.5, 0.48, 0.45))
	for x in range(-24, 24):
		for z in range(-24, 24):
			if (x + z) % 2 == 0:
				box(Vector3(x + 0.5, 0.005, z + 0.5), Vector3(0.96, 0.01, 0.96), tile, false)

func _make_range():
	# задняя стена и периметр
	wall(-12, -20, 14, 2.6, 0.45)
	wall(3, -20, 16, 3.0, 0.45)
	wall(-20, -6, 0.45, 2.4, 28)
	# здание с окном справа
	wall(14, -14, 8, 1.2, 0.45)
	wall(11.2, -14, 2.4, 3.4, 0.5)
	wall(16.6, -14, 2.8, 3.4, 0.5)
	box(Vector3(13.8, 2.9, -14), Vector3(2.8, 1.0, 0.45), brick_mat)
	wall(18, -8, 0.45, 3.2, 12)
	# перегородки и укрытия, как на фото
	wall(-9, -4, 6, 1.3, 0.4)
	wall(-6.2, -7, 0.4, 1.7, 5.5)
	wall(-3.4, -9, 1.1, 2.1, 0.6)
	wall(5.5, -9, 2.4, 1.2, 0.9)
	wall(8.0, -8.6, 1.6, 0.7, 1.1)
	wall(-11, 6, 0.4, 1.5, 4)
	wall(10, 6, 4, 1.4, 0.4)
	# ступеньки слева
	for i in 4:
		wall(-16, -8.0 - i * 0.45, 4, 0.2 * (i + 1), 0.45)
	# куча битого кирпича
	for i in 70:
		var r := box(Vector3(-4 + randfn(0, 0.6), randf_range(0.05, 0.35), -6 + randfn(0, 0.5)),
			Vector3(0.25, 0.12, 0.12), brick_mat if i % 3 else snow_mat, false)
		r.rotation = Vector3(randf(), randf() * TAU, randf())
	# навес из металла и кирпичная колонна у входа
	wall(5.2, 12.5, 0.8, 3.6, 0.8)
	wall(-7, 12.5, 0.6, 3.6, 0.6)
	for z in [12.5, 16.0, 20.0]:
		box(Vector3(-1, 3.65, z), Vector3(14, 0.18, 0.12), metal_mat, false)
	for x in [-7.0, -3.0, 1.0, 5.2]:
		box(Vector3(x, 3.75, 16.2), Vector3(0.1, 0.1, 7.6), metal_mat, false)
		box(Vector3(x, 1.8, 20), Vector3(0.12, 3.6, 0.12), metal_mat)
	# стальные мишени
	for x in [-12.0, -9.0, -1.0]:
		var t := box(Vector3(x, 1.2, -18.5), Vector3(0.5, 0.7, 0.05), mat(Color(0.7, 0.12, 0.1), 0.4, 0.6))
		t.get_child(0).add_to_group("target")
		box(Vector3(x, 0.42, -18.5), Vector3(0.08, 0.85, 0.08), metal_mat, false)
	# невидимые границы
	for s in [-1, 1]:
		for b in [box(Vector3(24 * s, 2, 0), Vector3(1, 4, 49), metal_mat), box(Vector3(0, 2, 24 * s), Vector3(49, 4, 1), metal_mat)]:
			b.mesh = null

func _branch(st: SurfaceTool, from: Vector3, dir: Vector3, length: float, radius: float, depth: int):
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius * 0.6
	c.height = length
	c.radial_segments = 5
	c.rings = 1
	var basis := Basis(Quaternion(Vector3.UP, dir))
	st.append_from(c, 0, Transform3D(basis, from + dir * length * 0.5))
	if depth <= 0:
		return
	for i in 3:
		var nd := (dir + Vector3(randf_range(-0.9, 0.9), randf_range(-0.1, 0.7), randf_range(-0.9, 0.9))).normalized()
		_branch(st, from + dir * length * randf_range(0.45, 1.0), nd, length * 0.65, radius * 0.45, depth - 1)

func _scatter(mesh: Mesh, material: Material, count: int):
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var a := randf() * TAU
		var pos := Vector3(cos(a), 0, sin(a)) * randf_range(32, 58)
		var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.7, 1.3))
		mm.set_instance_transform(i, Transform3D(b, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	add_child(mmi)

func _make_forest():
	var bark := mat(Color(0.19, 0.13, 0.1))
	for v in 4:
		var st := SurfaceTool.new()
		_branch(st, Vector3.ZERO, Vector3.UP, 4.5, 0.2, 4)
		_scatter(st.commit(), bark, 170)
	var st2 := SurfaceTool.new()
	for i in 6:
		var cone := CylinderMesh.new()
		cone.bottom_radius = 2.0 - i * 0.28
		cone.top_radius = 0.0
		cone.height = 1.8
		cone.radial_segments = 9
		st2.append_from(cone, 0, Transform3D(Basis(), Vector3(0, 1.6 + i * 0.95, 0)))
	_scatter(st2.commit(), mat(Color(0.13, 0.2, 0.16)), 110)
	# снег за пределами полигона
	for s in [-1, 1]:
		box(Vector3(42 * s, 0.1, 0), Vector3(36, 0.2, 120), snow_mat, false)
		box(Vector3(0, 0.1, 42 * s), Vector3(48, 0.2, 36), snow_mat, false)

# опора только для тел: чтобы лежали на снегу, а не под ним
func _make_ragdoll_floor():
	var body := StaticBody3D.new()
	body.collision_layer = 8
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	body.position.y = 0.08
	add_child(body)

func _make_snowfall():
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 0.5, 14)
	pm.direction = Vector3(0.2, -1, 0.1)
	pm.spread = 10
	pm.initial_velocity_min = 0.7
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, -0.15, 0)
	pm.turbulence_enabled = true
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.turbulence_noise_strength = 0.4
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	var m := mat(Color(1, 1, 1, 0.85))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.process_material = pm
	p.draw_pass_1 = q
	p.amount = 3500
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.visibility_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 20, 40))
	p.position.y = 6
	player.add_child(p)

func _make_shot_sound() -> AudioStreamWAV:
	var data := PackedByteArray()
	var low := 0.0
	for i in 11000:
		var t := i / 22050.0
		low = lerp(low, randf_range(-1, 1), 0.35)
		var s := (low * exp(-t * 14) + sin(t * TAU * 70) * exp(-t * 25)) * 0.9
		data.append(int(clamp(s, -1, 1) * 127) & 255)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS
	w.mix_rate = 22050
	w.data = data
	return w

func play_shot(pos: Vector3, volume := 0.0, pitch := 1.0):
	var a := AudioStreamPlayer3D.new()
	a.stream = shot_sound
	a.volume_db = volume
	a.unit_size = 12
	a.pitch_scale = pitch * randf_range(0.93, 1.07)
	add_child(a)
	a.position = pos
	a.finished.connect(a.queue_free)
	a.play()

# выстрел: луч, трассер, след от пули
func shoot(from: Vector3, dir: Vector3, shooter: CollisionObject3D, damage: float, muzzle: Vector3):
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 120, 7, [shooter.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.position if hit else from + dir * 120
	var length := muzzle.distance_to(end)
	if length > 1.0:
		var glow := mat(Color(1, 0.8, 0.4))
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var tr := box((muzzle + end) / 2, Vector3(0.008, 0.008, length), glow, false)
		tr.look_at(end)
		get_tree().create_timer(0.04).timeout.connect(tr.queue_free)
	if not hit:
		return
	var c = hit.collider
	if c.has_method("damage"):
		if "team" in shooter and c.team == shooter.team:
			return # по своим урона нет
		var head: bool = hit.position.y - c.global_position.y > 1.5
		hurt(c, damage * (4.0 if head else 1.0), end, dir, shooter)
		_puff(end, hit.normal, Color(0.35, 0.02, 0.02))
	elif c is RigidBody3D:
		c.apply_impulse(dir * damage * 0.1, end - c.global_position)
		_puff(end, hit.normal, Color(0.35, 0.02, 0.02))
	else:
		_puff(end, hit.normal, Color(0.6, 0.45, 0.35))
		if end.y - Terrain.height(end.x, end.z) < 0.3:
			snow.stamp(end, 0.18, 1.0)
		else:
			var h := box(end + hit.normal * 0.005, Vector3.ONE * 0.035, mat(Color(0.03, 0.03, 0.03)), false)
			get_tree().create_timer(20).timeout.connect(h.queue_free)
		if c.is_in_group("target"):
			var t: Node3D = c.get_parent()
			var tw := create_tween()
			tw.tween_property(t, "rotation:x", -0.5, 0.06)
			tw.tween_property(t, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC)

func _puff(pos: Vector3, normal: Vector3, color: Color):
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.02
	m.material = mat(color)
	p.mesh = m
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 20
	p.lifetime = 0.5
	p.direction = normal
	p.spread = 45
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	add_child(p)
	p.position = pos
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

# урон с наградой игроку за убийство
func hurt(victim, amount: float, point: Vector3, dir: Vector3, attacker):
	var alive: bool = victim.hp > 0
	victim.damage(amount, point, dir)
	if alive and victim.hp <= 0 and attacker == player and victim.team != player.team:
		player.money += 600

func explode(pos: Vector3, attacker, team: int):
	var space := get_world_3d().direct_space_state
	for p in get_tree().get_nodes_in_group("fighters"):
		if p.hp <= 0 or (p.team == team and p != attacker):
			continue
		var chest: Vector3 = p.global_position + Vector3.UP * 0.9
		var d := pos.distance_to(chest)
		if d > Grenade.RADIUS:
			continue
		# стены и холмики защищают от осколков
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.3, chest, 1)
		if space.intersect_ray(q):
			continue
		var dir := (chest - pos).normalized() + Vector3.UP * 0.6
		hurt(p, 160.0 * (1.0 - d / Grenade.RADIUS), chest, dir.normalized(), attacker if is_instance_valid(attacker) else null)
	# тела и магазины разлетаются
	var sphere := SphereShape3D.new()
	sphere.radius = 4.0
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = sphere
	sq.transform.origin = pos
	sq.collision_mask = 4
	for h in space.intersect_shape(sq, 48):
		var b = h.collider
		if b is RigidBody3D and not b.is_in_group("grenades"):
			b.apply_central_impulse(((b.global_position - pos).normalized() + Vector3.UP) * 6.0 * b.mass)
	if pos.y - Terrain.height(pos.x, pos.z) < 0.6:
		snow.stamp(pos, 1.1, 1.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 12
	light.omni_range = 12
	add_child(light)
	light.position = pos + Vector3.UP * 0.4
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.25)
	tw.tween_callback(light.queue_free)
	_burst(pos, 40, 0.05, Color(1.0, 0.55, 0.15), 9.0, 0.3, true)
	_burst(pos, 60, 0.06, Color(0.18, 0.15, 0.12), 6.0, 1.0, false)
	_burst(pos, 50, 0.1, Color(0.85, 0.87, 0.9), 4.0, 0.9, false)
	play_shot(pos, 14, 0.35)
	play_shot(pos, 8, 0.55)
	if is_instance_valid(player):
		player.shake_from(pos)

func _burst(pos: Vector3, count: int, size: float, color: Color, speed: float, life: float, glow: bool):
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * size
	var skin := mat(color)
	if glow:
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = skin
	p.mesh = m
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 85
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	add_child(p)
	p.position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)

func smoke(pos: Vector3):
	var cloud := [pos + Vector3.UP * 1.0, Time.get_ticks_msec() + 12000]
	smoke_clouds.append(cloud)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var skin := mat(Color(0.55, 0.57, 0.6, 0.85))
	skin.albedo_texture = tex
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	q.material = skin
	var p := CPUParticles3D.new()
	p.mesh = q
	p.amount = 90
	p.lifetime = 4.0
	p.preprocess = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.7
	p.direction = Vector3.UP
	p.spread = 80
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.35
	p.gravity = Vector3.ZERO
	add_child(p)
	p.position = cloud[0]
	get_tree().create_timer(10.0).timeout.connect(func(): p.emitting = false)
	get_tree().create_timer(14.0).timeout.connect(func():
		p.queue_free()
		smoke_clouds.erase(cloud))

# закрывает ли дым линию взгляда
func in_smoke(a: Vector3, b: Vector3) -> bool:
	for c in smoke_clouds:
		if Time.get_ticks_msec() < c[1] and Geometry3D.get_closest_point_to_segment(c[0], a, b).distance_to(c[0]) < 2.2:
			return true
	return false

# сетка для ботов строится один раз, когда физика уже знает о стенах
func get_nav() -> AStar3D:
	if not nav_built:
		nav_built = true
		nav = preload("res://nav.gd").build(get_world_3d().direct_space_state)
	return nav
