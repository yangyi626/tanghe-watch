extends Node
## Global autoload: single TangheCampaign instance and save I/O.
## Read by main.gd; never touched by world or UI.

const SAVE_PATH := "user://tanghe_campaign_v1.json"

var campaign: TangheCampaign

func _ready() -> void:
	campaign = TangheCampaign.new()

func save_game() -> int:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(campaign.state))
	return OK

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return false
	return campaign.restore(parsed)
