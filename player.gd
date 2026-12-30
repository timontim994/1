extends CharacterBody3D

const M = preload("res://mesh.gd")
const Guns = preload("res://guns.gd")
var game
const Config = preload("res://config.gd")
const Reload = preload("res://reload.gd")
const TouchControls = preload("res://touch_controls.gd")
var team := 0
var hand: Node3D
var dropped := false
var hp := 100.0
var slot := 0
var ammo := []
var reload_t := 0.0
var switch_t := 0.0
var cooldown := 0.0
var trigger := false
var cam: Camera3D
var gun: Node3D
var flash: OmniLight3D
var hud: Label
var scope: Control
var yaw := 0.0
var pitch := 0.0
var aim := Vector2.ZERO    # свободный ход оружия, как в боди-кам играх
var kick := 0.0
var bob := 0.0
var last_step := Vector3.ZERO
var foot := 1.0
var regen := 0.0
const Body = preload("res://body.gd")
var col: CollisionShape3D
var body: Node3D
var crouch := 0.0
var lean := 0.0
var look_yaw := 0.0
var look_pitch := 0.0
var land := 0.0
var time := 0.0
var was_floor := true
const Shop = preload("res://shop.gd")
const Grenade = preload("res://grenade.gd")
var kit := []
var frags := 0
var smokes := 0
var armor := 0.0
var money := 2000
var buy_t := 0.0
var shop: CanvasLayer
var quake := 0.0

# Мобильное управление
var touch_ui
var touch_fire := false
var touch_ads := false
var touch_crouch := false
var touch_lean := 0.0
var touch_jump_queued := false
var touch_reload_queued := false

func _ready():
	add_to_group("fighters")
	collision_layer = 2
	collision_mask = 3
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.3
	c.height = 1.8
	cs.shape = c
	cs.position.y = 0.9
	add_child(cs)
	col = cs
	body = Body.create(self)
	cam = Camera3D.new()
	cam.position.y = 1.5
	cam.fov = 92
	cam.near = 0.03
	add_child(cam)
	cam.current = true
	for w in Guns.DATA:
		ammo.append(w.mag)
	flash = OmniLight3D.new()
	flash.light_color = Color(1, 0.7, 0.35)
	flash.light_energy = 3
	flash.omni_range = 7
	flash.visible = false
	cam.add_child(flash)
	_equip(0)
	_make_screen()
	_make_touch_ui()
	if not _is_mobile():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _make_touch_ui():
	touch_ui = TouchControls.new()
	touch_ui.player = self
	add_child(touch_ui)
	touch_ui.look_delta.connect(func(rel: Vector2):
		if shop or hp <= 0:
			return
		var d: Vector2 = rel * 0.0042 * Config.sens * (cam.fov / 92.0)
		aim -= d
		var lim := Vector2(0.01, 0.01) if touch_ads else Vector2(0.22, 0.14)
		var over := aim - aim.clamp(-lim, lim)
		aim -= over
		yaw += over.x
		pitch = clampf(pitch + over.y, -1.3, 1.3))
	touch_ui.fire_changed.connect(func(p: bool): touch_fire = p)
	touch_ui.ads_toggled.connect(func(en: bool): touch_ads = en)
	touch_ui.jump_pressed.connect(func(): touch_jump_queued = true)
	touch_ui.crouch_toggled.connect(func(): touch_crouch = not touch_crouch)
	touch_ui.lean_changed.connect(func(v: float): touch_lean = v)
	touch_ui.reload_pressed.connect(func(): touch_reload_queued = true)
	touch_ui.frag_pressed.connect(func(): _throw(false))
	touch_ui.smoke_pressed.connect(func(): _throw(true))
	touch_ui.swap_pressed.connect(func():
		if not shop and hp > 0 and kit.size() > 1:
			_equip(kit[posmod(kit.find(slot) + 1, kit.size())]))
	touch_ui.shop_pressed.connect(func():
		if shop:
			close_shop()
		else:
			open_shop())
	touch_ui.menu_pressed.connect(func():
		Config.started = false
		get_tree().reload_current_scene.call_deferred())

