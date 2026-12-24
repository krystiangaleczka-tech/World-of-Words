class_name CeramicPaint
extends RefCounted
## @api Shared ceramic drawing: a raised face over a darker edge, or a translucent inset well.
## Owners keep one instance and reuse its boxes, so drawing never allocates styles.

const CAP_HEIGHT: float = 0.70

var _edge: StyleBoxFlat = StyleBoxFlat.new()
var _face: StyleBoxFlat = StyleBoxFlat.new()
var _gloss: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	for box: StyleBoxFlat in [_edge, _face, _gloss]:
		box.anti_aliasing = true
		box.corner_detail = Tokens.Ceramic.CORNER_DETAIL
	_gloss.draw_center = false


## @api Raised tile. Depth is the visible thickness below the face, in pixels.
func raised(
	canvas: CanvasItem, rect: Rect2, face: Color, radius: float, depth: float, shadow: int = 0
) -> void:
	_edge.bg_color = face.darkened(Tokens.Ceramic.EDGE_SHADE)
	_edge.set_corner_radius_all(int(radius))
	_edge.set_border_width_all(0)
	_edge.shadow_size = shadow
	_edge.shadow_offset = Vector2(0, shadow * 0.5)
	_edge.shadow_color = Tokens.Ceramic.WHEEL_SHADOW_COLOR if shadow > 0 else Color.TRANSPARENT
	canvas.draw_style_box(_edge, rect)
	var top: Rect2 = Rect2(rect.position, Vector2(rect.size.x, maxf(rect.size.y - depth, 0)))
	_face.bg_color = face
	_face.set_corner_radius_all(int(radius))
	_face.set_border_width_all(0)
	canvas.draw_style_box(_face, top)
	var line: int = maxi(int(depth * 0.45), 1)
	_gloss.set_corner_radius_all(int(radius))
	_gloss.set_border_width_all(0)
	_gloss.border_width_top = line
	_gloss.border_color = Tokens.Ceramic.GLOSS
	_gloss.border_blend = true
	canvas.draw_style_box(_gloss, top)


## @api Empty well: translucent fill, crisp rim and a soft inner shade along the top edge.
func well(
	canvas: CanvasItem, rect: Rect2, fill: Color, rim: Color, radius: float, width: int
) -> void:
	_face.bg_color = fill
	_face.set_corner_radius_all(int(radius))
	_face.set_border_width_all(width)
	_face.border_color = rim
	canvas.draw_style_box(_face, rect)
	var inner: Rect2 = rect.grow(-width)
	_gloss.set_corner_radius_all(int(maxf(radius - width, 0)))
	_gloss.set_border_width_all(0)
	_gloss.border_width_top = maxi(int(rect.size.y * Tokens.Ceramic.DEPTH_RATIO), 1)
	_gloss.border_color = Tokens.Ceramic.INSET
	_gloss.border_blend = true
	canvas.draw_style_box(_gloss, inner)


## @api Centred single glyph; optical centring uses the real glyph metrics of the font size.
static func letter(
	canvas: CanvasItem, font: Font, text: String, centre: Vector2, font_size: int, ink: Color
) -> void:
	if font_size <= 0 or text.is_empty():
		return
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# Capital height is steadier than ascent for a serif face with Polish diacritics.
	var baseline: float = font_size * CAP_HEIGHT / 2.0
	canvas.draw_string(
		font,
		centre + Vector2(-width / 2.0, baseline),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		ink
	)
