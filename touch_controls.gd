extends CanvasLayer
# Сенсорное управление для Bodycam (Godot 4)
# Мультитач: левый стик (с авто-спринтом вверх), обзор пальцем справа, кнопки действий.

signal look_delta(delta: Vector2)
signal fire_changed(pressed: bool)
signal ads_toggled(enabled: bool)
signal jump_pressed()
signal crouch_toggled()
signal lean_changed(value: float)
signal reload_pressed()
signal frag_pressed()
signal smoke_pressed()
signal swap_pressed()
signal shop_pressed()
signal menu_pressed()

@export var joy_radius: float = 82.0
@export var knob_radius: float = 34.0
@export var deadzone: float = 0.14

var player
var move_vec: Vector2 = Vector2.ZERO
var is_firing: bool = false
var is_ads: bool = false
var is_crouching: bool = false
var lean_val: float = 0.0

var joy_touch_id: int = -1
var look_touch_id: int = -1
var joy_home: Vector2 = Vector2.ZERO
var joy_center: Vector2 = Vector2.ZERO
var joy_knob: Vector2 = Vector2.ZERO

var active_btns: Dictionary = {} # touch_id -> btn_dict
var buttons: Array[Dictionary] = []
var overlay: Control
var btn_scale: float = 1.0

func _ready() -> void:
	layer = 10
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_ui)
	add_child(overlay)
	_layout()
	get_viewport().size_changed.connect(_layout)

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0 or vp.y <= 0:
		return
	btn_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.72, 1.35)
	var r_joy := joy_radius * btn_scale
	joy_home = Vector2(maxf(r_joy + 42.0, vp.x * 0.13), vp.y - maxf(r_joy + 38.0, vp.y * 0.24))
	if joy_touch_id == -1:
		joy_center = joy_home
		joy_knob = joy_home

	var s := btn_scale
	buttons = [
		{"id": "fire",   "label": "FIRE", "pos": Vector2(vp.x - 115 * s, vp.y - 130 * s), "r": 58.0 * s, "col": Color(0.95, 0.22, 0.22, 0.55)},
		{"id": "ads",    "label": "ADS",  "pos": Vector2(vp.x - 238 * s, vp.y - 172 * s), "r": 40.0 * s, "col": Color(0.2, 0.65, 0.95, 0.48)},
		{"id": "jump",   "label": "JUMP", "pos": Vector2(vp.x - 95 * s,  vp.y - 262 * s), "r": 38.0 * s, "col": Color(0.85, 0.85, 0.85, 0.38)},
		{"id": "reload", "label": "R",    "pos": Vector2(vp.x - 212 * s, vp.y - 72 * s),  "r": 33.0 * s, "col": Color(0.95, 0.75, 0.2, 0.48)},
		{"id": "crouch", "label": "C",    "pos": Vector2(vp.x - 312 * s, vp.y - 98 * s),  "r": 33.0 * s, "col": Color(0.75, 0.75, 0.75, 0.4)},
		{"id": "frag",   "label": "G",    "pos": Vector2(vp.x - 312 * s, vp.y - 196 * s), "r": 31.0 * s, "col": Color(0.35, 0.85, 0.35, 0.48)},
		{"id": "smoke",  "label": "H",    "pos": Vector2(vp.x - 392 * s, vp.y - 150 * s), "r": 29.0 * s, "col": Color(0.6, 0.68, 0.78, 0.45)},
		{"id": "swap",   "label": "1/2",  "pos": Vector2(vp.x - 196 * s, vp.y - 270 * s), "r": 32.0 * s, "col": Color(0.88, 0.58, 0.22, 0.45)},
		{"id": "lean_l", "label": "Q",    "pos": Vector2(88 * s,         vp.y * 0.44),    "r": 31.0 * s, "col": Color(0.7, 0.7, 0.8, 0.36)},
		{"id": "lean_r", "label": "E",    "pos": Vector2(170 * s,        vp.y * 0.44),    "r": 31.0 * s, "col": Color(0.7, 0.7, 0.8, 0.36)},
		{"id": "shop",   "label": "BUY",  "pos": Vector2(vp.x - 148 * s, 54 * s),         "r": 32.0 * s, "col": Color(0.95, 0.65, 0.12, 0.55)},
		{"id": "menu",   "label": "ESC",  "pos": Vector2(vp.x - 62 * s,  54 * s),         "r": 28.0 * s, "col": Color(0.45, 0.45, 0.45, 0.48)},
	]
	overlay.queue_redraw()

