class_name IslandMarker
extends BaseButton
## @api One floating island of the sky map with its name plate and progress.
## Callers own navigation; the marker only reports presses.

enum State { LOCKED, CURRENT, COMPLETE }

const LOCK: Texture2D = preload("res://assets/icons/lock.svg")
const CHECK: Texture2D = preload("res://assets/icons/check.svg")
const ASPECT: float = 1.5
const PLATE_OVERLAP: float = 0.17

var state: State = State.LOCKED
var phase: float = 0.0
var _island: CampaignIslands.Island
var _done: int = 0
var _texture: Texture2D
var _plate: PanelContainer
var _name: Label
var _detail: Label
var _icon: TextureRect
var _bar: CatalogProgressBar
var _copy: LevelCopy = LevelCopy.new()


## @api Completed levels are clamped to the island; the first unfinished island is current.
func configure(island: CampaignIslands.Island, slot: int, slots: int) -> void:
	_island = island
	_done = clampi(slot - island.first, 0, island.level_count())
	if slot > island.last or slot > slots:
		state = State.COMPLETE
		_done = island.level_count()
	elif slot >= island.first:
		state = State.CURRENT
	name = "Island_" + island.id.to_pascal_case()


func _ready() -> void:
	_copy.register()
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_ALL
	_texture = _island.marker()
	if not CatalogSurface.is_high_contrast(self):
		theme = CatalogSurface.accent_theme(_island.accent())
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", Tokens.Space.XS)
	_plate.add_child(column)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Tokens.Space.S)
	column.add_child(row)
	_icon = CatalogSurface.icon(LOCK if state == State.LOCKED else CHECK, Tokens.Type.LABEL)
	_icon.visible = state != State.CURRENT
	row.add_child(_icon)
	_name = CatalogSurface.label(&"Subtitle")
	_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(_name)
	_detail = CatalogSurface.label(&"Caption")
	_detail.autowrap_mode = TextServer.AUTOWRAP_OFF
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.visible = state != State.COMPLETE
	column.add_child(_detail)
	_bar = CatalogProgressBar.new()
	_bar.visible = state == State.CURRENT
	column.add_child(_bar)
	_bar.set_value(float(_done) / _island.level_count(), false)
	resized.connect(_layout)
	_plate.minimum_size_changed.connect(_layout)
	_refresh_copy()
	_refresh_theme()
	_layout()


func island() -> CampaignIslands.Island:
	return _island


func _refresh_copy() -> void:
	if _name == null:
		return
	_name.text = tr(_island.name_key)
	if state == State.LOCKED:
		_detail.text = tr("home.islands.unlocks") % _island.first
	else:
		_detail.text = "%d / %d" % [_done, _island.level_count()]
	accessibility_name = _island.name_key
	accessibility_description = (
		tr("home.islands.complete") if state == State.COMPLETE else _detail.text
	)


func _refresh_theme() -> void:
	if _plate == null:
		return
	var box: StyleBoxFlat = CatalogSurface.panel(self, Tokens.Space.S, Tokens.Radius.M, &"MID")
	box.content_margin_left = Tokens.Space.M
	box.content_margin_right = Tokens.Space.M
	if state != State.CURRENT and not CatalogSurface.is_high_contrast(self):
		box.bg_color.a = Tokens.SkyMap.LOCKED_TINT.a
	_plate.add_theme_stylebox_override("panel", box)
	_icon.modulate = get_theme_color(
		&"TEXT_MUTED" if state == State.LOCKED else &"SUCCESS", &"Palette"
	)
	_name.add_theme_color_override(
		"font_color",
		get_theme_color(&"TEXT_MUTED" if state == State.LOCKED else &"TEXT", &"Palette")
	)


func _layout() -> void:
	if _plate == null:
		return
	_plate.size = _plate.get_combined_minimum_size()
	_plate.position = Vector2(
		(size.x - _plate.size.x) / 2.0, size.x / ASPECT * (1.0 - PLATE_OVERLAP)
	)
	pivot_offset = size / 2.0


## @api Height needed for the artwork plus the overlapping plate.
static func height_for(width: float) -> float:
	return width / ASPECT + Tokens.Touch.MIN_TARGET * 0.5


func _process(delta: float) -> void:
	if Tokens.reduced_motion or not is_visible_in_tree():
		return
	phase = fmod(phase + delta / Tokens.SkyMap.BOB_SECONDS, 1.0)
	queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	var lift: float = 0.0 if Tokens.reduced_motion else sin(phase * TAU) * Tokens.SkyMap.BOB
	var art: Rect2 = Rect2(Vector2(0, lift), Vector2(size.x, size.x / ASPECT))
	if button_pressed or is_pressed():
		art = art.grow(-size.x * (1.0 - Tokens.Action.PRESS_SCALE) / 2.0)
	var tint: Color = Tokens.SkyMap.LOCKED_TINT if state == State.LOCKED else Color.WHITE
	draw_texture_rect(_texture, art, false, tint)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh_copy()
	elif what == NOTIFICATION_THEME_CHANGED:
		_refresh_theme()


func _exit_tree() -> void:
	_copy.unregister()
