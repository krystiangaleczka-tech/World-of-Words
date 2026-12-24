class_name IslandHome
extends ScreenScaffold
## The sky map: sixteen floating islands from the first level at the bottom to the last at the
## top. The saved slot is the single Play destination; the dock opens the album and the daily.

const ECONOMY_SCRIPT: Script = preload("res://services/economy.gd")
const DAILY_SCRIPT: Script = preload("res://services/daily.gd")

var _artwork: CampaignIslands
var _slot: int
var _nav: Node
var _economy: ECONOMY_SCRIPT
var _daily: DAILY_SCRIPT
var _scroll: ScrollContainer
var _canvas: SkyCanvas
var _markers: Array[IslandMarker] = []
var _play: PrimaryButton
var _album: DockButton
var _today: DockButton
var _status: Label
var _coins: CurrencyPill
var _catalog: LocaleCatalog = LocaleCatalog.new()
var _status_key: String = ""


func configure_islands(artwork: CampaignIslands, slot: int, nav: Node) -> void:
	_artwork = artwork
	_slot = slot
	_nav = nav


## @api Optional owners for the coin balance and the daily entry.
func configure_dock(economy: ECONOMY_SCRIPT, daily: DAILY_SCRIPT) -> void:
	_economy = economy
	_daily = daily


func _enter_tree() -> void:
	super._enter_tree()
	_catalog.register_all()


func _ready() -> void:
	super._ready()
	if not CatalogSurface.is_high_contrast(self):
		theme = CatalogSurface.accent_theme(_current().accent())
	_build_map()
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_header()
	var gap: Control = Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(gap)
	_status = CatalogSurface.label(&"Subtitle")
	_status.name = "Status"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_child(_status)
	_status.add_theme_stylebox_override("normal", CatalogSurface.glass(self))
	_build_dock()
	if _finished():
		_status_key = "home.islands.finished"
	_refresh_copy()
	resized.connect(_layout_map)
	_layout_map()
	_scroll_to_current.call_deferred()


func _build_map() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "Islands"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = Tokens.Touch.DRAG_SLOP
	add_child(_scroll)
	move_child(_scroll, _safe.get_index())
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas = SkyCanvas.new()
	_canvas.name = "IslandMap"
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_canvas)
	for index: int in _artwork.islands.size():
		var marker: IslandMarker = IslandMarker.new()
		marker.configure(_artwork.islands[index], _slot, _artwork.islands.back().last)
		marker.phase = float(index) / CampaignIslands.THEMES.size()
		marker.pressed.connect(_open_island.bind(marker))
		_canvas.add_child(marker)
		_markers.append(marker)


func _build_header() -> void:
	_coins = CurrencyPill.new()
	_coins.name = "Coins"
	_coins.kind = &"coins"
	var settings: IconButton = IconButton.new()
	settings.name = "Settings"
	settings.configure_icon(preload("res://assets/icons/settings.svg"), "home.nav.settings")
	settings.disabled = not _nav.settings_available()
	settings.pressed.connect(_open_settings)
	top_bar = TopBar.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wallet: bool = is_instance_valid(_economy) and _economy.is_ready()
	var leading: Array[Control] = []
	if wallet:
		leading.append(_coins)
	else:
		add_child(_coins)
		_coins.visible = false
	top_bar.configure(leading, "", [settings])
	if wallet:
		_coins.set_value(int(_economy.snapshot()["coins"]), false)
		_coins.fit_value()


func _build_dock() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Dock"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Tokens.Space.S)
	_album = DockButton.new()
	_album.name = "Album"
	_album.configure(preload("res://assets/icons/mail.svg"), "home.dock.album")
	_album.custom_minimum_size.x = Tokens.SkyMap.DOCK_WIDTH
	_album.pressed.connect(_open_album)
	row.add_child(_album)
	_play = PrimaryButton.new()
	_play.name = "Play"
	_play.text_key = "home.main.play"
	_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play.pressed.connect(_continue_campaign)
	row.add_child(_play)
	_today = DockButton.new()
	_today.name = "Daily"
	_today.configure(preload("res://assets/icons/calendar-days.svg"), "home.dock.daily")
	_today.custom_minimum_size.x = Tokens.SkyMap.DOCK_WIDTH
	_today.pressed.connect(_open_daily)
	_today.visible = is_instance_valid(_daily) and _daily.is_available()
	row.add_child(_today)
	bottom = row


