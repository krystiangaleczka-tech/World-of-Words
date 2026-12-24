extends GutTest

const SAVE: Script = preload("res://services/save.gd")
const CONFIG: Script = preload("res://services/config.gd")
const CONTENT: Script = preload("res://services/content.gd")
const ECONOMY: Script = preload("res://services/economy.gd")
const EVENTS: Script = preload("res://services/events.gd")
const DAILY: Script = preload("res://services/daily.gd")
const FIXTURE: Script = preload("res://tests/integration/test_shipped_campaign_flow.gd")
const SCENE: PackedScene = preload("res://features/daily/daily.tscn")
const DAY: int = 86400


class MovingClock:
	extends Clock
	var now: int = 1798156800  # 2026-12-25T00:00:00Z

	func unix_time_seconds() -> int:
		return now

	func monotonic_msec() -> int:
		return 0

	func time_zone_bias_minutes() -> int:
		return 0


class NavStub:
	extends "res://services/service_stub.gd"
	var backs: int = 0

	func handle_back() -> Error:
		backs += 1
		return OK


var _storage: FIXTURE.MemoryStorage
var _clock: MovingClock
var _save: SAVE
var _config: CONFIG
var _content: CONTENT
var _economy: ECONOMY
var _events: EVENTS
var _daily: DAILY
var _nav: NavStub
var _old_motion: bool
var _old_locale: String


func before_each() -> void:
	_old_motion = Tokens.reduced_motion
	_old_locale = TranslationServer.get_locale()
	Tokens.reduced_motion = true
	TranslationServer.set_locale("pl")
	_storage = FIXTURE.MemoryStorage.new()
	_storage.document.progress.by_lang.pl.current_slot = 15
	_clock = MovingClock.new()
	_save = SAVE.new()
	_config = CONFIG.new()
	_content = CONTENT.new()
	_economy = ECONOMY.new()
	_events = EVENTS.new()
	_daily = DAILY.new()
	_nav = NavStub.new()
	for service: ServiceStub in [_save, _config, _content, _economy, _events, _daily, _nav]:
		add_child_autofree(service)
		service.initialize(_clock)
	_save.configure(_storage)
	_economy.configure(_save, _config, _events)
	assert_eq(_save.load(), OK)
	assert_eq(_config.load(), OK)
	assert_eq(_content.load_manifest("pl"), OK)
	_daily.configure(_save, _config, _content, _economy)


func after_each() -> void:
	TranslationServer.set_locale(_old_locale)
	Tokens.reduced_motion = _old_motion
	await get_tree().process_frame


func _coins() -> int:
	return int(_economy.snapshot()["coins"])


func _screen(size: Vector2i = Vector2i(1080, 2340)) -> DailyScreen:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	add_child_autofree(viewport)
	var screen: DailyScreen = SCENE.instantiate()
	screen.configure(_save, _content, _config, _nav)
	screen.configure_daily(_daily, _economy, _events, CampaignIslands.load_for(_content))
	viewport.add_child(screen)
	return screen


func _attempt(puzzle: DailyPuzzle, word: String) -> void:
	var level: LevelData = puzzle.controller.get_board().get_level()
	var tiles: PackedInt32Array = []
	for letter: String in word:
		for tile: int in level.tile_count():
			if level.tile_letter(tile) == letter and not tiles.has(tile):
				tiles.append(tile)
				break
	puzzle.wheel.word_attempted.emit(tiles)


func _solve(puzzle: DailyPuzzle) -> void:
	var level: LevelData = puzzle.controller.get_board().get_level()
	for index: int in level.word_count():
		if level.word(index) not in puzzle.controller.get_board().found_words():
			_attempt(puzzle, level.word(index))


func test_unlock_follows_the_saved_campaign_slot() -> void:
	assert_true(_daily.is_unlocked())
	var progress: Dictionary = _save.get_section(&"progress")
	progress.by_lang.pl.current_slot = 14
	assert_eq(_save.set_section(&"progress", progress), OK)
	assert_eq(_save.flush(), OK)
	assert_false(_daily.is_unlocked())
	assert_eq(_daily.complete(_daily.today()), 0)
	assert_true((_save.get_section(&"daily")["completed_days"] as Array).is_empty())


func test_same_day_gives_the_same_puzzle_and_days_differ() -> void:
	assert_eq(_daily.today(), "2026-12-25")
	var today: LevelData = _daily.level_for_day("2026-12-25")
	assert_eq(today.get_id(), _daily.level_for_day("2026-12-25").get_id())
	assert_ne(today.get_id(), _daily.level_for_day("2026-12-26").get_id())
	assert_true(today.get_id().begins_with("pl-d-"))


