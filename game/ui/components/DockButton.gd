class_name DockButton
extends CatalogAction
## @api Icon over caption for the map dock, with an optional corner badge such as the streak.

const LOCK: Texture2D = preload("res://assets/icons/lock.svg")

@export var caption_text: String = "":
	set(value):
		caption_text = value
		_refresh_copy()
@export var badge_text: String = "":
	set(value):
		badge_text = value
		_refresh_copy()
@export var locked: bool = false:
	set(value):
		locked = value
		_refresh_copy()
		_refresh_theme()

var _glyph: Texture2D
var _icon: TextureRect
var _badge: Badge


## @api The key is the accessible name; caption_text may replace the visible caption.
func configure(glyph: Texture2D, key: String) -> void:
	_glyph = glyph
	text_key = key


func _build_content() -> void:
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", Tokens.Space.XS)
	_icon = CatalogSurface.icon(_glyph, Tokens.Space.XL)
	column.add_child(_icon)
	super._build_content()
	for side: String in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, Tokens.Space.S)
	_title_label.theme_type_variation = &"Caption"
	_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge = Badge.new()
	_badge.name = "DockBadge"
	add_child(_badge)
	_badge.minimum_size_changed.connect(_place_badge)
	resized.connect(_place_badge)


func _refresh_copy() -> void:
	super._refresh_copy()
	if _icon == null:
		return
	_icon.texture = LOCK if locked else _glyph
	if not caption_text.is_empty():
		_title_label.text = caption_text
	accessibility_description = caption_text
	_badge.text = badge_text
	_badge.visible = not badge_text.is_empty()
	_place_badge()


func _refresh_theme() -> void:
	super._refresh_theme()
	if _icon != null:
		var ink: Color = _palette(&"TEXT_MUTED" if locked else &"PRIMARY")
		_icon.modulate = ink
		_title_label.add_theme_color_override(
			"font_color", _palette(&"TEXT_MUTED" if locked else &"TEXT")
		)


func _place_badge() -> void:
	if _badge == null:
		return
	_badge.size = _badge.get_combined_minimum_size()
	_badge.position = Vector2(size.x - _badge.size.x * 0.75, -_badge.size.y * 0.35)
