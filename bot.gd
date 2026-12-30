extends CharacterBody3D
# Бот: путь по сетке, укрытия, преследование, помощь союзникам, уход от гранат

const Human = preload("res://human.gd")
const Ragdoll = preload("res://ragdoll.gd")
const M = preload("res://mesh.gd")
const Config = preload("res://config.gd")
const Grenade = preload("res://grenade.gd")
const Terrain = preload("res://terrain.gd")
const MAG := 30

var game
var team := 0
var hp := 100.0
var model: Node3D
var spawn: Vector3
var shape: CollisionShape3D
var weapon: String
var mark: Label3D

var mode := "roam" # roam, fight, cover, hunt, flee
var target = null
var last_seen := Vector3.ZERO
var memory := 0.0    # сколько ещё помнит, где был враг
var path: Array = []
var see_time := 0.0
var cooldown := 0.0
var think := 0.0
var goal_t := 0.0
var cover_t := 0.0
var strafe := 1.0
var strafe_t := 0.0
var crouch := 0.0
var want_crouch := false
var burst := 0
var ammo := MAG
var reload_t := 0.0
var frags := 1
var phase := 0.0
var last_step := Vector3.ZERO
var stuck_t := 0.0
var stuck_at := Vector3.ZERO

func _ready():
	add_to_group("fighters")
	collision_layer = 2
	collision_mask = 3
	shape = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.3
	c.height = 1.8
	shape.shape = c
	shape.position.y = 0.9
	add_child(shape)
	if team == game.player.team: # метка над союзником
		mark = Label3D.new()
		mark.text = "▼"
		mark.modulate = Config.COLORS[team]
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.position.y = 2.15
		mark.pixel_size = 0.005
		add_child(mark)
	_respawn()

func _respawn():
	position = spawn
	velocity = Vector3.ZERO
	rotation.y = 0.0 if team == 0 else PI
	weapon = ["ak", "m4"].pick_random()
	model = Human.soldier(weapon)
	add_child(model)
	_team_colors()
	hp = 100
	ammo = MAG
	reload_t = 0.0
	frags = 1
	see_time = 0
	memory = 0
	target = null
	mode = "roam"
	path = []
	crouch = 0.0
	want_crouch = false
	goal_t = randf_range(0.2, 2.5) # выходят не все сразу
	shape.disabled = false
	if mark:
		mark.visible = true

# цветные повязки и полоса на шлеме
func _team_colors():
	var parts: Dictionary = model.get_meta("parts")
	var m := M.mat(Config.COLORS[team], 0.7)
	for side in ["l", "r"]:
		M.add(parts["uarm_" + side], M.loft([[-0.16, 0.068, 0.068, 0.0], [-0.07, 0.072, 0.072, 0.0]]), m)
	M.add(parts.head, M.loft([[0.19, 0.114, 0.131, 0.004], [0.225, 0.107, 0.123, 0.005]], 20), m)
	M.add(parts.torso, M.block(0.09, 0.05, 0.015), m, Vector3(0.07, 0.31, -0.178))

# ---------- зрение ----------

func _eye() -> Vector3:
	return global_position + Vector3.UP * (1.6 - 0.5 * crouch)

func _point_of(p) -> Vector3:
	# игрока ищем там, где сейчас камера: учитываются присед и выглядывание
	if p == game.player:
		return p.cam.global_position + Vector3.DOWN * 0.2
	return p.global_position + Vector3.UP * (1.25 - 0.45 * p.crouch)

