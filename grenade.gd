extends RigidBody3D
# Гранаты: осколочная и дымовая

const M = preload("res://mesh.gd")
const Terrain = preload("res://terrain.gd")
const RADIUS := 7.5

var game
var owner_body
var team := 0
var smoke := false
var fuse := 3.0

static func spawn(g, thrower, from: Vector3, vel: Vector3, is_smoke: bool):
	var n = load("res://grenade.gd").new()
	n.game = g
	n.owner_body = thrower
	n.team = thrower.team
	n.smoke = is_smoke
	n.fuse = 2.0 if is_smoke else 3.0
	g.add_child(n)
	n.global_position = from
	n.linear_velocity = vel
	n.angular_velocity = Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 6))

func _ready():
	add_to_group("grenades")
	collision_layer = 4
	collision_mask = 9
	continuous_cd = true
	mass = 0.4
	linear_damp = 0.1
	angular_damp = 2.0
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.3
	pm.friction = 0.9
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.045
	cs.shape = s
	add_child(cs)
	var skin := M.mat(Color(0.3, 0.32, 0.34) if smoke else Color(0.11, 0.15, 0.07), 0.5, 0.4)
	M.add(self, M.loft([[-0.055, 0.02, 0.02, 0.0], [-0.035, 0.04, 0.04, 0.0], [0.03, 0.04, 0.04, 0.0], [0.05, 0.018, 0.018, 0.0]], 12), skin)
	M.add(self, M.block(0.02, 0.035, 0.02, 0.004), M.mat(Color(0.05, 0.05, 0.05), 0.4, 0.8), Vector3(0, 0.065, 0))

func _physics_process(delta):
	var p := global_position
	if p.y - Terrain.height(p.x, p.z) < 0.3 and linear_velocity.length() > 0.3:
		game.snow.stamp(p, 0.13, 0.95)
	fuse -= delta
	if fuse <= 0:
		if smoke:
			game.smoke(global_position)
		else:
			game.explode(global_position, owner_body, team)
		queue_free()
