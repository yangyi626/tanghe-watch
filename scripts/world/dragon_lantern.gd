class_name TangheDragonLantern
extends Node3D
## One carried section of the dragon lantern: bamboo pole, glowing red paper body with gold trim,
## and a head or tail piece. Built from primitives (see docs/MODELING-BRIEF.md, item 1).
## Forward is -Z and the origin is on the ground under the carrier.

const SPACING := 1.6   # metres between carriers; body pieces stay shorter so neighbours meet
const HOLD_Y := 2.75   # height of the lantern body centre
const RED := "b3262a"
const DARK_RED := "7e1a1f"
const GOLD := "d8b46a"
const BAMBOO := "8a6d4a"
const IVORY := "f0e6c0"

var kind := "body"     # head | body | tail
var lit := false
var shells: Array[MeshInstance3D] = []   # glowing paper parts, swapped between dim and bright
var glow: OmniLight3D
var g: TangheGeometry
var dim_material: StandardMaterial3D
var bright_material: StandardMaterial3D

func build(section_kind: String) -> void:
	kind = section_kind
	g = TangheGeometry.new(self)
	dim_material = g.mat(RED, 0.9)
	bright_material = g.mat(RED, 2.6)
	_pole()
	match kind:
		"head": _head()
		"tail": _tail()
		_: _body()
	glow = OmniLight3D.new()
	glow.position = Vector3(0, HOLD_Y, 0)
	glow.light_color = Color("ffb27a")
	glow.omni_range = 5.5
	glow.omni_attenuation = 1.6
	add_child(glow)
	set_lit(false)

func set_lit(value: bool) -> void:
	lit = value
	for shell in shells:
		if is_instance_valid(shell):
			shell.material_override = bright_material if value else dim_material
	if glow != null:
		glow.light_energy = 2.6 if value else 1.2

func _shell(node: MeshInstance3D) -> MeshInstance3D:
	node.material_override = dim_material
	shells.append(node)
	return node

## Cylinder lying along Z. Bottom radius is the front end, top radius the rear end.
func _barrel(z: float, length: float, front_radius: float, rear_radius: float) -> void:
	var node := g.cyl(Vector3(0, HOLD_Y, z), front_radius, rear_radius, length, RED, 14)
	node.rotation.x = PI / 2.0
	_shell(node)

func _ring(z: float, radius: float) -> void:
	var ring := g.cyl(Vector3(0, HOLD_Y, z), radius + 0.02, radius + 0.02, 0.07, GOLD, 14)
	ring.rotation.x = PI / 2.0

func _pole() -> void:
	g.cyl(Vector3(0, 1.2, 0), 0.05, 0.04, 2.4, BAMBOO, 6)
	for y in [0.9, 1.6]:
		g.cyl(Vector3(0, y, 0), 0.06, 0.06, 0.05, "4a3a2a", 6)

func _scales(zs: Array, top_y: Array) -> void:
	for i in range(zs.size()):
		g.box(Vector3(0, top_y[i] + 0.06, zs[i]), Vector3(0.1, 0.14, 0.28), GOLD)

func _body() -> void:
	_barrel(0.0, 1.5, 0.42, 0.42)
	for z in [-0.72, -0.36, 0.0, 0.36, 0.72]:
		_ring(z, 0.42)
	_scales([-0.45, 0.0, 0.45], [HOLD_Y + 0.42, HOLD_Y + 0.42, HOLD_Y + 0.42])

func _tail() -> void:
	# Radius falls linearly from 0.42 at the front to 0.08 at the rear.
	_barrel(0.0, 1.4, 0.42, 0.08)
	for z in [-0.6, -0.2, 0.2]:
		_ring(z, 0.25 - 0.243 * z)
	_scales([-0.45, -0.05, 0.35], [HOLD_Y + 0.35, HOLD_Y + 0.26, HOLD_Y + 0.17])
	for sign in [-1, 1]:
		var fin := g.box(Vector3(0, HOLD_Y + sign * 0.2, 0.85), Vector3(0.05, 0.45, 0.4), GOLD)
		fin.rotation.x = sign * 0.5
	_shell(g.sphere(Vector3(0, HOLD_Y, 0.78), Vector3(0.2, 0.2, 0.2), RED))

## Head leads the chain: a short barrel body with the snout and jaw at the front (-Z).
func _head() -> void:
	_barrel(0.0, 1.0, 0.42, 0.42)
	_ring(-0.45, 0.42)
	_ring(0.45, 0.42)
	_shell(g.box(Vector3(0, HOLD_Y - 0.02, -0.95), Vector3(0.52, 0.42, 0.62), RED))
	g.box(Vector3(0, HOLD_Y + 0.22, -0.85), Vector3(0.56, 0.06, 0.66), GOLD)
	g.box(Vector3(0, HOLD_Y - 0.30, -0.9), Vector3(0.46, 0.08, 0.58), DARK_RED)
	for x in [-0.16, -0.05, 0.06, 0.17]:
		g.box(Vector3(x, HOLD_Y - 0.22, -1.2), Vector3(0.05, 0.1, 0.05), IVORY)
	for side in [-1, 1]:
		g.sphere(Vector3(side * 0.17, HOLD_Y + 0.1, -1.2), Vector3(0.11, 0.11, 0.11), "f4e6a8")
		g.sphere(Vector3(side * 0.18, HOLD_Y + 0.1, -1.26), Vector3(0.05, 0.05, 0.05), "1a1412")
		g.beam(Vector3(side * 0.22, HOLD_Y + 0.25, -0.55), Vector3(side * 0.42, HOLD_Y + 0.85, 0.05), 0.045, GOLD)
		g.beam(Vector3(side * 0.22, HOLD_Y - 0.1, -1.25), Vector3(side * 0.85, HOLD_Y - 0.4, -0.7), 0.012, IVORY, 4)
	for z in [-0.3, -0.05, 0.2, 0.45]:
		g.box(Vector3(0, HOLD_Y + 0.5, z), Vector3(0.08, 0.16, 0.18), GOLD)