func _visible(p) -> bool:
	var eye := _eye()
	var point := _point_of(p)
	var to := point - eye
	if to.length() > 38 or (p != target and memory <= 0 and (-global_basis.z).angle_to(to) > 1.5 and to.length() > 4.0):
		return false
	if game.in_smoke(eye, point):
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, point, 3, [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or h.collider == p

# ближайший видимый противник
func _find_target():
	var best = null
	for p in get_tree().get_nodes_in_group("fighters"):
		if p.team != team and p.hp > 0 and _visible(p):
			if best == null or position.distance_to(p.position) < position.distance_to(best.position):
				best = p
	return best

# услышал от союзника или получил пулю
func alert(at: Vector3):
	if hp <= 0 or target:
		return
	last_seen = at
	memory = 7.0
	if mode == "roam":
		mode = "hunt"
		_go(at)

# ---------- движение ----------

func _go(to: Vector3):
	var nav: AStar3D = game.get_nav()
	path = Array(nav.get_point_path(nav.get_closest_point(position), nav.get_closest_point(to), true))
	if path.size() > 1:
		path.pop_front()
	goal_t = 12.0

# точка патруля: чаще в сторону чужой базы и разными флангами
func _roam():
	var enemy_side := -1.0 if team == 0 else 1.0
	var z := enemy_side * randf_range(-6.0, 20.0)
	_go(Vector3(randf_range(-21, 21), 0, z))

# ближайшая точка, которую враг не видит
func _find_cover(threat: Vector3) -> bool:
	var nav: AStar3D = game.get_nav()
	var space := get_world_3d().direct_space_state
	var spots := []
	for n in 60:
		var at := position + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
		var p := nav.get_point_position(nav.get_closest_point(at))
		if p.distance_to(threat) > 4.0:
			spots.append(p)
	spots.sort_custom(func(a, b): return position.distance_squared_to(a) < position.distance_squared_to(b))
	for p in spots:
		var q := PhysicsRayQueryParameters3D.create(threat + Vector3.UP * 1.5, p + Vector3.UP * 1.05, 1)
		if space.intersect_ray(q):
			mode = "cover"
			cover_t = randf_range(1.2, 3.0)
			_go(p)
			return true
	return false

func _flee_grenade() -> bool:
	for g in get_tree().get_nodes_in_group("grenades"):
		if g.smoke or (g.team == team and g.owner_body != self) or g.global_position.distance_to(global_position) > 6.0:
			continue
		if mode != "flee":
			mode = "flee"
			var away: Vector3 = global_position - g.global_position
			away.y = 0
			_go(position + away.normalized() * 8.0)
		return true
	return false

# ---------- решения (5 раз в секунду) ----------

func _decide():
	if _flee_grenade():
		return
	if mode == "flee":
		mode = "roam"
	var found = _find_target()
	if found != target:
		see_time = 0.0
	target = found
	if target:
		last_seen = target.global_position
		memory = 7.0
		for p in get_tree().get_nodes_in_group("fighters"):
			if p != self and p != game.player and p.team == team and p.position.distance_to(position) < 18:
				p.alert(last_seen)
		if mode != "cover":
			if (hp < 55 or ammo < 6) and _find_cover(last_seen):
				return
			mode = "fight"
	elif mode == "fight":
		mode = "hunt"
		_go(last_seen)
	if mode != "cover" and not target and ammo < MAG / 3 and reload_t <= 0:
		reload_t = 2.3
	if mode == "hunt":
		_try_grenade()
		if memory <= 0 or position.distance_to(last_seen) < 2.0:
			mode = "roam"
			path = []
	if mode == "roam" and path.is_empty() and goal_t <= 0:
		_roam()

func _physics_process(delta):
	if hp <= 0:
		return
	cooldown -= delta
	think -= delta
	goal_t -= delta
	memory -= delta
	strafe_t -= delta
	if reload_t > 0:
		reload_t -= delta
		if reload_t <= 0:
			ammo = MAG
	if think <= 0:
		think = 0.2
		_decide()

	var dir := Vector3.ZERO
	var speed := 2.1
	want_crouch = false
	# следующая точка пути
	if not path.is_empty():
		var to: Vector3 = path[0] - global_position
		to.y = 0
		if to.length() < 0.5:
			path.pop_front()
		else:
			dir = to.normalized()

	if mode == "flee":
		speed = 3.8
	elif mode == "cover":
		speed = 3.4
		if path.is_empty(): # добежал: присесть, перезарядиться, переждать
			want_crouch = true
			cover_t -= delta
			if ammo < MAG and reload_t <= 0:
				reload_t = 2.3
			if cover_t <= 0 and reload_t <= 0:
				mode = "hunt"
				hp = minf(100.0, hp + 25.0)
				_go(last_seen)
	elif mode == "hunt":
		speed = 2.8
		if path.is_empty():
			mode = "roam"

	if target and is_instance_valid(target) and target.hp > 0 and mode != "flee":
		see_time += delta
		var to: Vector3 = target.global_position - global_position
		if mode == "fight": # стрейф и удержание дистанции
			path = []
			if strafe_t <= 0:
				strafe_t = randf_range(0.5, 1.4)
				strafe = [-1.0, 0.0, 1.0].pick_random()
			var fwd := Vector3(to.x, 0, to.z).normalized()
			dir = fwd.cross(Vector3.UP) * strafe
			if to.length() > 16:
				dir += fwd
			elif to.length() < 6:
				dir -= fwd
			dir = dir.limit_length()
			speed = 1.7
			want_crouch = strafe == 0.0 and to.length() > 10
		if see_time > [0.8, 0.45, 0.22][Config.difficulty] and cooldown <= 0 and reload_t <= 0: # время реакции
			_fire()

	# не слипаться друг с другом
	for p in get_tree().get_nodes_in_group("fighters"):
		if p != self and p.hp > 0 and p.global_position.distance_squared_to(global_position) < 1.0:
			var away: Vector3 = global_position - p.global_position
			dir += Vector3(away.x, 0, away.z).normalized() * 0.5

	var look: Vector3 = (target.global_position - global_position) if target and is_instance_valid(target) else (last_seen - global_position if mode == "cover" else dir)
	if Vector2(look.x, look.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), delta * 9)
	dir = dir.limit_length()
	crouch = move_toward(crouch, 1.0 if want_crouch else 0.0, delta * 4.0)
	if crouch > 0.5:
		speed = minf(speed, 1.2)
	var cap: CapsuleShape3D = shape.shape
	cap.height = lerpf(1.8, 1.25, crouch)
	shape.position.y = cap.height / 2
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y -= 9.8 * delta
	move_and_slide()

	# застрял - новый маршрут
	stuck_t += delta
	if stuck_t > 1.5:
		if not path.is_empty() and global_position.distance_to(stuck_at) < 0.5:
			position += Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25))
			path = []
			goal_t = 0.0
			mode = "roam"
		stuck_t = 0.0
		stuck_at = global_position

	var moving := Vector2(velocity.x, velocity.z).length()
	phase += delta * moving * 3.2
	Human.walk(model, phase, clampf(moving / 2.0, 0.0, 1.3), crouch)
	if global_position.y - Terrain.height(global_position.x, global_position.z) < 0.5 and global_position.distance_to(last_step) > 0.15:
		game.snow.stamp(global_position, 0.24, 0.9)
		last_step = global_position

