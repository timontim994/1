extends CanvasLayer
# Экран смерти: помехи и потеря сигнала (тап по экрану для возврата на телефоне)

var player
var t := 0.0
var mat: ShaderMaterial
var hint: Label
var tapped := false

const NOISE := """
shader_type canvas_item;
uniform float fade = 0.0;
void fragment() {
	float band = floor(UV.y * 90.0);
	float n = fract(sin(dot(floor(UV * vec2(320.0, 180.0)) + floor(TIME * 24.0), vec2(12.9898, 78.233))) * 43758.5453);
	float glitch = step(0.96, fract(sin(band * 7.31 + floor(TIME * 9.0)) * 991.7));
	vec3 c = vec3(0.09, 0.0, 0.0) + n * 0.13 + glitch * 0.18;
	float edge = smoothstep(0.2, 0.75, distance(UV, vec2(0.5)));
	COLOR = vec4(c * (1.0 - edge * 0.8), fade * 0.93);
}
"""

func _ready():
	layer = 2
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = NOISE
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	add_child(rect)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_label(box, "СИГНАЛ ПОТЕРЯН", 58, Color.WHITE)
	_label(box, "● БОДИ-КАМЕРА ОТКЛЮЧЕНА", 22, Color(0.95, 0.15, 0.1))
	hint = _label(box, "", 20, Color(1, 1, 1, 0.7))

func _input(e):
	if t > 2.0 and e is InputEventScreenTouch and e.pressed:
		tapped = true

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _process(delta):
	t += delta
	mat.set_shader_parameter("fade", clampf((t - 0.5) / 1.0, 0.0, 1.0))
	get_child(1).modulate.a = clampf((t - 1.0) / 0.8, 0.0, 1.0)
	if t > 2.0:
		hint.text = "ТАП / ПРОБЕЛ — вернуться в бой (%d)" % ceili(10.0 - t)
		if Input.is_physical_key_pressed(KEY_SPACE) or tapped or t >= 10.0:
			player.respawn()
			queue_free()
