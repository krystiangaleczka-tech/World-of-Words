class_name CompletionMedal
extends Control
## @api Accent rosette with one glyph for success cards. Decorative; play() pops it once.

const STAR: Texture2D = preload("res://assets/icons/star.svg")

@export var glyph: Texture2D = STAR:
	set(value):
		glyph = value
		queue_redraw()
var _pop: Tween
var _scale: float = 1.0:
	set(value):
		_scale = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * Tokens.Medal.SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


## @api Spring pop; a still rosette with reduced motion.
func play() -> void:
	if _pop != null:
		_pop.kill()
	_scale = 1.0
	if Tokens.reduced_motion or not is_inside_tree():
		return
	_scale = Tokens.Medal.POP_FROM
	_pop = create_tween().set_trans(Tokens.Ease.SPRING.x).set_ease(Tokens.Ease.SPRING.y)
	_pop.tween_property(self, "_scale", 1.0, Tokens.dur(Tokens.Motion.SLOW))


func _draw() -> void:
	var accent: Color = get_theme_color(&"PRIMARY", &"Palette")
	var centre: Vector2 = size / 2.0
	var radius: float = Tokens.Medal.SIZE / 2.0 * _scale
	var rim: Color = accent.lightened(Tokens.Medal.RIM_LIGHTEN)
	for index: int in Tokens.Medal.PETALS:
		var petal: Vector2 = Vector2.from_angle(index * TAU / Tokens.Medal.PETALS)
		draw_circle(
			centre + petal * radius * Tokens.Medal.PETAL_REACH,
			radius * Tokens.Medal.PETAL,
			rim,
			true,
			-1.0,
			true
		)
	draw_circle(centre, radius * Tokens.Medal.DISC, accent, true, -1.0, true)
	var side: float = radius * Tokens.Medal.GLYPH
	draw_texture_rect(
		glyph,
		Rect2(centre - Vector2.ONE * side / 2.0, Vector2.ONE * side),
		false,
		get_theme_color(&"ON_PRIMARY", &"Palette")
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _exit_tree() -> void:
	if _pop != null:
		_pop.kill()
		_pop = null
	_scale = 1.0
