extends Node3D

const CLIPS := [&"Wait", &"Speak", &"Tighten", &"LookDown", &"GlanceAside", &"Walk", &"SitDown", &"Sit", &"StandUp"]

@onready var camera: Camera3D = $Camera
@onready var animator: AnimationPlayer = $Character.find_child("AnimationPlayer", true, false)
var yaw := 0.0
var pitch := 0.03
var distance := 2.7
var height := 0.86

func _ready() -> void:
	animator.get_animation("Wait").loop_mode = Animation.LOOP_LINEAR
	animator.play("Wait")
	frame_character()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			yaw -= event.relative.x * 0.008
			pitch = clampf(pitch + event.relative.y * 0.008, -1.35, 1.35)
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			height = clampf(height + event.relative.y * distance * 0.0018, 0.05, 1.8)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(0.32, distance / 1.14)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(5.0, distance * 1.14)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var clip: StringName = CLIPS[event.keycode - KEY_1]
			animator.clear_queue()
			animator.play(clip, 0.12)
			animator.seek(0.0, true)
			if clip == &"SitDown":
				animator.queue("Sit")
			elif clip not in [&"Wait", &"Sit"]:
				animator.queue("Wait")
		match event.keycode:
			KEY_F:
				height = 1.51
				distance = 0.53
				pitch = 0.0
			KEY_H:
				height = 1.23
				distance = 0.72
				pitch = 0.04
			KEY_HOME:
				height = 0.86
				distance = 2.7
				yaw = 0.0
				pitch = 0.03
	frame_character()

func frame_character() -> void:
	var center := Vector3.UP * height
	var direction := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.position = center + distance * direction
	camera.look_at(center)
