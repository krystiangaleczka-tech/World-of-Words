class_name DailyStat
extends PanelContainer
## @api Icon, large number and caption for passive figures such as the streak.

var _glyph: Texture2D
var _key: String = ""
var _value: int = 0
var _icon: TextureRect
var _number: Label
var _caption: Label
var _refreshing: bool = false


## @api Key is the caption and accessible name.
func configure(glyph: Texture2D, key: String) -> void:
	_glyph = glyph
	_key = key


func set_value(value: int) -> void:
	_value = value
	_refresh_copy()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Tokens.Space.S)
	add_child(row)
	_icon = CatalogSurface.icon(_glyph, Tokens.Space.XL)
	row.add_child(_icon)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	_number = CatalogSurface.label(&"Subtitle")
	_number.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(_number)
	_caption = CatalogSurface.label(&"Caption")
	_caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(_caption)
	_refresh_copy()
	_refresh_theme()


func _refresh_copy() -> void:
	if _number == null:
		return
	_number.text = str(_value)
	_caption.text = tr(_key)
	accessibility_name = _key
	accessibility_description = str(_value)


func _refresh_theme() -> void:
	if _icon == null or _refreshing:
		return
	_refreshing = true
	var box: StyleBoxFlat = CatalogSurface.panel(self, Tokens.Space.S, Tokens.Radius.M, &"NONE")
	box.bg_color = get_theme_color(&"SURFACE_ALT", &"Palette")
	add_theme_stylebox_override("panel", box)
	_icon.modulate = get_theme_color(&"PRIMARY", &"Palette")
	_refreshing = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh_copy()
	elif what == NOTIFICATION_THEME_CHANGED:
		_refresh_theme()
