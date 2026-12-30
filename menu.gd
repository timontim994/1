extends CanvasLayer

const Config = preload("res://config.gd")
var game
var team_buttons := []

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var fx := ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://bodycam.gdshader")
	fx.material = sm
	add_child(fx)

	var panel := ColorRect.new()
	panel.color = Color(0.02, 0.02, 0.025, 0.82)
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_right = 470
	add_child(panel)
	var box := VBoxContainer.new()
	box.position = Vector2(48, 36)
	box.custom_minimum_size.x = 374
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)

	_label(box, "BODYCAM", 42, Color.WHITE)
	_label(box, "● REC   ПОЛИГОН «ЛЕСНОЙ»", 15, Color(0.95, 0.2, 0.15))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.25)
	line.custom_minimum_size.y = 1
	box.add_child(line)

	_label(box, "КАРТА", 14, Color(1, 1, 1, 0.55))
	var maps := OptionButton.new()
	for n in ["Полигон в лесу", "Заброшка с двором", "Перекрёсток в городе"]:
		maps.add_item(n)
	maps.selected = Config.map
	maps.item_selected.connect(func(i):
		Config.map = i
		get_tree().reload_current_scene.call_deferred())
	box.add_child(maps)

	_label(box, "КОМАНДА", 14, Color(1, 1, 1, 0.55))
	var row := HBoxContainer.new()
	box.add_child(row)
	for t in 2:
		var b := _button(row, Config.NAMES[t], Config.COLORS[t])
		b.toggle_mode = true
		b.button_pressed = Config.team == t
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick_team.bind(t))
		team_buttons.append(b)

	_slider(box, "Союзники", 0, 10, 1, Config.allies, func(v): Config.allies = int(v))
	_slider(box, "Враги", 1, 12, 1, Config.enemies, func(v): Config.enemies = int(v))
	_slider(box, "Чувствительность", 0.3, 2.5, 0.1, Config.sens, func(v): Config.sens = v)
	_label(box, "СЛОЖНОСТЬ", 14, Color(1, 1, 1, 0.55))
	var diff := OptionButton.new()
	for n in ["Легко", "Нормально", "Хардкор"]:
		diff.add_item(n)
	diff.selected = Config.difficulty
	diff.item_selected.connect(func(i): Config.difficulty = i)
	box.add_child(diff)

	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	box.add_child(gap)
	_button(box, "▶  НАЧАТЬ ОПЕРАЦИЮ", Color.WHITE).pressed.connect(func():
		Config.started = true
		Config.score = [0, 0]
		queue_free()
		game.start())
	_button(box, "ВЫХОД", Color(0.6, 0.6, 0.6)).pressed.connect(func(): get_tree().quit())

func _pick_team(t: int):
	Config.team = t
	for i in 2:
		team_buttons[i].button_pressed = i == t

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _style(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.border_width_left = 4
	s.set_content_margin_all(9)
	return s

func _button(parent: Node, text: String, accent: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.05), Color(accent, 0.45)))
	b.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.14), accent))
	b.add_theme_stylebox_override("pressed", _style(Color(accent, 0.4), accent))
	b.add_theme_stylebox_override("hover_pressed", _style(Color(accent, 0.5), accent))
	parent.add_child(b)
	return b

func _slider(parent: Node, title: String, lo: float, hi: float, step: float, value: float, changed: Callable):
	var l := _label(parent, "%s:  %s" % [title.to_upper(), str(value)], 14, Color(1, 1, 1, 0.75))
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.value_changed.connect(func(v):
		l.text = "%s:  %s" % [title.to_upper(), str(snappedf(v, step))]
		changed.call(v))
	parent.add_child(s)
