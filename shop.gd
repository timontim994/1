extends CanvasLayer
# Меню закупки (B): классы и покупки

const Guns = preload("res://guns.gd")
const Config = preload("res://config.gd")

const CLASSES := [
	{name = "ШТУРМОВИК", info = "АК-74 + Glock, 2 гранаты, 1 дым", guns = [0, 2], frag = 2, smoke = 1, armor = 25, speed = 1.0, regen = 15.0},
	{name = "МЕДИК", info = "M4A1 + Glock, быстрое лечение, 2 дыма", guns = [1, 2], frag = 1, smoke = 2, armor = 0, speed = 1.05, regen = 40.0},
	{name = "ТАНК", info = "Remington + Glock, броня 100, медленный", guns = [3, 2], frag = 1, smoke = 0, armor = 100, speed = 0.88, regen = 15.0},
	{name = "СНАЙПЕР", info = "СВД + Glock, 1 граната, 1 дым", guns = [4, 2], frag = 1, smoke = 1, armor = 0, speed = 1.0, regen = 15.0},
	{name = "ПОДРЫВНИК", info = "M4A1 + Glock, 5 гранат", guns = [1, 2], frag = 5, smoke = 0, armor = 40, speed = 0.95, regen = 15.0},
]
const PRICES := [2500, 2900, 400, 1800, 4000] # по порядку оружия в guns.gd
const FRAG := 300
const SMOKE := 200
const ARMOR := 650

var player
var title: Label
var list: VBoxContainer
var classes: VBoxContainer
var buys := []

func _ready():
	layer = 3
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.025, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	classes = _column(row, "КЛАСС", 430)
	list = _column(row, "КУПИТЬ", 330)
	for i in CLASSES.size():
		var c: Dictionary = CLASSES[i]
		_button(classes, "%s\n%s" % [c.name, c.info], func(): player.apply_class(i)).set_meta("class", i)
	for i in Guns.DATA.size():
		_buy(Guns.DATA[i].name, PRICES[i], func(): return not i in player.kit, func(): player.add_gun(i))
	_buy("Граната", FRAG, func(): return player.frags < 5, func(): player.frags += 1)
	_buy("Дымовая", SMOKE, func(): return player.smokes < 3, func(): player.smokes += 1)
	_buy("Броня 100", ARMOR, func(): return player.armor < 100, func(): player.armor = 100.0)
	_button(box, "▶  В БОЙ  (B)", func(): player.close_shop())

func _column(parent: Node, text: String, width: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", 5)
	parent.add_child(v)
	var l := Label.new()
	l.text = text
	l.modulate = Color(1, 1, 1, 0.55)
	v.add_child(l)
	return v

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _buy(text: String, price: int, can: Callable, give: Callable):
	var b := _button(list, "%s   $%d" % [text, price], func():
		if player.money >= price and can.call():
			player.money -= price
			give.call())
	buys.append([b, price, can])

func _process(_delta):
	title.text = "ЗАКУПКА   $%d   осталось %d с\nГранаты %d   Дым %d   Броня %d" % [player.money, ceili(player.buy_t), player.frags, player.smokes, player.armor]
	for e in buys:
		e[0].disabled = player.money < e[1] or not e[2].call()
	for b in classes.get_children():
		if b.has_meta("class"):
			b.modulate = Color(1.0, 0.8, 0.35) if b.get_meta("class") == Config.role else Color.WHITE
