class_name MusicPlayer
extends AudioStreamPlayer
## One quiet looping track. Audio owns its volume and pauses; a muted track does not play.

const SAVE_SCRIPT: Script = preload("res://services/save.gd")
const AUDIO_SCRIPT: Script = preload("res://services/audio.gd")
const TRACK: String = "res://assets/audio/music/sky_islands.ogg"

var _save: SAVE_SCRIPT


## @api Bind to live settings; missing music never blocks the game.
func configure(save: SAVE_SCRIPT, audio: AUDIO_SCRIPT) -> void:
	_save = save
	stream = load(TRACK) as AudioStream if ResourceLoader.exists(TRACK) else null
	if stream == null or not is_instance_valid(_save):
		return
	audio.bind_music(self)
	if not _save.setting_changed.is_connected(_on_setting_changed):
		_save.setting_changed.connect(_on_setting_changed)
	_refresh()


func _refresh() -> void:
	var audible: bool = float(_save.get_setting(&"music_volume")) > 0.0
	if audible and not playing:
		play()
	elif not audible and playing:
		stop()


func _on_setting_changed(key: StringName) -> void:
	if key == &"music_volume":
		_refresh()


func _exit_tree() -> void:
	if is_instance_valid(_save) and _save.setting_changed.is_connected(_on_setting_changed):
		_save.setting_changed.disconnect(_on_setting_changed)
	stop()
	stream = null