func _equip(i: int):
	slot = i
	if gun:
		gun.queue_free()
	var d: Dictionary = Guns.DATA[slot]
	gun = Guns.build(d.id)
	cam.add_child(gun)
	gun.position = Vector3(0.15, -0.5, -0.45)
	var sleeve := M.textured("camo", [Color(0.12, 0.13, 0.08), Color(0.24, 0.27, 0.17), Color(0.36, 0.33, 0.23), Color(0.19, 0.15, 0.1)], 0.045, Vector3(2.2, 2.2, 2.2))
	Guns.glove(gun, d.grip)
	M.limb(gun, Vector3(0.17, -0.27, 0.45), d.grip + Vector3(0.02, -0.03, 0.04), 0.062, 0.05, 0.032, sleeve)
	# левая рука отдельно - она двигается при перезарядке
	hand = Node3D.new()
	gun.add_child(hand)
	Guns.glove(hand, d.fore)
	M.limb(hand, Vector3(-0.3, -0.3, 0.3), d.fore + Vector3(-0.03, -0.035, 0.03), 0.062, 0.05, 0.032, sleeve)
	var shell := M.add(hand, M.loft([[-0.035, 0.011, 0.011, 0.0], [0.035, 0.011, 0.011, 0.0]], 10), M.mat(Color(0.7, 0.05, 0.03), 0.4), d.fore + Vector3(0.02, 0.055, 0))
	shell.name = "shell"
	shell.rotation.x = PI / 2
	shell.visible = false
	reload_t = 0.0
	switch_t = 0.35

func _make_screen():
	var layer := CanvasLayer.new()
	add_child(layer)
	scope = Control.new()
	scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope.visible = false
	scope.draw.connect(func():
		var s := scope.size
		var c := s / 2
		var r := s.y * 0.42
		scope.draw_arc(c, r + s.x / 2, 0, TAU, 96, Color.BLACK, s.x)
		scope.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color.BLACK, 1.5)
		scope.draw_line(c - Vector2(0, r), c + Vector2(0, r), Color.BLACK, 1.5)
		scope.draw_circle(c, 2.5, Color.RED))
	layer.add_child(scope)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://bodycam.gdshader")
	rect.material = m
	layer.add_child(rect)
	hud = Label.new()
	hud.position = Vector2(30, 24)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_constant_override("outline_size", 5)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(hud)

func _unhandled_input(e):
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _is_mobile():
		var d: Vector2 = e.relative * 0.0022 * Config.sens * (cam.fov / 92.0)
		aim -= d
		var lim := Vector2(0.01, 0.01) if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else Vector2(0.22, 0.14)
		var over := aim - aim.clamp(-lim, lim)
		aim -= over
		yaw += over.x
		pitch = clampf(pitch + over.y, -1.3, 1.3)
	if e is InputEventKey and e.pressed:
		if e.physical_keycode == KEY_B:
			if shop:
				close_shop()
			else:
				open_shop()
		if e.physical_keycode == KEY_ESCAPE and shop:
			close_shop()
			return
		if e.physical_keycode == KEY_ESCAPE:
			Config.started = false
			get_tree().reload_current_scene.call_deferred()
		var n: int = e.physical_keycode - KEY_1
		if n >= 0 and n < kit.size() and kit[n] != slot and not shop and hp > 0:
			_equip(kit[n])
		if e.physical_keycode == KEY_G and not e.echo:
			_throw(false)
		if e.physical_keycode == KEY_H and not e.echo:
			_throw(true)
	if e is InputEventMouseButton and e.pressed and not shop and not _is_mobile():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_equip(kit[posmod(kit.find(slot) - 1, kit.size())])
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_equip(kit[posmod(kit.find(slot) + 1, kit.size())])

func apply_class(i: int):
	Config.role = i
	var c: Dictionary = Shop.CLASSES[i]
	kit = c.guns.duplicate()
	frags = c.frag
	smokes = c.smoke
	armor = c.armor
	_equip(kit[0])

func add_gun(i: int):
	kit.append(i)
	ammo[i] = Guns.DATA[i].mag
	_equip(i)

func open_shop():
	if shop or hp <= 0 or buy_t <= 0:
		return
	shop = Shop.new()
	shop.player = self
	add_child(shop)
	hud.visible = false
	if touch_ui:
		touch_ui.reset_state()
		touch_ui.visible = false

