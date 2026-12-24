class_name Celebration
extends Control
## @api One-shot confetti and landing sparks over a screen. Never blocks input or state.

const FX: String = "res://assets/art/fx/"

var _confetti: Array[CPUParticles2D] = []
var _sparks: Array[CPUParticles2D] = []
var _next_spark: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: int in 2:
		_confetti.append(_make_confetti(side))
	for index: int in LevelData.MAX_TILES:
		_sparks.append(_make_spark())


## @api Two cannons from the lower corners; skipped with reduced motion.
func confetti() -> void:
	if Tokens.reduced_motion or not is_inside_tree():
		return
	for side: int in _confetti.size():
		_confetti[side].position = Vector2(size.x * side, size.y * 0.72)
		_confetti[side].restart()
		_confetti[side].emitting = true


## @api Short star burst at a canvas-global point, tinted by the caller's accent.
func spark(point: Vector2, tint: Color) -> void:
	if Tokens.reduced_motion or not is_inside_tree() or not point.is_finite():
		return
	var burst: CPUParticles2D = _sparks[_next_spark]
	_next_spark = (_next_spark + 1) % _sparks.size()
	burst.position = get_global_transform().affine_inverse() * point
	burst.color = tint.lightened(Tokens.Fx.SPARK_LIGHTEN)
	burst.restart()
	burst.emitting = true


func _make_confetti(side: int) -> CPUParticles2D:
	var cannon: CPUParticles2D = CPUParticles2D.new()
	cannon.texture = load(FX + "confetti.png") as Texture2D
	cannon.emitting = false
	cannon.one_shot = true
	cannon.amount = Tokens.Ambience.CONFETTI
	cannon.lifetime = 3.4
	cannon.explosiveness = 0.86
	cannon.randomness = 0.6
	cannon.direction = Vector2(0.42 if side == 0 else -0.42, -1.0)
	cannon.spread = 24.0
	cannon.initial_velocity_min = 900.0
	cannon.initial_velocity_max = 1900.0
	cannon.gravity = Vector2(0, 1150)
	cannon.damping_min = 120.0
	cannon.damping_max = 320.0
	cannon.angle_max = 360.0
	cannon.angular_velocity_min = -420.0
	cannon.angular_velocity_max = 420.0
	cannon.scale_amount_min = 0.9
	cannon.scale_amount_max = 2.0
	var palette: Gradient = Gradient.new()
	palette.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	palette.colors = Tokens.Fx.CONFETTI
	var offsets: PackedFloat32Array = PackedFloat32Array()
	for index: int in palette.colors.size():
		offsets.append(float(index) / palette.colors.size())
	palette.offsets = offsets
	cannon.color_initial_ramp = palette
	add_child(cannon)
	return cannon


func _make_spark() -> CPUParticles2D:
	var burst: CPUParticles2D = CPUParticles2D.new()
	burst.texture = load(FX + "star.png") as Texture2D
	burst.emitting = false
	burst.one_shot = true
	burst.amount = Tokens.Ambience.SPARKS
	burst.lifetime = 0.55
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.initial_velocity_min = 90.0
	burst.initial_velocity_max = 330.0
	burst.gravity = Vector2.ZERO
	burst.damping_min = 260.0
	burst.damping_max = 420.0
	burst.scale_amount_min = 0.35
	burst.scale_amount_max = 0.95
	var fade: Gradient = Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.0)])
	burst.color_ramp = fade
	add_child(burst)
	return burst
