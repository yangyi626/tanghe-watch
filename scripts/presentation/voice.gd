class_name TangheVoice
extends Node
## Prepared dialogue audio, loaded by the exact speaker/text identity. No runtime service.
signal began(speaker: String, text: String)
signal ended
var player: AudioStreamPlayer
var clips: Dictionary = {}
var known_speakers: Dictionary = {}
var current_id := ""
var missing: Array[String] = []
var requests: Array[Dictionary] = []
var completed: Array[String] = []
var volume := 0.65
var silent := false

func _ready() -> void:
	silent = DisplayServer.get_name() == "headless"
	player = AudioStreamPlayer.new();add_child(player)
	player.finished.connect(func():completed.append(current_id);ended.emit())
	var path := "res://assets/audio/voices/manifest.json"
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			clips = data.get("clips",{})
			for speaker in data.get("speakers",[]):known_speakers[speaker]=true
			for clip in clips.values():known_speakers[clip["speaker"]]=true

func say(speaker: String, text: String) -> bool:
	var id := (speaker+"\n"+text).sha256_text().substr(0,24)
	if current_id == id:return clips.has(id)
	stop(false);current_id = id
	if not clips.has(id):
		if known_speakers.has(speaker) and id not in missing:missing.append(id)
		return false
	requests.append({"id":id,"speaker":speaker,"audio_enabled":not silent})
	if silent:return true
	var clip: Dictionary = clips[id]
	player.stream = load(clip["file"])
	player.volume_db = linear_to_db(volume*0.95)
	player.play();began.emit(speaker,text)
	return true

func is_playing() -> bool:
	return player != null and player.playing

func stop(clear_identity: bool = true) -> void:
	if player != null:
		player.stop();player.stream = null
	if clear_identity:current_id = ""
	ended.emit()

func paused(value: bool) -> void:
	if player != null:player.stream_paused = value

func _exit_tree() -> void:
	if player != null:player.stop();player.stream = null
