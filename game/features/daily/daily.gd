class_name DailyScreen
extends ScreenScaffold
## Monthly calendar with streak, and the puzzle of the day played inside the same screen.

const SAVE_SCRIPT: Script = preload("res://services/save.gd")
const CONTENT_SCRIPT: Script = preload("res://services/content.gd")
const CONFIG_SCRIPT: Script = preload("res://services/config.gd")
const ECONOMY_SCRIPT: Script = preload("res://services/economy.gd")
const FLAME: Texture2D = preload("res://assets/icons/flame.svg")
const ARROW: Texture2D = preload("res://assets/icons/arrow-left.svg")
const DAILY_SCRIPT: Script = preload("res://services/daily.gd")

var puzzle: DailyPuzzle
var _config: CONFIG_SCRIPT
var _nav: Node
var _daily: DAILY_SCRIPT
var _economy: ECONOMY_SCRIPT
var _bus: Node
var _artwork: CampaignIslands
var _catalog: LocaleCatalog = LocaleCatalog.new()
var _back: IconButton
var _coins: CurrencyPill
var _calendar_view: ScrollContainer
var _card: PanelContainer
var _art_card: LocationPostcard
var _month_title: Label
var _previous: IconButton
var _next: IconButton
var _calendar: CalendarMonth
var _progress: Label
var _streak: DailyStat
var _shield: DailyStat
var _info: Label
var _play: PrimaryButton
var _status: Label
var _result: PanelContainer
var _medal: CompletionMedal
var _result_title: Label
var _result_coins: CurrencyPill
var _result_streak: DailyStat
var _month_offset: int = 0
var _status_key: String = ""
var _started_msec: int = 0
var _month_was_complete: bool = false


## @api Closed screen contract shared with Home and Journey.
func configure(
	_save: SAVE_SCRIPT, _content: CONTENT_SCRIPT, config: CONFIG_SCRIPT, nav: Node
) -> void:
	assert(not is_inside_tree())
	_config = config
	_nav = nav


## @api Owners of the daily section, the wallet and side effects; null artwork is allowed.
func configure_daily(
	daily: DAILY_SCRIPT, economy: ECONOMY_SCRIPT, bus: Node, artwork: CampaignIslands
) -> void:
	assert(not is_inside_tree())
	_daily = daily
	_economy = economy
	_bus = bus
	_artwork = artwork


func _enter_tree() -> void:
	super._enter_tree()
	_catalog.register_all()


func _ready() -> void:
	super._ready()
	if _artwork != null:
		var island: CampaignIslands.Island = _island_for(_daily.today())
		apply_island(island, island.view_texture(1))
	_build_header()
	_build_calendar()
	_build_result()
	_status = CatalogSurface.label(&"Caption")
	_status.name = "Status"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_status)
	_play = PrimaryButton.new()
	_play.name = "Play"
	_play.pressed.connect(_open_today)
	bottom = _play
	refresh()


## @api True when the open puzzle consumed the back request; its board is already saved.
func handle_back() -> bool:
	if puzzle == null:
		return false
	_close_puzzle()
	return true


func _build_header() -> void:
	_back = IconButton.new()
	_back.name = "Back"
	_back.configure_icon(ARROW, "daily.main.back")
	_back.pressed.connect(_go_back)
	_coins = CurrencyPill.new()
	_coins.name = "Coins"
	top_bar = TopBar.new()
	top_bar.glass_title = true
	top_bar.configure([_back], "daily.main.title", [_coins])


func _build_calendar() -> void:
	_calendar_view = ScrollContainer.new()
	_calendar_view.name = "Content"
	_calendar_view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_calendar_view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_calendar_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_calendar_view)
	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_calendar_view.add_child(_card)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", Tokens.Space.M)
	_card.add_child(column)
	var stats: HBoxContainer = HBoxContainer.new()
	stats.add_theme_constant_override("separation", Tokens.Space.M)
	column.add_child(stats)
	_streak = DailyStat.new()
	_streak.name = "Streak"
	_streak.configure(FLAME, "daily.streak.title")
	stats.add_child(_streak)
	_shield = DailyStat.new()
	_shield.name = "Shields"
	_shield.configure(preload("res://assets/icons/snowflake.svg"), "daily.streak.freezes")
	stats.add_child(_shield)
	var month: HBoxContainer = HBoxContainer.new()
	column.add_child(month)
	_previous = _arrow("PreviousMonth", "daily.main.previous_month", -1)
	month.add_child(_previous)
	_month_title = CatalogSurface.label(&"Subtitle")
	_month_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_month_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	month.add_child(_month_title)
	_next = _arrow("NextMonth", "daily.main.next_month", 1)
	month.add_child(_next)
	_calendar = CalendarMonth.new()
	_calendar.name = "Calendar"
	_calendar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_calendar)
	_progress = CatalogSurface.label(&"Body")
	_progress.name = "MonthProgress"
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_progress)
	_art_card = LocationPostcard.new()
	_art_card.name = "MonthPostcard"
	column.add_child(_art_card)
	_info = CatalogSurface.label(&"Caption")
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_info)


