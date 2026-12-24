class_name AlbumCard
extends CatalogAction
## @api Album entry: postcard with its pieces, island name and one status line.

const STATES: Array[StringName] = [&"locked", &"current", &"complete"]

var location_state: StringName = &"locked"
var caption_text: String = "":
	set(value):
		caption_text = value
		_refresh_copy()
var _image: Texture2D
var _total: int = 1
var _pieces: int = 0
var _postcard: LocationPostcard


## @api Null image keeps the entry usable while a content pack has no artwork yet.
func configure(key: String, status: StringName, image: Texture2D, total: int, pieces: int) -> Error:
	if key.strip_edges().is_empty() or status not in STATES:
		return ERR_INVALID_PARAMETER
	text_key = key
	location_state = status
	_image = image
	_total = total
	_pieces = pieces
	disabled = status == &"locked"
	highlighted = status == &"current"
	return OK


func _build_content() -> void:
	for side: String in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, Tokens.Space.S)
	_postcard = LocationPostcard.new()
	_postcard.name = "Postcard"
	_postcard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_postcard.visible = _postcard.configure(_image, _total, _pieces, &"full") == OK
	column.add_child(_postcard)
	super._build_content()
	_title_label.name = "Title"
	_title_label.theme_type_variation = &"Body"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.name = "Caption"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _refresh_copy() -> void:
	super._refresh_copy()
	if _subtitle_label == null:
		return
	_subtitle_label.text = caption_text
	_subtitle_label.visible = not caption_text.is_empty()
	accessibility_description = caption_text


func _refresh_theme() -> void:
	super._refresh_theme()
	if _title_label != null:
		_title_label.add_theme_color_override(
			"font_color", _palette(&"TEXT_MUTED" if disabled else &"TEXT")
		)
