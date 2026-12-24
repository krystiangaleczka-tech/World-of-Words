extends ScreenScaffold
## Postcard album of every region. Campaign completion and postcard credits stay independent.

const SAVE_SCRIPT: Script = preload("res://services/save.gd")
const CONTENT_SCRIPT: Script = preload("res://services/content.gd")
const CONFIG_SCRIPT: Script = preload("res://services/config.gd")
var _save: SAVE_SCRIPT
var _content: CONTENT_SCRIPT
var _config: CONFIG_SCRIPT
var _nav: Node
var _art_resolver: Callable
var _mood: StringName = &""
var _catalog: LocaleCatalog = LocaleCatalog.new()
var _list: VBoxContainer
var _empty: StatePanel
var _summary: Label
var _stars: CurrencyPill
var _rows: Array[Dictionary] = []
var _headings: Array[Label] = []
var _complete: bool = false
var _current_card: Control
var _back_error: bool = false


## @api Nav supplies its current service identities; previews may inject an art resolver.
func configure(
	save: SAVE_SCRIPT,
	content: CONTENT_SCRIPT,
	config: CONFIG_SCRIPT,
	nav: Node,
	art_resolver: Callable = Callable()
) -> void:
	assert(not is_inside_tree())
	_save = save
	_content = content
	_config = config
	_nav = nav
	_art_resolver = art_resolver


## @api Mood of the player's island tints the album sky; empty keeps the plain surface.
func configure_mood(mood: StringName) -> void:
	assert(not is_inside_tree())
	_mood = mood


func _enter_tree() -> void:
	super._enter_tree()
	_catalog.register_all()
	if _list != null:
		call_deferred("refresh")


func _ready() -> void:
	if _nav == null:
		_save = Save
		_content = Content
		_config = Config
		_nav = Nav
	super._ready()
	if not _mood.is_empty():
		apply_sky(_mood)
	var back: IconButton = IconButton.new()
	back.name = "Back"
	back.configure_icon(preload("res://assets/icons/arrow-left.svg"), "journey.main.back")
	back.pressed.connect(_go_back)
	_stars = CurrencyPill.new()
	_stars.name = "Stars"
	_stars.kind = &"stars"
	top_bar = TopBar.new()
	top_bar.glass_title = true
	top_bar.configure([back], "journey.main.title", [_stars])
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Locations"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "LocationList"
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", Tokens.Space.M)
	scroll.add_child(_list)
	_empty = StatePanel.new()
	_empty.name = "Unavailable"
	_empty.configure(&"unavailable", "journey.main.unavailable", "journey.main.retry")
	body.add_child(_empty)
	_summary = CatalogSurface.label(&"Caption")
	_summary.name = "Summary"
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_summary)
	layout_class_changed.connect(_on_layout_class_changed)
	refresh()


## @api Refresh durable presentation only; no Save writes or campaign pack loads.
func refresh() -> void:
	if _list == null:
		return
	_clear_rows()
	_empty.show()
	_complete = false
	_back_error = false
	_stars.set_value(0, false)
	var state: Dictionary = _state()
	if not state.is_empty() and _populate(state):
		_stars.set_value(int(state.get("stars", 0)), false)
		_complete = int(state.get("highest_completed_slot", 0)) >= _content.slot_count()
		_empty.hide()
	_stars.fit_value()
	(_list.get_parent() as Control).visible = not _empty.visible
	_refresh_copy()
	_scroll_to_current.call_deferred()


## The player's island opens in view; earlier regions stay one swipe away.
func _scroll_to_current() -> void:
	if is_inside_tree() and not get_tree().process_frame.is_connected(_reveal_current):
		get_tree().process_frame.connect(_reveal_current, CONNECT_ONE_SHOT)


func _reveal_current() -> void:
	if is_inside_tree() and is_instance_valid(_current_card):
		(_list.get_parent() as ScrollContainer).ensure_control_visible(_current_card)


func _state() -> Dictionary:
	if (
		not is_instance_valid(_save)
		or not _save.is_loaded()
		or not is_instance_valid(_content)
		or not _content.is_loaded()
		or not is_instance_valid(_config)
		or not _config.has_key(&"meta.postcard.pieces")
	):
		return {}
	var total: int = _config.get_int(&"meta.postcard.pieces")
	if total < 1 or total > LocationPostcard.MAX_PIECES:
		return {}
	var view: Dictionary = _save.committed_view()
	if view.error != OK or view.sections.settings.language != _content.get_language():
		return {}
	return (
		view
		. sections
		. progress
		. by_lang
		. get(str(view.sections.settings.language), SaveSchema.LANGUAGE_STATE)
		. duplicate(true)
	)