func test_reward_is_paid_once_per_day_and_streak_survives_restart() -> void:
	assert_eq(_daily.complete("2026-12-25"), 100)
	assert_eq(_daily.complete("2026-12-25"), 0)
	assert_eq(_coins(), 100)
	_clock.now += DAY
	assert_eq(_daily.complete(_daily.today()), 100)
	assert_eq(_coins(), 200)
	assert_eq(_daily.streak(), 2)
	var reloaded: SAVE = SAVE.new()
	add_child_autofree(reloaded)
	reloaded.initialize(_clock)
	reloaded.configure(_storage)
	assert_eq(reloaded.load(), OK)
	assert_eq(int(reloaded.get_section(&"daily")["streak"]), 2)
	_clock.now += DAY * 2
	assert_eq(_daily.streak(), 2, "the weekly shield covers one missed day")
	assert_true(DailyRules.is_frozen(_daily.snapshot(), "2026-12-27"))


func test_unfinished_board_resumes_today_and_is_gone_tomorrow() -> void:
	var board: BoardState = _daily.board_for_day(_daily.today())
	assert_true(board.reveal_cell(board.get_level().word_cells(0)[0]))
	assert_eq(_daily.save_board(_daily.today(), board), OK)
	assert_eq(_daily.board_for_day(_daily.today()).revealed_cells().size(), 1)
	_clock.now += DAY
	assert_true(_daily.board_for_day(_daily.today()).revealed_cells().is_empty())


func test_screen_plays_today_to_the_reward_without_touching_the_campaign() -> void:
	var progress: Dictionary = _save.get_section(&"progress")
	var tracked: Array[StringName] = []
	_events.p2_analytics.connect(
		func(name: StringName, _params: Dictionary) -> void: tracked.append(name)
	)
	var screen: DailyScreen = _screen()
	await wait_process_frames(4)
	var play: PrimaryButton = screen.find_child("Play", true, false)
	assert_eq(play.text, "Zagraj dzisiejszą")
	play.pressed.emit()
	await wait_process_frames(4)
	assert_not_null(screen.puzzle)
	_attempt(screen.puzzle, screen.puzzle.controller.get_board().get_level().word(0))
	screen.find_child("Back", true, false).pressed.emit()
	assert_null(screen.puzzle)
	assert_eq(_nav.backs, 0, "back closes the puzzle first")
	assert_eq(play.text, "Dokończ dzisiejszą")
	play.pressed.emit()
	await wait_process_frames(4)
	assert_gt(screen.puzzle.controller.get_board().found_words().size(), 0)
	# Midnight passes: the opened puzzle still counts for its own day.
	_clock.now += DAY
	_solve(screen.puzzle)
	await wait_process_frames(4)
	assert_null(screen.puzzle)
	assert_true(screen.find_child("Result", true, false).visible)
	assert_eq(_coins(), 100)
	assert_true(DailyRules.is_completed(_daily.snapshot(), "2026-12-25"))
	assert_false(_daily.is_done_today())
	assert_eq_deep(_save.get_section(&"progress"), progress)
	assert_true(&"daily_start" in tracked and &"daily_complete" in tracked)
	play.pressed.emit()
	assert_false(screen.find_child("Result", true, false).visible)
	screen.find_child("Back", true, false).pressed.emit()
	assert_eq(_nav.backs, 1)


func test_hint_uses_owned_items_then_coins_and_never_goes_negative() -> void:
	assert_eq(_economy.grant(&"fixture", {"hint": 1, "coins": 100}), OK)
	var screen: DailyScreen = _screen()
	await wait_process_frames(4)
	screen.find_child("Play", true, false).pressed.emit()
	await wait_process_frames(4)
	for expected: Array in [[100, 1], [0, 2], [0, 2]]:
		screen.puzzle.hint.activated.emit(&"hint")
		assert_eq(_coins(), expected[0])
		assert_eq(screen.puzzle.controller.get_board().revealed_cells().size(), expected[1])
	assert_true(screen.find_child("Status", true, false).visible)


func test_calendar_fits_every_layout_and_browses_history_only() -> void:
	for dimensions: Vector2i in [Vector2i(1080, 1920), Vector2i(1080, 2340), Vector2i(1440, 1920)]:
		var screen: DailyScreen = _screen(dimensions)
		await wait_process_frames(5)
		var play: Control = screen.find_child("Play", true, false)
		assert_true(Rect2(Vector2.ZERO, Vector2(dimensions)).encloses(play.get_global_rect()))
		var next: IconButton = screen.find_child("NextMonth", true, false)
		assert_true(next.disabled)
		screen.find_child("PreviousMonth", true, false).pressed.emit()
		assert_false(next.disabled)
		assert_eq(screen.find_child("MonthProgress", true, false).text, "Ukończone dni: 0 / 30")
