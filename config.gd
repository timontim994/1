extends RefCounted

static var started := false
static var team := 0          # 0 - синие, 1 - красные
static var allies := 4
static var enemies := 5
static var difficulty := 1    # 0 легко, 1 норм, 2 хардкор
static var sens := 1.0
static var score := [0, 0]
static var role := 0          # класс из меню закупки
static var map := 0           # 0 - полигон, 1 - заброшка, 2 - город

const NAMES := ["СИНИЕ", "КРАСНЫЕ"]
const COLORS := [Color(0.1, 0.35, 1.0), Color(0.95, 0.08, 0.05)]

static func spawn_point(t: int, i: int) -> Vector3:
	var side := 1.0 if t == 0 else -1.0
	if map == 1: # внутри здания
		var xs := [-11.0, -9.0, -7.0, -2.5, -0.5, 1.5, 7.0, 9.0, 11.0]
		return Vector3(xs[i % 9], 0.1, side * (18.6 + (i % 2) * 1.4))
	if map == 2: # город: в конце улицы, за автобусом
		return Vector3(-5.4 + (i % 7) * 1.8, 0.1, side * (19.0 + (i / 7) * 1.2))
	return Vector3(-8.0 + (i % 9) * 1.9, 0.1, side * (16.0 + (i % 2) * 1.6))