func close_shop():
	if not shop:
		return
	shop.queue_free()
	shop = null
	hud.visible = hp > 0
	if touch_ui:
		touch_ui.visible = hp > 0
	if not _is_mobile():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _throw(is_smoke: bool):
	if hp <= 0 or shop or switch_t > 0 or reload_t > 0 or (smokes if is_smoke else frags) <= 0:
		return
	if is_smoke:
		smokes -= 1
	else:
		frags -= 1
	buy_t = 0.0
	switch_t = 0.6
	var dir := -cam.global_basis.z
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 0.6, 1)
	if not get_world_3d().direct_space_state.intersect_ray(q):
		from += dir * 0.5
	Grenade.spawn(game, self, from, dir * 13.0 + Vector3.UP * 2.5 + velocity * 0.5, is_smoke)

func shake_from(pos: Vector3):
	quake = maxf(quake, clampf(1.0 - global_position.distance_to(pos) / 18.0, 0.0, 1.0))

func _key(k) -> float:
	if shop:
		return 0.0
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0

func _physics_process(delta):
	if hp <= 0:
		gun.visible = false
		scope.visible = false
		velocity = Vector3(0, velocity.y - 9.8 * delta, 0)
		move_and_slide()
		return
	time += delta
	buy_t = maxf(0.0, buy_t - delta)
	if shop and buy_t <= 0:
		close_shop()
	var d: Dictionary = Guns.DATA[slot]
	var ads := ((Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not _is_mobile()) or touch_ads) and reload_t == 0 and switch_t == 0

	# приседание (Ctrl, C или кнопка C на телефоне); встать нельзя, если над головой потолок
	var cap: CapsuleShape3D = col.shape
	var want_crouch := (_key(KEY_CTRL) + _key(KEY_C) > 0) or touch_crouch
	if not want_crouch and crouch > 0.05 and test_move(global_transform, Vector3.UP * (1.8 - cap.height)):
		want_crouch = true
	crouch = move_toward(crouch, 1.0 if want_crouch else 0.0, delta * 2.8)

	# выглядывание (Q / E), сквозь стену не высунуться
	var want_lean := clampf((_key(KEY_E) - _key(KEY_Q)) + touch_lean, -1.0, 1.0)
	if want_lean != 0:
		var from := global_position + Vector3.UP * (1.5 - 0.5 * crouch)
		var q := PhysicsRayQueryParameters3D.create(from, from + Basis(Vector3.UP, yaw).x * want_lean * 0.65, 1)
		var wall := get_world_3d().direct_space_state.intersect_ray(q)
		if wall:
			want_lean *= clampf((from.distance_to(wall.position) - 0.25) / 0.4, 0.0, 1.0)
	lean = lerpf(lean, want_lean, delta * 7)
	cap.height = lerpf(1.8, 1.2, crouch)
	col.position = Vector3(lean * 0.22, cap.height / 2, 0)

	# тяжёлое движение: клавиатура + виртуальный стик
	var key_v := Vector2(_key(KEY_D) - _key(KEY_A), _key(KEY_S) - _key(KEY_W))
	var joy_v: Vector2 = touch_ui.move_vec if touch_ui and not shop else Vector2.ZERO
	var v := (key_v + joy_v).limit_length()
	var sprint := (_key(KEY_SHIFT) > 0 or joy_v.y < -0.82) and v.y < 0 and crouch < 0.2 and not ads
	var speed := 1.1 if ads or crouch > 0.5 else (3.6 if sprint else 2.0)
	speed *= Shop.CLASSES[Config.role].speed
	var wish := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y) * speed
	var accel := 3.2 if v != Vector2.ZERO else 5.0
	velocity.x = lerpf(velocity.x, wish.x, delta * accel)
	velocity.z = lerpf(velocity.z, wish.z, delta * accel)
	velocity.y -= 9.8 * delta
	var want_jump := (_key(KEY_SPACE) > 0) or touch_jump_queued
	touch_jump_queued = false
	if is_on_floor() and want_jump and crouch < 0.1 and land < 0.02:
		velocity.y = 2.9
	var fall := velocity.y
	move_and_slide()
	if is_on_floor() and not was_floor:
		land = clampf(-fall * 0.05, 0.0, 0.2) # удар при приземлении
	was_floor = is_on_floor()
	land = lerpf(land, 0.0, delta * 5)

	# следы: борозда от ног + глубокие отпечатки
	var flat := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and global_position.distance_to(last_step) > 0.32:
		var side := Basis(Vector3.UP, yaw).x * 0.13 * foot
		game.snow.stamp(global_position, 0.22, 0.65)
		game.snow.stamp(global_position + side, 0.16, 1.0)
		foot = -foot
		last_step = global_position

	# камера на груди: запаздывает за поворотом и качается от шагов
	look_yaw = lerp_angle(look_yaw, yaw, delta * 12)
	look_pitch = lerpf(look_pitch, pitch, delta * 12)
	var turn := clampf(wrapf(yaw - look_yaw, -PI, PI), -0.3, 0.3)
	bob += delta * flat * 3.1
	var amp := minf(flat / 3.6, 1.0)
	var soft := 0.35 if ads else 1.0
	var step := (absf(cos(bob)) - 0.65) * 0.095 * amp * soft
	var breath := sin(time * 1.7) * 0.007 * soft
	var shake := sin(time * 7.3) * sin(time * 3.1) * 0.004 * (1.0 + amp * 3.0) * soft
	kick = lerpf(kick, 0.0, delta * 9)
	quake = move_toward(quake, 0.0, delta * 1.4)
	shake += sin(time * 61.0) * sin(time * 23.0) * quake * 0.09
	rotation.y = look_yaw
	cam.position = Vector3(sin(bob) * 0.05 * amp * soft + lean * 0.38, 1.5 - 0.5 * crouch + step + breath - land, -maxf(0.0, -look_pitch) * 0.17)
	cam.rotation = Vector3(
		look_pitch + kick * 0.25 + sin(bob * 2.0) * 0.02 * amp * soft + breath * 0.6 + shake - land * 0.5,
		shake * 0.7,
		sin(bob) * 0.035 * amp * soft - v.x * 0.03 + turn * 0.4 - lean * 0.24)
	cam.fov = lerpf(cam.fov, d.fov if ads else (97.0 if sprint else 92.0), delta * 9)
	body.position = Vector3(lean * 0.1, 0, 0.0)
	Body.pose(body, bob, amp, crouch, lean)

	switch_t = maxf(0.0, switch_t - delta)
	if reload_t > 0:
		reload_t = maxf(0.0, reload_t - delta)
		if reload_t == 0:
			ammo[slot] = d.mag
	var pistol: bool = d.id == "glock"
	var home := Vector3(0.0, -d.sight, -0.42 if pistol else -0.34) if ads else Vector3(0.13, -0.19, -0.46)
	if switch_t > 0:
		home += Vector3(-0.03, -0.14, 0.05)
	elif reload_t > 0:
		home += Vector3(-0.07, 0.07, -0.05)
	var sway := Vector3(sin(bob) * 0.018, absf(cos(bob)) * 0.016, 0) * amp * (0.2 if ads else 1.0)
	gun.position = gun.position.lerp(home + sway + Vector3(0, 0, kick), delta * 10)
	gun.rotation = Vector3(aim.y + kick * 1.2, aim.x + turn * 0.5, turn * 0.3)
	Reload.update(self, d)
	scope.visible = ads and d.id == "svd" and cam.fov < 35
	gun.visible = not scope.visible
	scope.queue_redraw()

	cooldown -= delta
	flash.visible = cooldown > d.rate - 0.04
	var pc_lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _is_mobile()
	var lmb := pc_lmb or (touch_fire and not shop)
	var want_reload := (_key(KEY_R) > 0) or touch_reload_queued
	touch_reload_queued = false
	if hp > 0:
		if (want_reload or (lmb and ammo[slot] == 0)) and ammo[slot] < d.mag and reload_t == 0:
			reload_t = d.reload
		if lmb and (d.auto or not trigger) and cooldown <= 0 and reload_t == 0 and switch_t == 0 and ammo[slot] > 0:
			_fire(ads)
	trigger = lmb
	regen += delta
	if regen > 5 and hp > 0:
		hp = minf(100, hp + delta * Shop.CLASSES[Config.role].regen)
	var t := Time.get_datetime_string_from_system(false, true)
	hud.text = "● REC  %s  CAM-01