func _populate(state: Dictionary) -> bool:
	var grid: GridContainer = null
	var region_id: String = ""
	var slot: int = 1
	while slot <= _content.slot_count():
		var location: Dictionary = _content.location_for_slot(slot)
		if (
			location.is_empty()
			or int(location.first) != slot
			or int(location.last) < slot
			or int(location.last) > _content.slot_count()
		):
			_clear_rows()
			return false
		var region: Dictionary = _content.region_for_slot(slot)
		if grid == null or str(region.get("id", "")) != region_id:
			region_id = str(region.get("id", ""))
			grid = _add_region(region)
		_add_location(grid, location, state)
		slot = int(location.last) + 1
	return not _rows.is_empty()


func _add_region(region: Dictionary) -> GridContainer:
	var heading: Label = CatalogSurface.label(&"Subtitle")
	heading.name = "Region_" + str(region.get("id", "campaign"))
	heading.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.set_meta(&"key", str(region.get("name_key", "")))
	heading.visible = not str(region.get("name_key", "")).is_empty()
	_list.add_child(heading)
	heading.add_theme_stylebox_override("normal", CatalogSurface.glass(self))
	_headings.append(heading)
	var grid: GridContainer = GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = _columns()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", Tokens.Space.S)
	grid.add_theme_constant_override("v_separation", Tokens.Space.S)
	_list.add_child(grid)
	return grid


func _columns() -> int:
	return Tokens.Album.COLUMNS_TABLET if layout_class == &"TABLET" else Tokens.Album.COLUMNS


func _add_location(grid: GridContainer, location: Dictionary, state: Dictionary) -> void:
	var first: int = int(location.first)
	var count: int = int(location.last) - first + 1
	var done: int = clampi(int(state.get("highest_completed_slot", 0)) - first + 1, 0, count)
	var locked: bool = int(state.get("current_slot", 1)) < first
	var total: int = _config.get_int(&"meta.postcard.pieces")
	var pieces: int = clampi(int(state.get("location_pieces", {}).get(location.id, 0)), 0, total)
	var card: AlbumCard = AlbumCard.new()
	card.name = "Location_" + str(location.id)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var status: StringName = &"locked" if locked else (&"complete" if done == count else &"current")
	card.configure(
		location.name_key if not str(location.name_key).is_empty() else "journey.location.title",
		status,
		_image(location),
		total,
		pieces
	)
	card.pressed.connect(_open_postcard.bind(first))
	grid.add_child(card)
	if status == &"current":
		_current_card = card
	_rows.append({"card": card, "first": first, "count": count, "done": done, "locked": locked})


func _image(location: Dictionary) -> Texture2D:
	if _art_resolver.is_valid():
		return _art_resolver.call(location.duplicate(true)) as Texture2D
	if str(location.postcard).is_empty():
		return null
	var path: String = "res://content".path_join(_content.get_language()).path_join(
		location.postcard
	)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _refresh_copy() -> void:
	if _summary == null:
		return
	_summary.text = (
		tr("journey.main.back_failed")
		if _back_error
		else (tr("journey.main.complete") if _complete else "")
	)
	_summary.visible = not _summary.text.is_empty()
	for heading: Label in _headings:
		heading.text = tr(str(heading.get_meta(&"key")))
	for row: Dictionary in _rows:
		row.card.caption_text = (
			tr("journey.location.unlock") % row.first
			if row.locked
			else tr("journey.location.levels") % [row.done, row.count]
		)


func _go_back() -> void:
	if is_instance_valid(_nav):
		_back_error = _nav.handle_back() != OK
		_refresh_copy()


func _clear_rows() -> void:
	_rows.clear()
	_headings.clear()
	_current_card = null
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.free()


func _on_layout_class_changed(_value: StringName) -> void:
	for child: Node in _list.get_children():
		if child is GridContainer:
			(child as GridContainer).columns = _columns()


func _notification(what: int) -> void:
	super._notification(what)
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh_copy()


func _exit_tree() -> void:
	_catalog.unregister()
	super._exit_tree()


func _open_postcard(slot: int) -> void:
	if is_instance_valid(_nav):
		_back_error = _nav.go_to_postcard(slot) != OK
		_refresh_copy()
