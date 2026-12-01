extends Node
## Atomic persistence; malformed primary never overwrites a healthy backup.

const SAVE_PATH := "user://tanghe_campaign_v1.json"
var save_path := SAVE_PATH
var campaign: TangheCampaign
var recovered_backup := false

func _ready() -> void:
	campaign = TangheCampaign.new()
	var isolated := OS.get_environment("TANGHE_SAVE_PATH")
	if not isolated.is_empty(): save_path = isolated

func has_save() -> bool:
	if OS.has_feature("web"):
		var bridge=JavaScriptBridge.get_interface("TangheStorage")
		if bridge!=null and (not str(bridge.read(false)).is_empty() or not str(bridge.read(true)).is_empty()):return true
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")

func save_game() -> Error:
	if OS.has_feature("web"):
		var bridge=JavaScriptBridge.get_interface("TangheStorage")
		if bridge!=null:
			var result:String=str(bridge.write(JSON.stringify(campaign.state)))
			if result=="ok":
				write_state(campaign.state,save_path)
				return OK
			return ERR_FILE_CANT_WRITE
	return write_state(campaign.state, save_path)

func write_state(value: Dictionary, path: String) -> Error:
	var validator := TangheCampaign.new()
	if not validator.restore(value): return ERR_INVALID_DATA
	var absolute := ProjectSettings.globalize_path(path)
	if DirAccess.dir_exists_absolute(absolute): return ERR_FILE_CANT_WRITE
	var error := DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	if error != OK: return error
	var temporary := absolute + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify(value))
	file.flush()
	error = file.get_error()
	file.close()
	if error != OK: return error
	if not validator.restore(_read_json(temporary)): return ERR_FILE_CORRUPT
	if FileAccess.file_exists(absolute) and validator.restore(_read_json(absolute)):
		error = DirAccess.copy_absolute(absolute, absolute + ".bak")
		if error != OK: return error
	return DirAccess.rename_absolute(temporary, absolute)

func load_game() -> bool:
	recovered_backup = false
	if OS.has_feature("web"):
		var bridge=JavaScriptBridge.get_interface("TangheStorage")
		if bridge!=null:
			for backup in [false,true]:
				var parser:=JSON.new()
				var raw:String=str(bridge.read(backup))
				if not raw.is_empty() and parser.parse(raw)==OK and campaign.restore(parser.data):
					recovered_backup=backup
					return true
	for path in [save_path, save_path + ".bak"]:
		if FileAccess.file_exists(path) and campaign.restore(_read_json(path)):
			recovered_backup = path.ends_with(".bak")
			return true
	return false

func _read_json(path: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK: return null
	return parser.data
