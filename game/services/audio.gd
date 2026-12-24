extends ServiceStub
## Named P1 sound effects. All streams/voices are prepared before play().

const SAVE_SCRIPT: Script = preload("res://services/save.gd")
const REGISTRY: String = "res://data/audio/cues.json"
## Just-intoned major pentatonic; one entry per possible wheel tile.
const STEPS: PackedFloat32Array = [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0, 2.25]

var _save: SAVE_SCRIPT
var _sink: Callable
var _entries: Dictionary = {}
var _streams: Dictionary = {}
var _gains: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _voice_gains: PackedFloat32Array = PackedFloat32Array()
var _next_voice: int = 0
var _ad_paused: bool = false
var _background: bool = false
var _monetization: Node
var _settings: Dictionary = {}
var _music: AudioStreamPlayer


## @api Inject live settings and an optional test sink(cue, linear_gain, pitch).
func configure(save: SAVE_SCRIPT, sink: Callable = Callable()) -> void:
	_disconnect_settings()
	_save = save
	_sink = sink
	if _save != null:
		_save.setting_changed.connect(_on_setting_changed)
	_refresh_volume()
	if is_inside_tree():
		bind_monetization(get_node_or_null("/root/Monetization"))


## @api Bind a caller-owned music voice without starting or owning its stream.
func bind_music(player: AudioStreamPlayer) -> Error:
	if not is_instance_valid(player):
		return ERR_INVALID_PARAMETER
	_music = player
	_refresh_volume()
	_refresh_pause()
	return OK


func _enter_tree() -> void:
	if is_instance_valid(_save) and not _save.setting_changed.is_connected(_on_setting_changed):
		_save.setting_changed.connect(_on_setting_changed)
	_refresh_volume()
	_refresh_pause()


## @api Presentation-only pause; independent from persistent volumes and app background.
func bind_monetization(source: Node) -> void:
	if (
		is_instance_valid(_monetization)
		and _monetization.is_connected("audio_pause_requested", set_ad_paused)
	):
		_monetization.disconnect("audio_pause_requested", set_ad_paused)
	_monetization = source
	if is_instance_valid(source) and source.has_signal("audio_pause_requested"):
		source.connect("audio_pause_requested", set_ad_paused)


func set_ad_paused(paused: bool) -> void:
	_ad_paused = paused
	_refresh_pause()


func _refresh_pause() -> void:
	if is_instance_valid(_music):
		_music.stream_paused = _ad_paused or _background
	for voice: AudioStreamPlayer in _voices:
		voice.stream_paused = _ad_paused or _background


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_background = true
		_refresh_pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_background = false
		_refresh_pause()


## @api Atomically validate/preload the registry; retain existing cues on failure.
func load_cues(path: String = REGISTRY) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ERR_FILE_NOT_FOUND
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return ERR_INVALID_DATA
	var data: Dictionary = json.data
	if (
		data.size() != 3
		or not _number(data.get("schema_version"), 1.0, 1.0)
		or not _number(data.get("max_voices"), 1.0, 16.0)
		or float(data["max_voices"]) != floorf(float(data["max_voices"]))
		or not data.get("cues") is Dictionary
		or (data["cues"] as Dictionary).is_empty()
	):
		return ERR_INVALID_DATA
	var entries: Dictionary = data["cues"]
	var streams: Dictionary = {}
	var gains: Dictionary = {}
	var error: Error = _preload(entries, streams, gains)
	if error != OK:
		return error
	_clear_voices()
	_entries = entries
	_streams = streams
	_gains = gains
	for index: int in int(data["max_voices"]):
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = "Sfx%d" % index
		add_child(voice)
		_voices.append(voice)
	_voice_gains.resize(_voices.size())
	_voice_gains.fill(0.0)
	_next_voice = 0
	_refresh_pause()
	return OK


func _preload(entries: Dictionary, streams: Dictionary, gains: Dictionary) -> Error:
	var names: RegEx = RegEx.new()
	names.compile("^[a-z][a-z0-9_]*$")
	var paths: RegEx = RegEx.new()
	paths.compile("^res://assets/audio/p1/[a-z_]+\\.wav$")
	for name: String in entries:
		var entry: Variant = entries[name]
		if names.search(name) == null or not _entry_valid(entry, paths):
			return ERR_INVALID_DATA
		var source: String = entry["files"][0]
		if not ResourceLoader.exists(source, "AudioStream"):
			return ERR_FILE_NOT_FOUND
		var stream: AudioStream = load(source) as AudioStream
		if stream == null:
			return ERR_FILE_CORRUPT
		streams[name] = stream
		gains[name] = db_to_linear(float(entry["volume_db"]))
	return OK


func _entry_valid(value: Variant, paths: RegEx) -> bool:
	if not value is Dictionary:
		return false
	var entry: Dictionary = value
	var files: Variant = entry.get("files")
	return (
		entry.size() == 3
		and files is Array
		and files.size() == 1
		and files[0] is String
		and paths.search(files[0]) != null
		and _number(entry.get("volume_db"), -60.0, 0.0)
		and _number(entry.get("pitch_scale"), 0.5, 2.0)
	)


func _number(value: Variant, minimum: float, maximum: float) -> bool:
	return (
		(value is int or value is float)
		and is_finite(float(value))
		and float(value) >= minimum
		and float(value) <= maximum
	)


## @api No I/O or allocation; false means this request is unknown/unready/muted.
## Step picks a pentatonic pitch, so each wheel letter sings its own note.
func play(cue: StringName, step: int = 0) -> bool:
	var volume: float = _volume()
	if _ad_paused or _background or volume <= 0.0 or not _entries.has(cue):
		return false
	var gain: float = float(_gains[cue])
	var pitch: float = (
		float(_entries[cue]["pitch_scale"]) * STEPS[clampi(step, 0, STEPS.size() - 1)]
	)
	if _sink.is_valid():
		_sink.call(cue, gain * volume, pitch)
	else:
		var voice: AudioStreamPlayer = _voices[_next_voice]
		voice.stop()
		voice.stream = _streams[cue]
		voice.volume_linear = gain * volume
		voice.pitch_scale = pitch
		_voice_gains[_next_voice] = gain
		voice.play()
		_next_voice = (_next_voice + 1) % _voices.size()
	return true


func _volume() -> float:
	return _committed_volume(&"sfx_volume")


func _committed_volume(key: StringName) -> float:
	if not is_instance_valid(_save) or not _save.is_loaded():
		return 0.0
	return float(_settings.get(key, 0.0))


func _refresh_volume() -> void:
	_settings = (
		_save.committed_view().sections.settings
		if is_instance_valid(_save) and _save.is_loaded()
		else {}
	)
	if is_instance_valid(_music):
		_music.volume_linear = _committed_volume(&"music_volume")
	var volume: float = _volume()
	for index: int in _voices.size():
		_voices[index].volume_linear = volume * _voice_gains[index]
		if volume <= 0.0:
			_voices[index].stop()


func _on_setting_changed(key: StringName) -> void:
	if key in [&"sfx_volume", &"music_volume"]:
		_refresh_volume()


func _disconnect_settings() -> void:
	if _save != null and _save.setting_changed.is_connected(_on_setting_changed):
		_save.setting_changed.disconnect(_on_setting_changed)


func _clear_voices() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		remove_child(voice)
		voice.queue_free()
	_voices.clear()
	_voice_gains.clear()


func _exit_tree() -> void:
	_disconnect_settings()
	bind_monetization(null)
