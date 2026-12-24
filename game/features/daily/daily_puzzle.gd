class_name DailyPuzzle
extends Control
## One ordinary level from the daily pool. It keeps its own saved state and never touches the
## campaign slot, stars or postcards; the owner settles the reward after `finished`.

signal finished
signal message_changed(key: String)
signal wallet_changed

const DAILY_SCRIPT: Script = preload("res://services/daily.gd")
const ECONOMY_SCRIPT: Script = preload("res://services/economy.gd")
const CONFIG_SCRIPT: Script = preload("res://services/config.gd")
const HINT_REASON: StringName = &"daily_hint"

var controller: LevelController
var board_view: BoardView
var wheel: LetterWheelView
var preview: WordPreview
var hint: HintButton
var shuffle: IconButton
var _daily: DAILY_SCRIPT
var _economy: ECONOMY_SCRIPT
var _config: CONFIG_SCRIPT
var _bus: Node
var _day: String = ""
var _host: ScreenScaffold
var _celebration: Celebration
var _rng: RandomNumberGenerator
var _announced: bool = false


## @api Day key is fixed when the puzzle opens, so midnight cannot switch the board.
func configure(
	host: ScreenScaffold,
	daily: DAILY_SCRIPT,
	economy: ECONOMY_SCRIPT,
	config: CONFIG_SCRIPT,
	bus: Node,
	day: String,
	rng: RandomNumberGenerator = null
) -> void:
	_host = host
	_daily = daily
	_economy = economy
	_config = config
	_bus = bus
	_day = day
	_rng = rng


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_view = BoardView.new()
	add_child(board_view)
	wheel = LetterWheelView.new()
	wheel.size = Vector2.ONE * Tokens.Layout.WHEEL_MIN
	add_child(wheel)
	preview = WordPreview.new()
	preview.compact = true
	add_child(preview)
	shuffle = IconButton.new()
	shuffle.name = "Shuffle"
	shuffle.configure_icon(preload("res://assets/icons/shuffle.svg"), "level.hud.shuffle")
	add_child(shuffle)
	hint = HintButton.new()
	hint.name = "Hint"
	add_child(hint)
	controller = LevelController.new()
	add_child(controller)
	_celebration = Celebration.new()
	_host.add_child(_celebration)
	_connect_runtime()
	_load_board()
	_layout()


func day() -> String:
	return _day


func _connect_runtime() -> void:
	resized.connect(_layout)
	preview.minimum_size_changed.connect(_layout)
	wheel.chain_changed.connect(_on_chain)
	wheel.word_attempted.connect(_on_attempt)
	wheel.short_released.connect(_on_short_release)
	wheel.tile_added.connect(_on_tile)
	controller.state_changed.connect(_on_state_changed)
	controller.result_ready.connect(_on_result)
	controller.completed.connect(_on_completed)
	board_view.letter_landed.connect(_on_letter_landed)
	board_view.wave_finished.connect(_on_wave_finished)
	hint.activated.connect(_on_hint)
	shuffle.pressed.connect(_on_shuffle)


func _load_board() -> void:
	var board: BoardState = _daily.board_for_day(_day)
	if board == null:
		wheel.set_locked(true)
		message_changed.emit("daily.puzzle.unavailable")
		return
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	controller.configure(board, null, _bus, false)
	board_view.set_board(board)
	wheel.set_letters(board.get_level().get_letters(), _rng)
	wheel.set_locked(board.is_complete())
	_refresh_tools()


func _on_chain(tiles: PackedInt32Array) -> void:
	preview.set_building(controller.get_board().get_level().spell(tiles))
	_refresh_tools()


func _on_attempt(tiles: PackedInt32Array) -> void:
	controller.submit(tiles)
	_refresh_tools()


func _on_short_release(tiles: PackedInt32Array) -> void:
	preview.set_building(controller.get_board().get_level().spell(tiles))
	preview.fade_short()


func _on_tile(index: int) -> void:
	if is_instance_valid(_bus):
		_bus.tile_touched.emit(index)


## Completion is recorded by the owner; until then every word is saved for the opened day.
func _on_state_changed() -> void:
	board_view.refresh()
	wheel.set_locked(controller.is_complete())
	if _daily.save_board(_day, controller.get_board()) != OK:
		message_changed.emit("daily.puzzle.unavailable")
	else:
		message_changed.emit("")
	_refresh_tools()


