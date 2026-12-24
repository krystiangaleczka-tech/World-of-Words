class_name LivingBackdrop
extends Control
## @api Painted landscape with a slow drift and ambient particles matching the island mood.
## Purely decorative: ignores input, stops with reduced motion and hides in high contrast.

const FX: String = "res://assets/art/fx/"

var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
var _theme_name: StringName = &""
var _mood: StringName = &""
var _particles: CPUParticles2D
var _time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout_particles)
	_build_particles()


## @api Theme picks the particle kind by day and dusk; night and winter override it.
func configure(art: Texture2D, theme_name: StringName, mood: StringName) -> void:
	texture = art
	_theme_name = theme_name
	_mood = mood
	if is_node_ready():
		_build_particles()


func _draw() -> void:
	if texture == null or size.x <= 0 or size.y <= 0:
		return
	var art: Vector2 = texture.get_size()
	var zoom: float = 1.0
	var sway: Vector2 = Vector2.ZERO
	if not Tokens.reduced_motion:
		var phase: float = _time * TAU / Tokens.Ambience.DRIFT_SECONDS
		zoom = 1.0 + (Tokens.Ambience.DRIFT_SCALE - 1.0) * (0.75 - 0.25 * cos(phase))
		sway = Vector2(sin(phase * 0.5), cos(phase * 0.35)) * 0.5
	var scale_up: float = maxf(size.x / art.x, size.y / art.y) * zoom
	var shown: Vector2 = art * scale_up
	var spare: Vector2 = shown - size
	draw_texture_rect(texture, Rect2(-spare / 2.0 - spare * sway * 0.5, shown), false)


func _process(delta: float) -> void:
	var still: bool = Tokens.reduced_motion
	if is_instance_valid(_particles):
		_particles.visible = not still
	if still:
		return
	_time += delta
	queue_redraw()


func _build_particles() -> void:
	if is_instance_valid(_particles):
		_particles.free()
	if _mood.is_empty():
		return
	_particles = CPUParticles2D.new()
	add_child(_particles)
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.randomness = 1.0
	_particles.angle_max = 360.0
	if _mood == &"night":
		_fireflies()
	elif _mood == &"winter":
		_snow()
	else:
		_drifting(
			"petal" if _theme_name == &"orchard" else ("leaf" if _theme_name == &"lake" else "glow")
		)
	_layout_particles()
	_particles.preprocess = _particles.lifetime


func _fireflies() -> void:
	_particles.texture = load(FX + "glow.png") as Texture2D
	_particles.amount = Tokens.Ambience.FIREFLIES
	_particles.lifetime = 7.0
	_particles.gravity = Vector2(0, -4)
	_particles.spread = 180.0
	_particles.initial_velocity_min = 6.0
	_particles.initial_velocity_max = 22.0
	_particles.scale_amount_min = 0.35
	_particles.scale_amount_max = 0.95
	_particles.color = Tokens.Fx.FIREFLY
	_particles.color_ramp = _pulse_ramp()


func _snow() -> void:
	_particles.texture = load(FX + "snow.png") as Texture2D
	_particles.amount = Tokens.Ambience.SNOWFLAKES
	_particles.lifetime = 14.0
	_particles.gravity = Vector2.ZERO
	_particles.direction = Vector2(0.2, 1.0)
	_particles.spread = 14.0
	_particles.initial_velocity_min = 90.0
	_particles.initial_velocity_max = 190.0
	_particles.scale_amount_min = 0.35
	_particles.scale_amount_max = 1.1
	_particles.color = Tokens.Fx.SNOW


func _drifting(sprite: String) -> void:
	_particles.texture = load(FX + sprite + ".png") as Texture2D
	_particles.amount = Tokens.Ambience.PARTICLES
	_particles.lifetime = 16.0
	_particles.gravity = Vector2.ZERO
	_particles.direction = Vector2(0.55, 1.0)
	_particles.spread = 24.0
	_particles.angular_velocity_min = -70.0
	_particles.angular_velocity_max = 70.0
	if sprite == "glow":
		_particles.initial_velocity_min = 10.0
		_particles.initial_velocity_max = 36.0
		_particles.direction = Vector2(1.0, -0.5)
		_particles.scale_amount_min = 0.12
		_particles.scale_amount_max = 0.32
		_particles.color = Tokens.Fx.POLLEN
		_particles.color_ramp = _pulse_ramp()
		return
	_particles.initial_velocity_min = 70.0
	_particles.initial_velocity_max = 150.0
	_particles.scale_amount_min = 0.6
	_particles.scale_amount_max = 1.25
	_particles.color = Tokens.Fx.PETAL if sprite == "petal" else Tokens.Fx.LEAF


func _pulse_ramp() -> Gradient:
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	ramp.colors = PackedColorArray(
		[
			Color.TRANSPARENT,
			Color.WHITE,
			Color(Color.WHITE, 0.35),
			Color.WHITE,
			Color(Color.WHITE, 0.0)
		]
	)
	return ramp


func _layout_particles() -> void:
	queue_redraw()
	if not is_instance_valid(_particles):
		return
	var falling: bool = _mood == &"winter" or _particles.initial_velocity_max > 60.0
	_particles.position = Vector2(size.x / 2.0, -20.0 if falling else size.y * 0.55)
	_particles.emission_rect_extents = Vector2(size.x * 0.62, 10.0 if falling else size.y * 0.40)