# изредка кинуть гранату навесом туда, где прятался враг
func _try_grenade():
	if frags <= 0 or Config.difficulty == 0 or memory > 6.0 or memory < 2.0 or randf() > 0.06:
		return
	var to := last_seen - global_position
	if to.length() < 9.0 or to.length() > 19.0:
		return
	for p in get_tree().get_nodes_in_group("fighters"):
		if p.team == team and p.position.distance_to(last_seen) < 6.0:
			return
	var from := global_position + Vector3.UP * 1.8
	var t := to.length() / 9.0 # высокий навес, чтобы перелететь машины
	var vel: Vector3 = (last_seen - from) / t + Vector3.UP * 4.9 * t
	var q := PhysicsRayQueryParameters3D.create(from, from + vel.normalized() * 3.0, 1)
	if get_world_3d().direct_space_state.intersect_ray(q):
		return # кинул бы в стену
	frags -= 1
	Grenade.spawn(game, self, from, vel, false)

func _fire():
	var muzzle := to_global(Vector3(0.085, 1.34 - 0.42 * crouch, -0.98))
	var eye := _eye() + Vector3.DOWN * 0.1
	var point := _point_of(target) + Vector3.DOWN * 0.2
	var dist := eye.distance_to(point)
	var dir := (point - eye).normalized()
	var miss: float = [0.055, 0.032, 0.017][Config.difficulty]
	if Vector2(velocity.x, velocity.z).length() > 0.5:
		miss *= 1.35 # на ходу точность хуже
	miss *= lerpf(1.0, 0.75, crouch)
	dir += Vector3(randfn(0, miss), randfn(0, miss), randfn(0, miss))
	game.shoot(eye, dir.normalized(), self, 9.0 if target == game.player else 16.0, muzzle)
	game.play_shot(muzzle, -4, 1.2 if weapon == "m4" else 1.0)
	ammo -= 1
	burst += 1
	cooldown = 0.11
	if ammo <= 0:
		reload_t = 2.3
		if target:
			_find_cover(last_seen)
	if burst >= (7 if dist < 9 else (4 if dist < 18 else 2)):
		burst = 0
		cooldown = randf_range(0.35, 1.0)

func damage(amount: float, point: Vector3, dir: Vector3):
	if hp <= 0:
		return
	hp -= amount
	if hp > 0:
		var from := position - Vector3(dir.x, 0, dir.z).normalized() * 12.0
		if not target:
			rotation.y = atan2(dir.x, dir.z) # повернуться к стрелку
			alert(from)
		elif hp < 70 and mode != "cover" and randf() < 0.5:
			_find_cover(last_seen)
		return
	Config.score[1 - team] += 1
	if mark:
		mark.visible = false
	shape.set_deferred("disabled", true)
	var rag := Ragdoll.new()
	rag.game = game
	game.add_child(rag)
	rag.setup(model, velocity)
	rag.hit(point, dir * clampf(amount * 0.35, 10.0, 32.0))
	get_tree().create_timer(8.0).timeout.connect(_respawn)
