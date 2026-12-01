class_name TangheSoundscape
extends Node
## Original rendered score/foley, layered by actual game state. Fully offline.

var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var effects: Array[AudioStreamPlayer] = []
var muted := false
var volume := 0.65
var scene_id := ""
var silent_backend := false
var speech_active := false
var dramatic_silence := false

func _ready() -> void:
	silent_backend = DisplayServer.get_name() == "headless"
	music = AudioStreamPlayer.new(); add_child(music)
	ambience = AudioStreamPlayer.new(); add_child(ambience)
	for i in range(5):
		var player := AudioStreamPlayer.new(); add_child(player); effects.append(player)

func configure(index: int) -> void:
	if silent_backend: return
	var id: String = ["palace", "road", "village", "watch", ""][index]
	if id == scene_id and ambience.playing: return
	scene_id = id
	music.stop()
	if not id.is_empty():
		var stream := load("res://assets/audio/" + id + ".ogg") as AudioStreamOggVorbis
		stream.loop = true; music.stream = stream; music.play()
	var ambient := load("res://assets/audio/" + ("sea_wind" if index in [1,2,3] else "room") + ".ogg") as AudioStreamOggVorbis
	ambient.loop = true; ambience.stream = ambient; ambience.play()
	apply_volume()

func cue(id: String, scale_db: float = 0.0) -> void:
	if muted or silent_backend: return
	for player in effects:
		if not player.playing:
			player.stream = load("res://assets/audio/" + id + ".wav")
			player.volume_db = linear_to_db(volume) + scale_db
			player.set_meta("scale_db",scale_db)
			player.play(); break

func apply_volume() -> void:
	var value := 0.0 if muted else volume
	music.volume_db = linear_to_db(value * 0.55 * (0.15 if dramatic_silence else 0.35 if speech_active else 1.0))
	ambience.volume_db = linear_to_db(value * (0.45 if dramatic_silence else 0.75))
	for player in effects: player.volume_db = linear_to_db(value)+float(player.get_meta("scale_db",0.0))

func paused(value: bool) -> void:
	music.stream_paused = value; ambience.stream_paused = value
	for player in effects: player.stream_paused = value

func _exit_tree() -> void:
	shutdown()

func shutdown() -> void:
	for player in [music, ambience] + effects:
		if is_instance_valid(player):
			player.stream_paused = false
			player.stop()
			player.stream = null
