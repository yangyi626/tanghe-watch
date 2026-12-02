class_name TangheGateTower
extends Node3D
## Simplified Ming garrison gate tower (docs/MODELING-BRIEF.md, item 2): grey stone wall about 4 m high,
## a 3 m wide gate passage, a dark-red timber pavilion on top, merlons, and a torch on each side of the gate.
## The front faces +Z and the origin is the centre of the base on the ground.

const WIDTH := 9.0
const DEPTH := 2.4
const WALL_HEIGHT := 4.0
const GATE_WIDTH := 3.0
const GATE_HEIGHT := 3.0
const STONE := "727d77"
const STONE_DARK := "617172"
const STONE_LIGHT := "84928a"
const TIMBER := "79483c"
const TIMBER_DARK := "703c34"

var g: TangheGeometry

func build() -> void:
	g = TangheGeometry.new(self)
	_wall()
	_gate()
	_parapet()
	_pavilion()
	for side in [-1, 1]:
		_torch(side * 2.1)

func _wall() -> void:
	var pier := (WIDTH - GATE_WIDTH) * 0.5
	var pier_x := (GATE_WIDTH + pier) * 0.5
	for side in [-1, 1]:
		g.box(Vector3(side * pier_x, WALL_HEIGHT * 0.5, 0), Vector3(pier, WALL_HEIGHT, DEPTH), STONE, true)
		g.box(Vector3(side * pier_x, 0.15, 0.06), Vector3(pier + 0.3, 0.3, DEPTH + 0.2), STONE_DARK)
		for y in [1.4, 2.7]:
			g.box(Vector3(side * pier_x, y, DEPTH * 0.5 + 0.02), Vector3(pier + 0.02, 0.08, 0.04), STONE_LIGHT)
	# The stone above the passage; its underside is the top of the opening.
	g.box(Vector3(0, (GATE_HEIGHT + WALL_HEIGHT) * 0.5, 0), Vector3(GATE_WIDTH, WALL_HEIGHT - GATE_HEIGHT, DEPTH), STONE, true)

func _gate() -> void:
	var front := DEPTH * 0.5 + 0.04
	g.box(Vector3(0, GATE_HEIGHT - 0.12, front), Vector3(GATE_WIDTH + 0.34, 0.24, 0.12), TIMBER)
	for side in [-1, 1]:
		g.box(Vector3(side * (GATE_WIDTH * 0.5 + 0.08), GATE_HEIGHT * 0.5, front), Vector3(0.16, GATE_HEIGHT, 0.12), TIMBER)
	# Closed double doors fill the passage, so whatever stands behind it stays out of sight.
	for side in [-1, 1]:
		g.box(Vector3(side * GATE_WIDTH * 0.25, GATE_HEIGHT * 0.5 - 0.1, DEPTH * 0.5 - 0.35), Vector3(GATE_WIDTH * 0.5 - 0.04, GATE_HEIGHT - 0.2, 0.14), "5f4937")
		for y in [0.7, 1.5, 2.3]:
			g.box(Vector3(side * GATE_WIDTH * 0.25, y, DEPTH * 0.5 - 0.27), Vector3(GATE_WIDTH * 0.5 - 0.08, 0.1, 0.05), TIMBER)
		g.sphere(Vector3(side * 0.14, 1.4, DEPTH * 0.5 - 0.24), Vector3(0.1, 0.1, 0.06), "b39b68")
	# Plaque above the passage: the garrison's name.
	g.box(Vector3(0, 3.52, front + 0.02), Vector3(1.9, 0.52, 0.06), "302f30")
	g.label("宁村所", Vector3(0, 3.52, front + 0.07), 54, "d8b46a")

func _parapet() -> void:
	for side in [-1, 1]:
		var z: float = side * (DEPTH * 0.5 - 0.15)
		g.box(Vector3(0, WALL_HEIGHT + 0.12, z), Vector3(WIDTH, 0.24, 0.3), STONE_DARK)
		for i in range(10):
			g.box(Vector3(-4.05 + i * 0.9, WALL_HEIGHT + 0.44, z), Vector3(0.55, 0.4, 0.3), STONE_LIGHT)

func _pavilion() -> void:
	var floor_y := WALL_HEIGHT + 0.1
	var column_top := floor_y + 2.3
	g.box(Vector3(0, floor_y + 0.1, 0), Vector3(6.8, 0.2, 1.8), STONE_DARK)
	for x in [-3.0, -1.0, 1.0, 3.0]:
		for z in [-0.7, 0.7]:
			g.cyl(Vector3(x, floor_y + 1.25, z), 0.12, 0.11, 2.3, TIMBER_DARK, 8)
	g.box(Vector3(0, floor_y + 1.25, -0.7), Vector3(6.0, 2.1, 0.12), TIMBER_DARK)
	for side in [-1, 1]:
		g.box(Vector3(side * 3.0, floor_y + 1.25, 0), Vector3(0.12, 2.1, 1.4), TIMBER_DARK)
	for x in [-2.0, 0.0, 2.0]:
		g.lattice(Vector3(x, floor_y + 1.2, 0.68), 1.6, 1.3)
	for z in [-0.7, 0.7]:
		g.box(Vector3(0, column_top + 0.05, z), Vector3(6.5, 0.22, 0.22), TIMBER)
	g.roof(Vector3(0, column_top + 0.16, 0), 7.4, 3.0)

func _torch(x: float) -> void:
	var z := DEPTH * 0.5 + 0.3
	g.box(Vector3(x, 2.15, DEPTH * 0.5 + 0.12), Vector3(0.1, 0.1, 0.3), TIMBER)
	g.cyl(Vector3(x, 2.45, z), 0.04, 0.05, 0.6, "5f4937", 6)
	var flame := g.sphere(Vector3(x, 2.86, z), Vector3(0.2, 0.34, 0.2), "ed9a4b")
	flame.material_override = g.mat("ed9a4b", 2.2)
	var light := OmniLight3D.new()
	light.position = Vector3(x, 2.95, z + 0.25)
	light.light_color = Color("ffb066")
	light.light_energy = 2.0
	light.omni_range = 6.0
	light.omni_attenuation = 1.7
	add_child(light)