func _on_result(result: AttemptResult) -> void:
	preview.show_result(result)
	var level: LevelData = controller.get_board().get_level()
	var cells: Array[Vector2i] = []
	for index: int in level.word_count():
		if level.word(index) == result.word:
			cells = level.word_cells(index)
			break
	if result.kind == AttemptResult.Kind.LEVEL:
		board_view.fly_word(
			result.cells_to_reveal, preview.get_global_transform() * (preview.size / 2), cells
		)
	elif result.kind == AttemptResult.Kind.ALREADY_FOUND and not cells.is_empty():
		board_view.highlight_word(cells)


func _on_letter_landed(cell: Vector2i) -> void:
	_celebration.spark(
		board_view.cell_global_position(cell), get_theme_color(&"PRIMARY", &"Palette")
	)


func _on_completed() -> void:
	wheel.set_locked(true)
	board_view.play_wave()
	if Tokens.reduced_motion:
		_finish()


func _on_wave_finished() -> void:
	if controller.is_complete():
		_celebration.confetti()
		_finish()


func _finish() -> void:
	if _announced:
		return
	_announced = true
	finished.emit()


func _on_shuffle() -> void:
	if _can_act() and wheel.shuffle(_rng):
		if is_instance_valid(_bus):
			_bus.shuffle_performed.emit(0)
		_refresh_tools()


func _on_hint(_kind: StringName) -> void:
	if not _can_act():
		return
	var owned: int = int(_economy.snapshot().get("items", {}).get("hint", 0))
	var price: Dictionary = (
		{"hint": 1} if owned > 0 else {"coins": _config.get_int(&"economy.price.hint")}
	)
	if not _economy.spend(HINT_REASON, price):
		message_changed.emit("daily.puzzle.not_enough")
		return
	var cell: Vector2i = HintLogic.next_cell(controller.get_board())
	if controller.hint():
		board_view.reveal_cell(cell, true)
	_refresh_tools()
	wallet_changed.emit()


func _can_act() -> bool:
	return (
		controller.get_board() != null
		and not controller.is_complete()
		and not wheel.is_locked()
		and not wheel.is_dragging()
	)


func _refresh_tools() -> void:
	var board: BoardState = controller.get_board()
	var active: bool = board != null and not board.is_complete()
	hint.visible = active
	shuffle.visible = active
	var owned: int = int(_economy.snapshot().get("items", {}).get("hint", 0))
	var price: int = _config.get_int(&"economy.price.hint")
	if not hint.catalog_mode:
		hint.configure(&"hint", owned, price)
	elif hint.count != owned or hint.price != price:
		hint.set_amounts(owned, price)


func _layout() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var rectangles: Dictionary[StringName, Rect2] = BoardView.play_area_rects(
		size, _host.layout_class, preview.get_combined_minimum_size().y, 0.0
	)
	if rectangles.is_empty():
		return
	var ring: Rect2 = rectangles[&"wheel"]
	var lane: Rect2 = rectangles[&"board"]
	board_view.position = Vector2(lane.position.x, Tokens.Space.S)
	board_view.size = Vector2(
		lane.size.x, maxf(0, ring.position.y - Tokens.Space.L - Tokens.Space.S)
	)
	wheel.position = ring.position
	wheel.size = ring.size
	var chip: Vector2 = preview.get_combined_minimum_size()
	chip.x = minf(ring.size.x * 0.6, chip.x + Tokens.Space.M * 2)
	preview.position = ring.get_center() - chip / 2.0
	preview.size = chip
	var left: float = (size.x - minf(size.x, Tokens.Layout.MAX_CONTENT_WIDTH)) / 2.0
	shuffle.size = shuffle.get_combined_minimum_size()
	shuffle.position = Vector2(left, ring.end.y - shuffle.size.y)
	hint.size = hint.get_combined_minimum_size()
	hint.position = Vector2(size.x - left - hint.size.x, ring.end.y - hint.size.y)


func _exit_tree() -> void:
	if is_instance_valid(_celebration):
		_celebration.queue_free()