func _arrow(node_name: String, key: String, step: int) -> IconButton:
	var button: IconButton = IconButton.new()
	button.name = node_name
	button.configure_icon(ARROW if step < 0 else preload("res://assets/icons/arrow-right.svg"), key)
	button.pressed.connect(_change_month.bind(step))
	return button


func _build_result() -> void:
	_result = PanelContainer.new()
	_result.name = "Result"
	_result.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	_result.visible = false
	body.add_child(_result)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", Tokens.Space.L)
	_result.add_child(column)
	_medal = CompletionMedal.new()
	_medal.glyph = preload("res://assets/icons/trophy.svg")
	column.add_child(_medal)
	_result_title = CatalogSurface.label(&"Title")
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_result_title)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	_result_coins = CurrencyPill.new()
	row.add_child(_result_coins)
	_result_streak = DailyStat.new()
	_result_streak.configure(FLAME, "daily.complete.streak")
	column.add_child(_result_streak)


## @api Re-read committed state; the shown month follows the local date.
func refresh() -> void:
	if _play == null:
		return
	var state: Dictionary = _daily.snapshot()
	var today: String = _daily.today()
	var month: Vector2i = _shown_month(today)
	_coins.set_value(int(_economy.snapshot().get("coins", 0)), false)
	_coins.fit_value()
	_month_title.text = (tr("daily.main.month_title") % [tr("daily.month.m%d" % month.y), month.x])
	_calendar.configure(month.x, month.y, today, state)
	_next.disabled = _month_offset >= 0
	_previous.disabled = _month_offset <= -Tokens.Calendar.HISTORY_MONTHS
	var days: int = DailyRules.days_in_month(month.x, month.y)
	var done: int = _completed_in(state, month)
	_progress.text = (
		tr("daily.month.complete") if done >= days else tr("daily.month.progress") % [done, days]
	)
	_refresh_art(month, done, days)
	_streak.set_value(int(state["streak"]))
	_shield.set_value(int(state["freezes"]))
	_info.text = tr("daily.streak.info")
	var finished: bool = DailyRules.is_completed(state, today)
	var saved: Variant = state.get("level_state")
	var resume: bool = saved is Dictionary and saved.get("day") == today
	_play.text_key = (
		"daily.main.done" if finished else ("daily.main.resume" if resume else "daily.main.play")
	)
	_play.disabled = finished
	_play.highlighted = not finished
	_set_status(_status_key)
	_refresh_theme_boxes()


func _completed_in(state: Dictionary, month: Vector2i) -> int:
	var prefix: String = "%04d-%02d-" % [month.x, month.y]
	var count: int = 0
	for key: String in state["completed_days"]:
		if key.begins_with(prefix):
			count += 1
	return count


## The month's own view opens piece by piece as days are completed.
func _refresh_art(month: Vector2i, done: int, days: int) -> void:
	if _artwork == null:
		_art_card.visible = false
		return
	var index: int = (month.x * 12 + month.y) % _artwork.islands.size()
	var view: int = month.y % CampaignIslands.VIEWS_PER_ISLAND + 1
	var pieces: int = Tokens.Calendar.POSTCARD_PIECES
	_art_card.visible = (
		_art_card.configure(
			_postcard_crop(_artwork.islands[index].view_texture(view)),
			pieces,
			floori(float(done) * pieces / days),
			&"full"
		)
		== OK
	)


## Portrait scenery cropped to a landscape card around its focal band.
func _postcard_crop(view: Texture2D) -> Texture2D:
	var crop: AtlasTexture = AtlasTexture.new()
	crop.atlas = view
	var extent: Vector2 = view.get_size()
	var height: float = extent.x * Tokens.Calendar.POSTCARD_ASPECT
	crop.region = Rect2(0, (extent.y - height) * Tokens.Calendar.POSTCARD_FOCUS, extent.x, height)
	return crop


