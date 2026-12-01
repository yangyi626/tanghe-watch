extends Node
## Global autoload: single TangheCampaign instance and save I/O.
## Read by main.gd; never touched by world or UI.
##
## Save strategy: write to a temp file first, rename over the real file only
## after a successful write. This avoids a corrupt save if the process dies
## mid-write. The old file is kept as .bak so a single bad write is recoverable.

const SAVE_PATH := "user://tanghe_campaign_v1.json"
const TEMP_PATH := "user://tanghe_campaign_v1.tmp"
const BACKUP_PATH := "user://tanghe_campaign_v1.bak"

var campaign: TangheCampaign

func _ready() -> void:
	campaign = TangheCampaign.new()

func save_game() -> int:
	var json := JSON.stringify(campaign.state)
	# Write to temp first.
	var tmp := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if tmp == null:
		return FileAccess.get_open_error()
	tmp.store_string(json)
	tmp = null  # flush and close
	# Verify the temp file round-trips cleanly before replacing the real file.
	var verify_text := FileAccess.get_file_as_string(TEMP_PATH)
	var verify: Variant = JSON.parse_string(verify_text)
	if not verify is Dictionary:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))
		return ERR_FILE_CORRUPT
	# Rotate: real → backup, then temp → real.
	var dir := DirAccess.open("user://")
	if dir == null:
		return ERR_CANT_OPEN
	if FileAccess.file_exists(SAVE_PATH):
		dir.rename(SAVE_PATH, BACKUP_PATH)
	var err := dir.rename(TEMP_PATH, SAVE_PATH)
	return err

func load_game() -> bool:
	# Try the main save first, fall back to backup if it's unreadable.
	for path in [SAVE_PATH, BACKUP_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		if text.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(text)
		if not parsed is Dictionary:
			continue
		if campaign.restore(parsed):
			return true
	return false