func _finished() -> bool:
	return _slot > _artwork.islands.back().last


func _current_index() -> int:
	return _artwork.index_for_slot(clampi(_slot, 1, _artwork.islands.back().last))


func _current() -> CampaignIslands.Island:
	return _artwork.islands[_current_index()]


## Islands alternate sides on the way up; the player's island is larger and closer to the middle.
func _layout_map() -> void:
	if _canvas == null or size.x <= 0:
		return
	var count: int = _markers.size()
	var height: float = (
		Tokens.SkyMap.TOP_PAD + (count - 1) * Tokens.SkyMap.SPACING + Tokens.SkyMap.BOTTOM_PAD
	)
	_canvas.custom_minimum_size.y = maxf(height, size.y)
	_canvas.size = Vector2(size.x, _canvas.custom_minimum_size.y)
	var centres: PackedVector2Array = PackedVector2Array()
	for index: int in count:
		var marker: IslandMarker = _markers[index]
		var wide: bool = marker.state == IslandMarker.State.CURRENT
		var width: float = minf(
			Tokens.SkyMap.CURRENT_WIDTH if wide else Tokens.SkyMap.ISLAND_WIDTH, size.x
		)
		var side: float = Tokens.SkyMap.SIDE_OFFSET * (0.4 if wide else 1.0)
		var centre: Vector2 = Vector2(
			size.x / 2.0 + (side if index % 2 == 1 else -side) * minf(size.x, 1080.0),
			_canvas.size.y - Tokens.SkyMap.BOTTOM_PAD - index * Tokens.SkyMap.SPACING
		)
		marker.size = Vector2(width, IslandMarker.height_for(width))
		marker.position = centre - marker.size / 2.0
		centres.append(centre)
	_canvas.configure(_artwork.islands, centres, _current_index())


func _scroll_to_current() -> void:
	if _scroll == null or not is_inside_tree():
		return
	var marker: IslandMarker = _markers[_current_index()]
	_scroll.scroll_vertical = roundi(
		marker.position.y + marker.size.y / 2.0 - size.y * Tokens.SkyMap.FOCUS_RATIO
	)


func _refresh_copy() -> void:
	if _play == null:
		return
	# After the last level the main button leads to the puzzle that is new every day.
	var daily_open: bool = is_instance_valid(_daily) and _daily.is_unlocked()
	_play.disabled = _finished() and not daily_open
	_play.highlighted = not _finished()
	_play.value_text = (
		tr("daily.main.title" if daily_open else "home.main.play")
		if _finished()
		else tr("home.islands.play_level") % _slot
	)
	_status.text = tr(_status_key) if not _status_key.is_empty() else ""
	_status.visible = not _status_key.is_empty()
	_album.locked = not _nav.home_unlocked()
	_today.locked = not is_instance_valid(_daily) or not _daily.is_unlocked()
	if not _today.visible:
		return
	if _today.locked:
		_today.caption_text = tr("home.dock.daily_locked") % _daily.unlock_slot()
		return
	_today.caption_text = tr("home.dock.daily")
	_today.highlighted = not _daily.is_done_today()
	_today.badge_text = str(_daily.streak()) if _daily.streak() > 0 else ""


func _open_island(marker: IslandMarker) -> void:
	match marker.state:
		IslandMarker.State.CURRENT:
			_continue_campaign()
		IslandMarker.State.COMPLETE:
			_nav.go_to_postcard(marker.island().first)
		_:
			_nav.enqueue_toast("home.toast.island_locked")


func _continue_campaign() -> void:
	if _finished():
		_open_daily()
		return
	if not _play.disabled and _nav.go_to_level(_slot) != OK:
		_status_key = "home.main.route_failed"
		_refresh_copy()


func _open_album() -> void:
	if _album.locked:
		_nav.enqueue_toast("home.toast.album_locked")
		return
	_nav.go_to_screen(_nav.Screen.JOURNEY)


func _open_daily() -> void:
	if _today.locked:
		_nav.enqueue_toast("home.toast.daily_locked")
		return
	_nav.go_to_screen(_nav.Screen.DAILY)


func _open_settings() -> void:
	_nav.go_to_screen(_nav.Screen.SETTINGS)


func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_instance_valid(_play):
		_refresh_copy()


func _exit_tree() -> void:
	super._exit_tree()
	_catalog.unregister()