func _shown_month(today: String) -> Vector2i:
	var absolute: int = int(today.substr(0, 4)) * 12 + int(today.substr(5, 2)) - 1 + _month_offset
	return Vector2i(floori(absolute / 12.0), absolute % 12 + 1)


func _change_month(step: int) -> void:
	_month_offset = clampi(_month_offset + step, -Tokens.Calendar.HISTORY_MONTHS, 0)
	refresh()


func _island_for(key: String) -> CampaignIslands.Island:
	return _artwork.islands[DailyRules.day_number(key) % _artwork.islands.size()]


func _open_today() -> void:
	if _result.visible:
		_result.visible = false
		_calendar_view.visible = true
		refresh()
		return
	if puzzle != null or _daily.is_done_today():
		return
	var today: String = _daily.today()
	_month_was_complete = _month_done(today)
	_calendar_view.visible = false
	_play.visible = false
	puzzle = DailyPuzzle.new()
	puzzle.name = "Puzzle"
	puzzle.configure(self, _daily, _economy, _config, _bus, today)
	puzzle.message_changed.connect(_set_status)
	puzzle.wallet_changed.connect(_refresh_wallet)
	puzzle.finished.connect(_on_finished, CONNECT_DEFERRED)
	body.add_child(puzzle)
	body.move_child(puzzle, _calendar_view.get_index())
	_started_msec = _nav.get_clock().monotonic_msec()
	_track(&"daily_start", {"date": today, "level_id": _daily.level_for_day(today).get_id()})


func _on_finished() -> void:
	if puzzle == null:
		return
	var day: String = puzzle.day()
	var coins: int = _daily.complete(day)
	_close_puzzle()
	_calendar_view.visible = false
	_result.visible = true
	_result_title.text = tr("daily.complete.title")
	_medal.play()
	_result_coins.set_value(coins, false)
	_result_coins.fit_value()
	_result_coins.visible = coins > 0
	_result_streak.set_value(_daily.streak())
	_play.text_key = "daily.complete.continue"
	_play.disabled = false
	_refresh_wallet()
	_track(
		&"daily_complete",
		{"date": day, "duration_ms": _nav.get_clock().monotonic_msec() - _started_msec}
	)
	_track(&"streak_updated", {"date": day, "length": _daily.streak()})
	if not _month_was_complete and _month_done(day):
		_track(&"calendar_month_complete", {"month": day.substr(0, 7)})


func _month_done(day: String) -> bool:
	return DailyRules.month_complete(
		_daily.snapshot(), int(day.substr(0, 4)), int(day.substr(5, 2))
	)


func _close_puzzle() -> void:
	if puzzle != null:
		body.remove_child(puzzle)
		puzzle.queue_free()
		puzzle = null
	_calendar_view.visible = true
	_play.visible = true
	_status_key = ""
	refresh()


func _refresh_wallet() -> void:
	_coins.set_value(int(_economy.snapshot().get("coins", 0)))
	_coins.fit_value()


func _track(event: StringName, params: Dictionary) -> void:
	if is_instance_valid(_bus) and _bus.has_signal("p2_analytics"):
		_bus.p2_analytics.emit(event, params)


func _set_status(key: String) -> void:
	_status_key = key
	_status.text = tr(key) if not key.is_empty() else ""
	_status.visible = not key.is_empty()


func _go_back() -> void:
	if not handle_back():
		_nav.handle_back()


func _refresh_theme_boxes() -> void:
	if _card == null or _result == null or _status == null:
		return
	var box: StyleBoxFlat = CatalogSurface.panel(self, Tokens.Space.M, Tokens.Radius.L, &"MID")
	_card.add_theme_stylebox_override("panel", box)
	_result.add_theme_stylebox_override("panel", box)
	_status.add_theme_stylebox_override("normal", CatalogSurface.glass(self))


func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_TRANSLATION_CHANGED and _play != null:
		refresh()
	elif what == NOTIFICATION_THEME_CHANGED:
		_refresh_theme_boxes()
	elif what == NOTIFICATION_APPLICATION_RESUMED and puzzle == null and _play != null:
		refresh()


func _exit_tree() -> void:
	super._exit_tree()
	_catalog.unregister()
