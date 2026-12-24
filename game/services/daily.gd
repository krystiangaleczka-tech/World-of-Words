extends ServiceStub
## @api Daily autoload: one puzzle per local date, monthly calendar and a forgiving streak.
## Rules live in core/daily; this service owns the save section, the clock and the coin grant.

signal changed

const SAVE_SCRIPT: Script = preload("res://services/save.gd")
const CONFIG_SCRIPT: Script = preload("res://services/config.gd")
const CONTENT_SCRIPT: Script = preload("res://services/content.gd")
const ECONOMY_SCRIPT: Script = preload("res://services/economy.gd")
const REWARD_REASON: StringName = &"daily"

var _save: SAVE_SCRIPT
var _config: CONFIG_SCRIPT
var _content: CONTENT_SCRIPT
var _economy: ECONOMY_SCRIPT


## @api Inject the campaign owners. Safe to repeat; no domain work happens here.
func configure(
	save: SAVE_SCRIPT, config: CONFIG_SCRIPT, content: CONTENT_SCRIPT, economy: ECONOMY_SCRIPT
) -> void:
	_save = save
	_config = config
	_content = content
	_economy = economy


## @api Loaded save, a shipped pool and configured rules.
func is_available() -> bool:
	return (
		get_clock() != null
		and is_instance_valid(_save)
		and _save.is_loaded()
		and is_instance_valid(_config)
		and _config.has_key(&"unlocks.daily_slot")
		and is_instance_valid(_content)
		and _content.daily_count() > 0
	)


## @api Highest unlocked campaign slot decides; an earlier unlock is never taken back.
func is_unlocked() -> bool:
	return is_available() and _campaign_slot() >= unlock_slot()


func unlock_slot() -> int:
	return _config.get_int(&"unlocks.daily_slot") if is_instance_valid(_config) else 0


## @api Local date of the device at this moment (decision 0003).
func today() -> String:
	var clock: Clock = get_clock()
	return DailyRules.day_key(clock.unix_time_seconds(), clock.time_zone_bias_minutes())


## @api Copied section; settles missed days and freezes once per new day.
func snapshot() -> Dictionary:
	if not is_available():
		return SaveSchema.TEMPLATE["daily"].duplicate(true)
	var state: Dictionary = _save.get_section(&"daily")
	var visited: Dictionary = DailyRules.visit(
		state,
		today(),
		_config.get_int(&"streak.freeze.weekly_grant"),
		_config.get_int(&"streak.freeze.max_held")
	)
	if is_unlocked() and visited != state and _save.set_section(&"daily", visited) == OK:
		_save.request_flush()
		return visited
	return state


func is_done_today() -> bool:
	return is_available() and DailyRules.is_completed(snapshot(), today())


func level_for_day(key: String) -> LevelData:
	if not is_available():
		return null
	return _content.daily_level(DailyRules.puzzle_index(key, _content.daily_count()))


## @api Board for a day, resuming the saved attempt only when it belongs to the same day.
func board_for_day(key: String) -> BoardState:
	var level: LevelData = level_for_day(key)
	if level == null:
		return null
	var saved: Variant = snapshot().get("level_state")
	if saved is Dictionary and saved.get("day") == key and saved.get("board") is Dictionary:
		var board: BoardState = BoardState.from_dict(level, saved["board"])
		if board != null:
			return board
	return BoardState.new(level)


func save_board(key: String, board: BoardState) -> Error:
	if not is_available() or board == null:
		return ERR_UNCONFIGURED
	var state: Dictionary = _save.get_section(&"daily")
	state["level_state"] = {"day": key, "board": board.to_dict()}
	var error: Error = _save.set_section(&"daily", state)
	return _save.request_flush() if error == OK else error


## @api Coins paid for a completed day; 0 when it was already completed or cannot be saved.
func complete(key: String) -> int:
	if not is_unlocked() or DailyRules.is_completed(snapshot(), key):
		return 0
	var state: Dictionary = DailyRules.complete(_save.get_section(&"daily"), key)
	if _save.set_section(&"daily", state) != OK or _save.request_flush() != OK:
		return 0
	var coins: int = _config.get_int(&"economy.reward.daily")
	if (
		is_instance_valid(_economy)
		and _economy.is_ready()
		and _economy.grant(StringName("%s:%s" % [REWARD_REASON, key]), {"coins": coins}) != OK
	):
		coins = 0
	changed.emit()
	return coins


func streak() -> int:
	return int(snapshot()["streak"])


func freezes() -> int:
	return int(snapshot()["freezes"])


func _campaign_slot() -> int:
	var view: Dictionary = _save.committed_view()
	var language: String = view.sections.settings.language
	return int(view.sections.progress.by_lang.get(language, {}).get("current_slot", 1))