HP %d   БРОНЯ %d   $%d
[%d] %s  %d/%d%s
[G] граната %d   [H] дым %d
ТЫ ЗА: %s    СИНИЕ %d : %d КРАСНЫЕ" % [t, hp, armor, money, kit.find(slot) + 1, d.name, ammo[slot], d.mag, "   ПЕРЕЗАРЯДКА" if reload_t > 0 else "", frags, smokes, Config.NAMES[team], Config.score[0], Config.score[1]]
	if buy_t > 0:
		hud.text += "
[B] закупка  %d с" % ceili(buy_t)
	for g in get_tree().get_nodes_in_group("grenades"):
		if not g.smoke and (g.team != team or g.owner_body == self) and g.global_position.distance_to(global_position) < 8.0:
			hud.text += "
⚠ ГРАНАТА!"
			break

func _fire(ads: bool):
	var d: Dictionary = Guns.DATA[slot]
	cooldown = d.rate
	buy_t = 0.0 # начал стрелять - закупка закрыта
	ammo[slot] -= 1
	var muzzle := gun.to_global(Vector3(0, 0.008, d.muzzle))
	flash.global_position = muzzle
	var scoped: bool = d.id == "svd" and ads
	var spread: float = d.spread * (0.3 if ads and d.pellets == 1 else 1.0)
	for i in d.pellets:
		# при прицеливании пуля летит из камеры точно в центр
		var from := cam.global_position if ads else gun.global_position
		var fwd := -cam.global_basis.z if scoped else -gun.global_basis.z
		var dir := fwd + Vector3(randfn(0, spread), randfn(0, spread), randfn(0, spread))
		game.shoot(from, dir.normalized(), self, d.dmg, muzzle)
	game.play_shot(muzzle, 0, d.pitch)
	kick += d.kick
	aim += Vector2(randf_range(-0.25, 0.25), randf_range(0.15, 0.4)) * d.kick * (0.3 if ads else 1.0)
	pitch += d.kick * (0.12 if ads else 0.04)