func reset_state() -> void:
	joy_touch_id = -1
	look_touch_id = -1
	active_btns.clear()
	move_vec = Vector2.ZERO
	is_firing = false
	lean_val = 0.0
	joy_center = joy_home
	joy_knob = joy_home
	fire_changed.emit(false)
	lean_changed.emit(0.0)
	if overlay:
		overlay.queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		if t.pressed:
			# 1. Проверяем кнопки
			for b in buttons:
				if b.id == "shop" and player and player.buy_t <= 0:
					continue
				if t.position.distance_to(b.pos) <= b.r + 12.0 * btn_scale:
					active_btns[t.index] = b
					_on_btn(b.id, true)
					overlay.queue_redraw()
					return
			# 2. Левая часть экрана — виртуальный стик
			var vp_w := get_viewport().get_visible_rect().size.x
			if t.position.x < vp_w * 0.45 and joy_touch_id == -1:
				joy_touch_id = t.index
				joy_center = t.position
				_update_joy(t.position)
				return
			# 3. Правая часть экрана — обзор камерой
			if look_touch_id == -1:
				look_touch_id = t.index
		else:
			if active_btns.has(t.index):
				var b = active_btns[t.index]
				active_btns.erase(t.index)
				_on_btn(b.id, false)
				overlay.queue_redraw()
			elif t.index == joy_touch_id:
				joy_touch_id = -1
				move_vec = Vector2.ZERO
				joy_center = joy_home
				joy_knob = joy_home
				overlay.queue_redraw()
			elif t.index == look_touch_id:
				look_touch_id = -1
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == joy_touch_id:
			_update_joy(d.position)
		elif d.index == look_touch_id:
			look_delta.emit(d.relative)

func _update_joy(pos: Vector2) -> void:
	var r := joy_radius * btn_scale
	var off := pos - joy_center
	if off.length() > r:
		off = off.normalized() * r
	joy_knob = joy_center + off
	var raw := off / r
	if raw.length() < deadzone:
		move_vec = Vector2.ZERO
	else:
		move_vec = raw
	overlay.queue_redraw()

func _on_btn(id: String, pressed: bool) -> void:
	match id:
		"fire":
			is_firing = pressed
			fire_changed.emit(pressed)
		"ads":
			if pressed:
				is_ads = not is_ads
				ads_toggled.emit(is_ads)
		"jump":
			if pressed:
				jump_pressed.emit()
		"crouch":
			if pressed:
				is_crouching = not is_crouching
				crouch_toggled.emit()
		"lean_l":
			lean_val = -1.0 if pressed else (1.0 if _is_held("lean_r") else 0.0)
			lean_changed.emit(lean_val)
		"lean_r":
			lean_val = 1.0 if pressed else (-1.0 if _is_held("lean_l") else 0.0)
			lean_changed.emit(lean_val)
		"reload":
			if pressed:
				reload_pressed.emit()
		"frag":
			if pressed:
				frag_pressed.emit()
		"smoke":
			if pressed:
				smoke_pressed.emit()
		"swap":
			if pressed:
				swap_pressed.emit()
		"shop":
			if pressed:
				shop_pressed.emit()
		"menu":
			if pressed:
				menu_pressed.emit()

func _is_held(id: String) -> bool:
	for b in active_btns.values():
		if b.id == id:
			return true
	return false

func _process(_delta: float) -> void:
	if overlay:
		overlay.queue_redraw()

func _draw_ui() -> void:
	var r := joy_radius * btn_scale
	var kr := knob_radius * btn_scale
	# База стика
	overlay.draw_circle(joy_center, r, Color(1, 1, 1, 0.12))
	overlay.draw_arc(joy_center, r, 0, TAU, 36, Color(1, 1, 1, 0.35), 2.0)
	# Ручка стика
	overlay.draw_circle(joy_knob, kr, Color(1, 1, 1, 0.48))

	var font := ThemeDB.fallback_font
	var fsize := int(16 * btn_scale)
	for b in buttons:
		if b.id == "shop" and player and player.buy_t <= 0:
			continue
		var col: Color = b.col
		var active := _is_held(b.id)
		if (b.id == "ads" and is_ads) or (b.id == "crouch" and is_crouching):
			active = true
		if active:
			col.a = minf(0.92, col.a + 0.35)
		overlay.draw_circle(b.pos, b.r, col)
		overlay.draw_arc(b.pos, b.r, 0, TAU, 32, Color(1, 1, 1, 0.8 if active else 0.48), 2.0)

		var txt: String = b.label
		if b.id == "frag" and player:
			txt = "G %d" % player.frags
		elif b.id == "smoke" and player:
			txt = "H %d" % player.smokes
		elif b.id == "shop" and player:
			txt = "BUY %d" % ceili(player.buy_t)

		var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		overlay.draw_string(font, b.pos + Vector2(-ts.x * 0.5, ts.y * 0.28), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)
