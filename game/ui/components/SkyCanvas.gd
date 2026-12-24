class_name SkyCanvas
extends Control
## @api Scrolling sky behind the island map: mood gradient, stars, clouds and the dotted route.
## Pure drawing; the owner supplies island centres and how far the route is open.

const CLOUDS: Array[Texture2D] = [
	preload("res://assets/art/islands/cloud-1.webp"),
	preload("res://assets/art/islands/cloud-2.webp"),
	preload("res://assets/art/islands/cloud-3.webp")
]
const CLOUD_SEED: int = 500
const CLOUD_WIDTH: float = 420.0

var _stops: Array[Dictionary] = []
var _route: Curve2D = Curve2D.new()
var _open_length: float = 0.0
var _stars: PackedVector3Array = PackedVector3Array()
var _clouds: Array[Dictionary] = []
var _sky: Texture2D
var _time: float = 0.0
var _solid: bool = false
var _band: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


## @api Centres run from the first island upward; current is the index of the player's island.
func configure(
	islands: Array[CampaignIslands.Island], centres: PackedVector2Array, current: int
) -> void:
	_solid = CatalogSurface.is_high_contrast(self)
	_route.clear_points()
	for index: int in centres.size():
		var bend: Vector2 = Vector2(0, Tokens.SkyMap.SPACING * 0.42)
		_route.add_point(centres[index], bend, -bend)
	_open_length = (
		_route.get_closest_offset(centres[clampi(current, 0, centres.size() - 1)])
		if not centres.is_empty()
		else 0.0
	)
	_build_sky(islands, centres)
	_scatter(islands, centres)
	queue_redraw()


func _build_sky(islands: Array[CampaignIslands.Island], centres: PackedVector2Array) -> void:
	_stops.clear()
	for index: int in islands.size():
		var tone: PackedColorArray = Tokens.sky(islands[index].mood)
		var step: int = index % CampaignIslands.THEMES.size()
		var blend: float = float(step) / (CampaignIslands.THEMES.size() - 1)
		_stops.append(
			{"at": centres[index].y / size.y, "color": tone[1].lerp(tone[0], blend * 0.85)}
		)
	_stops.reverse()
	var gradient: Gradient = Gradient.new()
	var offsets: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	for stop: Dictionary in _stops:
		offsets.append(clampf(stop["at"], 0.0, 1.0))
		colors.append(stop["color"])
	gradient.offsets = offsets
	gradient.colors = colors
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 1024
	texture.fill_to = Vector2.DOWN
	_sky = texture


func _scatter(islands: Array[CampaignIslands.Island], centres: PackedVector2Array) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = CLOUD_SEED
	_stars.clear()
	_clouds.clear()
	var night: Array[float] = []
	for index: int in islands.size():
		if islands[index].mood == &"night":
			night.append(centres[index].y)
	if not night.is_empty():
		var top: float = night.min() - Tokens.SkyMap.SPACING * 0.7
		var bottom: float = night.max() + Tokens.SkyMap.SPACING * 0.5
		for index: int in Tokens.SkyMap.STARS:
			_stars.append(Vector3(rng.randf() * size.x, rng.randf_range(top, bottom), rng.randf()))
	for index: int in islands.size():
		var dark: bool = islands[index].mood == &"night"
		for side: int in 2:
			_clouds.append(
				{
					"texture": CLOUDS[rng.randi_range(0, CLOUDS.size() - 1)],
					"x": rng.randf_range(-0.2, 1.0),
					"y": centres[index].y + rng.randf_range(-0.5, 0.5) * Tokens.SkyMap.SPACING,
					"scale": rng.randf_range(0.55, 1.15),
					"speed": rng.randf_range(4.0, 13.0),
					"tint": Tokens.SkyMap.CLOUD_NIGHT if dark else Tokens.SkyMap.CLOUD_TINT
				}
			)


func _process(delta: float) -> void:
	if Tokens.reduced_motion or _solid or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


## Only the scrolled-in band is drawn; the map is several screens tall.
func _visible_band() -> Vector2:
	var parent: Control = get_parent_control()
	if parent == null:
		return Vector2(0, size.y)
	return Vector2(
		-position.y - Tokens.SkyMap.CULL_MARGIN,
		-position.y + parent.size.y + Tokens.SkyMap.CULL_MARGIN
	)


func _draw() -> void:
	if _sky == null:
		return
	_band = _visible_band()
	if _solid:
		draw_rect(Rect2(Vector2.ZERO, size), get_theme_color(&"BG", &"Palette"))
	else:
		draw_texture_rect(_sky, Rect2(Vector2.ZERO, size), false)
		_draw_stars()
		_draw_clouds()
	_draw_route()


func _draw_stars() -> void:
	for star: Vector3 in _stars:
		if star.y < _band.x or star.y > _band.y:
			continue
		var twinkle: float = 0.55 + 0.45 * sin(_time * (0.8 + star.z) + star.z * TAU * 3.0)
		draw_circle(
			Vector2(star.x, star.y),
			1.5 + star.z * 2.6,
			Color(Tokens.SkyTone.STAR, twinkle * (0.4 + star.z * 0.6)),
			true,
			-1.0,
			true
		)


func _draw_clouds() -> void:
	for cloud: Dictionary in _clouds:
		if float(cloud["y"]) < _band.x or float(cloud["y"]) > _band.y:
			continue
		var art: Texture2D = cloud["texture"]
		var width: float = CLOUD_WIDTH * float(cloud["scale"])
		var span: float = size.x + width * 2.0
		var x: float = fposmod(
			float(cloud["x"]) * size.x + width + _time * float(cloud["speed"]), span
		)
		draw_texture_rect(
			art,
			Rect2(x - width, float(cloud["y"]), width, width * art.get_height() / art.get_width()),
			false,
			cloud["tint"]
		)


func _draw_route() -> void:
	var length: float = _route.get_baked_length()
	var at: float = Tokens.SkyMap.PATH_STEP
	while at < length:
		var open: bool = at <= _open_length
		var dot: Vector2 = _route.sample_baked(at)
		at += Tokens.SkyMap.PATH_STEP
		if dot.y < _band.x or dot.y > _band.y:
			continue
		var ink: Color = Tokens.SkyMap.PATH_OPEN if open else Tokens.SkyMap.PATH_LOCKED
		if _solid:
			ink = get_theme_color(&"TEXT" if open else &"STROKE", &"Palette")
		draw_circle(dot, Tokens.SkyMap.PATH_DOT * (1.25 if open else 1.0), ink, true, -1.0, true)