func damage(amount: float, _point := Vector3.ZERO, _dir := Vector3.ZERO):
	if hp <= 0 or shop: # пока открыта закупка, урон не проходит
		return
	var blocked := minf(armor, amount * 0.5)
	armor -= blocked
	hp -= amount - blocked
	regen = 0
	kick += 0.09
	if hp <= 0:
		_die()

func _die():
	hp = 0
	close_shop()
	if touch_ui:
		touch_ui.reset_state()
		touch_ui.visible = false
	Config.score[1 - team] += 1
	body.visible = false
	hud.visible = false
	# камера заваливается в снег
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(cam, "position", Vector3(0.3, 0.42, 0), 0.7)
	tw.tween_property(cam, "rotation", Vector3(0.12, cam.rotation.y, -1.25), 0.7)
	var screen := preload("res://death.gd").new()
	screen.player = self
	add_child(screen)

func respawn():
	position = Config.spawn_point(team, 4)
	velocity = Vector3.ZERO
	yaw = 0.0 if team == 0 else PI
	look_yaw = yaw
	rotation.y = yaw
	pitch = 0.0
	look_pitch = 0.0
	crouch = 0.0
	touch_crouch = false
	touch_ads = false
	touch_lean = 0.0
	lean = 0.0
	land = 0.0
	hp = 100
	for i in ammo.size():
		ammo[i] = Guns.DATA[i].mag
	apply_class(Config.role)
	quake = 0.0
	buy_t = 20.0
	open_shop.call_deferred()
	reload_t = 0.0
	last_step = position
	body.visible = true
	gun.visible = true
	if touch_ui:
		touch_ui.reset_state()
		touch_ui.is_crouching = false
		touch_ui.is_ads = false
		touch_ui.visible = false # скроется на время магазина, покажется в close_shop()
	if hud:
		hud.visible = true
