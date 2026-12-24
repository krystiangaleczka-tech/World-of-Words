class_name CalendarMonth
extends Control
## @api Drawn month grid of daily results. Presentation only: the caller supplies copied state.

const COLUMNS: int = 7
const CHECK: Texture2D = preload("res://assets/icons/check.svg")
const FROZEN: Texture2D = preload("res://assets/icons/snowflake.svg")

var _year: int = 1970
var _month: int = 1
var _today: String = ""
var _state: Dictionary = {}


## @api Redraw for a month; state is the copied daily save section.
func configure(year: int, month: int, today: String, state: Dictionary) -> void:
	_year = year
	_month = month
	_today = today
	_state = state.duplicate(true)
	update_minimum_size()
	queue_redraw()


func rows() -> int:
	return ceili(float(_offset() + DailyRules.days_in_month(_year, _month)) / COLUMNS)


func _get_minimum_size() -> Vector2:
	return Vector2(0, Tokens.Calendar.HEADER + rows() * Tokens.Calendar.ROW)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_THEME_CHANGED, NOTIFICATION_TRANSLATION_CHANGED, NOTIFICATION_RESIZED]:
		queue_redraw()


func _offset() -> int:
	return DailyRules.weekday("%04d-%02d-01" % [_year, _month])


func _draw() -> void:
	if _state.is_empty():
		return
	var column: float = size.x / COLUMNS
	var font: Font = get_theme_font(&"NUMERIC", &"Type")
	var caption: Font = get_theme_font(&"CAPTION", &"Type")
	var caption_size: int = get_theme_font_size(&"CAPTION", &"Type")
	for day: int in COLUMNS:
		var name_text: String = tr("daily.weekday.d%d" % day)
		draw_string(
			caption,
			Vector2(day * column, Tokens.Calendar.HEADER * 0.65),
			name_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			column,
			caption_size,
			get_theme_color(&"TEXT_MUTED", &"Palette")
		)
	var radius: float = minf(column, Tokens.Calendar.ROW) * Tokens.Calendar.DISC_RATIO
	for index: int in DailyRules.days_in_month(_year, _month):
		var key: String = "%04d-%02d-%02d" % [_year, _month, index + 1]
		var place: int = _offset() + index
		var centre: Vector2 = Vector2(
			(place % COLUMNS + 0.5) * column,
			Tokens.Calendar.HEADER + (floori(float(place) / COLUMNS) + 0.5) * Tokens.Calendar.ROW
		)
		_draw_day(key, index + 1, centre, radius, font)


func _draw_day(key: String, day: int, centre: Vector2, radius: float, font: Font) -> void:
	var primary: Color = get_theme_color(&"PRIMARY", &"Palette")
	var done: bool = DailyRules.is_completed(_state, key)
	var frozen: bool = DailyRules.is_frozen(_state, key)
	if done:
		draw_circle(centre, radius, primary, true, -1.0, true)
	elif frozen:
		draw_circle(centre, radius, get_theme_color(&"SURFACE_ALT", &"Palette"), true, -1.0, true)
	if key == _today:
		draw_arc(
			centre,
			radius + Tokens.Space.XS,
			0,
			TAU,
			Tokens.Calendar.RING_POINTS,
			primary,
			Tokens.Calendar.RING,
			true
		)
	if done or frozen:
		var side: float = radius * 1.15
		draw_texture_rect(
			CHECK if done else FROZEN,
			Rect2(centre - Vector2.ONE * side / 2.0, Vector2.ONE * side),
			false,
			get_theme_color(&"ON_PRIMARY" if done else &"PRIMARY", &"Palette")
		)
		return
	var text: String = str(day)
	var font_size: int = get_theme_font_size(&"NUMERIC", &"Type")
	var extent: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline: float = (
		centre.y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	)
	draw_string(
		font,
		Vector2(centre.x - extent.x / 2.0, baseline),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		get_theme_color(&"TEXT" if key == _today else &"TEXT_MUTED", &"Palette")
	)
