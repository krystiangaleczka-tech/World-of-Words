class_name Tokens
extends RefCounted
## @api Ceramic v1 constants; owner-approved T-0205 values, transcribed in T-0206.

const LEVEL_ART_OPACITY: float = 1.0

static var reduced_motion: bool = false


class Palette:
	const BG: Color = Color("#F6F2E9")
	const SURFACE: Color = Color("#FFFEFA")
	const SURFACE_ALT: Color = Color("#E9E5D9")
	const PRIMARY: Color = Color("#306453")
	const ON_PRIMARY: Color = Color("#FFFFFF")
	const TEXT: Color = Color("#283E35")
	const TEXT_MUTED: Color = Color("#62695E")
	const SUCCESS: Color = Color("#306453")
	const BONUS: Color = Color("#886226")
	const ERROR: Color = Color("#A33F35")
	const TILE: Color = Color("#FFFEFA")
	const TILE_SELECTED: Color = Color("#306453")
	const LINE: Color = Color("#306453")
	const CELL_EMPTY: Color = Color("#FFFDF6CC")
	const CELL_FILLED: Color = Color("#306453")
	const CELL_LETTER: Color = Color("#FFFFFF")
	const CELL_HINTED: Color = Color("#F8E3A4")
	const GLASS: Color = Color("#FFFDF6C7")
	const GLASS_EDGE: Color = Color("#FFFFFFE6")
	const COIN: Color = Color("#886226")
	const SCRIM: Color = Color("#283E3566")
	const STROKE: Color = Color("#B9B5A5")


class PaletteHC:
	const BG: Color = Color("#FFFFFF")
	const SURFACE: Color = Color("#FFFFFF")
	const SURFACE_ALT: Color = Color("#E6E6E6")
	const PRIMARY: Color = Color("#00473D")
	const ON_PRIMARY: Color = Color("#FFFFFF")
	const TEXT: Color = Color("#000000")
	const TEXT_MUTED: Color = Color("#333333")
	const SUCCESS: Color = Color("#1B5E20")
	const BONUS: Color = Color("#7A4F00")
	const ERROR: Color = Color("#9B1C12")
	const TILE: Color = Color("#FFFFFF")
	const TILE_SELECTED: Color = Color("#00473D")
	const LINE: Color = Color("#00473D")
	const CELL_EMPTY: Color = Color("#CFCFCF")
	const CELL_FILLED: Color = Color("#FFFFFF")
	const CELL_LETTER: Color = Color("#000000")
	const CELL_HINTED: Color = Color("#FFE08A")
	const GLASS: Color = Color("#E6E6E6")
	const GLASS_EDGE: Color = Color("#000000")
	const COIN: Color = Color("#7A4F00")
	const SCRIM: Color = Color("#000000A0")
	const STROKE: Color = Color("#000000")


class Type:
	const DISPLAY: int = 88
	const TITLE: int = 60
	const SUBTITLE: int = 48
	const BODY: int = 42
	const LABEL: int = 40
	const CAPTION: int = 32
	const NUMERIC: int = 40
	const TILE_LETTER: int = 124
	const PREVIEW: int = 64
	const CELL_LETTER_RATIO: float = 0.66

	const DISPLAY_WEIGHT: int = 800
	const TITLE_WEIGHT: int = 700
	const SUBTITLE_WEIGHT: int = 700
	const BODY_WEIGHT: int = 400
	const LABEL_WEIGHT: int = 600
	const CAPTION_WEIGHT: int = 600
	const NUMERIC_WEIGHT: int = 700
	const TILE_LETTER_WEIGHT: int = 800
	const PREVIEW_WEIGHT: int = 800
	const CELL_LETTER_RATIO_WEIGHT: int = 800


class Space:
	const XS: int = 8
	const S: int = 16
	const M: int = 32
	const L: int = 48
	const XL: int = 64
	const XXL: int = 96


class Radius:
	const S: int = 16
	const M: int = 28
	const L: int = 44
	const FULL: int = 999
	const CELL_RATIO: float = 0.18


class Elevation:
	const NONE: int = 0
	const LOW: int = 8
	const LOW_OFFSET_Y: int = 4
	const LOW_COLOR: Color = Color("#283E351F")
	const MID: int = 16
	const MID_OFFSET_Y: int = 8
	const MID_COLOR: Color = Color("#00000029")
	const HIGH: int = 32
	const HIGH_OFFSET_Y: int = 12
	const HIGH_COLOR: Color = Color("#00000033")


class Motion:
	const INSTANT: int = 0
	const FAST: int = 120
	const BASE: int = 240
	const SLOW: int = 420
	const STAGGER: int = 40
	const CELEBRATE: int = 1200
	const TOAST_HOLD: int = 1600
	const COUNT_UP_MAX: int = 900
	const COUNT_UP_STEP: int = 20


class Reward:
	const PARTICLE_COUNT: int = 24
	const SPREAD_DEGREES: float = 180.0
	const SPEED_MIN: float = 96.0
	const SPEED_MAX: float = 192.0


class Action:
	const ALREADY_SCALE: float = 1.06
	const PRESS_SCALE: float = 0.96
	const OUTLINE_WIDTH: int = 3


class Touch:
	const MIN_TARGET: int = 144
	const TILE_HIT_RATIO: float = 1.35
	const DRAG_SLOP: int = 12


class Layout:
	const TABLET_MAX_ASPECT: float = 1.65
	const COMPACT_MAX_ASPECT: float = 1.95
	const MAX_CONTENT_WIDTH: int = 1080
	const TOP_BAR_H: int = 144
	const WHEEL_WIDTH_RATIO: float = 0.80
	const WHEEL_COMPACT_RATIO: float = 0.80
	const WHEEL_MIN: int = 450
	const WHEEL_MAX: int = 920
	const GRID_MIN_RATIO: float = 0.30
	const CELL_MIN: int = 64
	const CELL_MAX: int = 180
	const SETTINGS_SLIDER: int = 460
	const SHEET_MAX_RATIO: float = 0.85
	# Retained P1 contract: ring/tile geometry, connector, selection and feedback cues.
	const WHEEL_RING_RATIO: float = 0.35
	const TILE_RADIUS_RATIO: float = 0.12
	const LINE_WIDTH: int = 26
	const TILE_SELECTED_SCALE: float = 1.12
	const LANDING_SCALE: float = 1.1
	const WORD_FLASH_SCALE: float = 1.25
	const PREVIEW_VALID_SCALE: float = 1.08
	const BONUS_FLIGHT_SCALE: float = 0.4
	const HINT_START_SCALE: float = 0.6
	const INVALID_CYCLES: int = 3
	const HINT_DOT_RATIO: float = 0.06
	const SHAKE_OFFSET: int = 24


## @api Ceramic depth shared by wheel tiles, board cells and map nodes (fractions of the side).
class Ceramic:
	const DEPTH_RATIO: float = 0.085
	const CORNER_DETAIL: int = 20
	const EDGE_SHADE: float = 0.30
	const GLOSS: Color = Color("#FFFFFF59")
	const INSET: Color = Color("#283E3524")
	const LINE_GLOW: float = 0.26
	const LINE_GLOW_SCALE: float = 1.9
	const WHEEL_RIM: int = 7
	const WHEEL_SHADOW: int = 44
	const WHEEL_SHADOW_COLOR: Color = Color("#1B2A2440")


## @api Island moods: sky gradients of the map and accents that keep 4.5:1 with white.
class SkyTone:
	const DAY_TOP: Color = Color("#5FA9D8")
	const DAY_BOTTOM: Color = Color("#DDEFF0")
	const DUSK_TOP: Color = Color("#7A5AA0")
	const DUSK_BOTTOM: Color = Color("#FFC48F")
	const NIGHT_TOP: Color = Color("#141E46")
	const NIGHT_BOTTOM: Color = Color("#3F5FA0")
	const WINTER_TOP: Color = Color("#8FB2D2")
	const WINTER_BOTTOM: Color = Color("#F4F6F8")
	const STAR: Color = Color("#FFF6DC")
	const LOCKED: Color = Color("#8C9AA8")


class Accent:
	const RIVER_DAY: Color = Color("#1F7561")
	const ORCHARD_DAY: Color = Color("#B23A68")
	const LAKE_DAY: Color = Color("#1D6E86")
	const FOOTHILLS_DAY: Color = Color("#A2570F")
	const RIVER_DUSK: Color = Color("#A8482F")
	const ORCHARD_DUSK: Color = Color("#974182")
	const LAKE_DUSK: Color = Color("#70498F")
	const FOOTHILLS_DUSK: Color = Color("#B04A22")
	const RIVER_NIGHT: Color = Color("#3A5DB0")
	const ORCHARD_NIGHT: Color = Color("#6C52BC")
	const LAKE_NIGHT: Color = Color("#23719B")
	const FOOTHILLS_NIGHT: Color = Color("#4766A8")
	const RIVER_WINTER: Color = Color("#2F7396")
	const ORCHARD_WINTER: Color = Color("#AE4A70")
	const LAKE_WINTER: Color = Color("#1F7884")
	const FOOTHILLS_WINTER: Color = Color("#526F96")


## @api Living background: slow drift and one ambient particle kind per island.
class Ambience:
	const DRIFT_SCALE: float = 1.07
	const DRIFT_SECONDS: float = 26.0
	const PARTICLES: int = 26
	const FIREFLIES: int = 18
	const SNOWFLAKES: int = 44
	const CONFETTI: int = 90
	const SPARKS: int = 14


## @api Sky map: islands climb from the first at the bottom to the last at the top.
class SkyMap:
	const SPACING: int = 540
	const TOP_PAD: int = 520
	const BOTTOM_PAD: int = 620
	const ISLAND_WIDTH: int = 640
	const CURRENT_WIDTH: int = 760
	const SIDE_OFFSET: float = 0.17
	const BOB: float = 9.0
	const BOB_SECONDS: float = 5.5
	const PATH_DOT: float = 7.0
	const PATH_STEP: float = 34.0
	const LOCKED_TINT: Color = Color("#C3CEDADB")
	const PATH_OPEN: Color = Color("#FFFFFFF2")
	const PATH_LOCKED: Color = Color("#FFFFFF73")
	const CLOUD_TINT: Color = Color("#FFFFFFD9")
	const CLOUD_NIGHT: Color = Color("#8FA3D659")
	const STARS: int = 160
	const DOCK_WIDTH: int = 216
	const FOCUS_RATIO: float = 0.46
	const CULL_MARGIN: float = 240.0


class Medal:
	const SIZE: int = 184
	const PETALS: int = 16
	const PETAL_REACH: float = 0.8
	const PETAL: float = 0.2
	const DISC: float = 0.78
	const GLYPH: float = 0.96
	const RIM_LIGHTEN: float = 0.28
	const POP_FROM: float = 0.4


class Album:
	const COLUMNS: int = 2
	const COLUMNS_TABLET: int = 3
	const SKY_STRENGTH: float = 0.55


class Meta:
	const PIECE_GHOST: float = 0.2


class Tutorial:
	const HAND: float = 112.0
	const TOUCH: float = 26.0
	const HALO: float = 62.0
	const HALO_ALPHA: float = 0.28


class Calendar:
	const HEADER: int = 64
	const ROW: int = 124
	const DISC_RATIO: float = 0.38
	const RING: float = 6.0
	const RING_POINTS: int = 48
	const HISTORY_MONTHS: int = 24
	const POSTCARD_PIECES: int = 6
	const POSTCARD_ASPECT: float = 0.62
	const POSTCARD_FOCUS: float = 0.62


class Fx:
	const FIREFLY: Color = Color("#FFE58A")
	const POLLEN: Color = Color("#FFF7D6D9")
	const SNOW: Color = Color("#FFFFFFE6")
	const PETAL: Color = Color("#FFD9E4F2")
	const LEAF: Color = Color("#F2C64BF2")
	const SPARK_LIGHTEN: float = 0.62
	const CONFETTI: PackedColorArray = [
		Color("#F2B632"),
		Color("#E8637F"),
		Color("#3FA37F"),
		Color("#4C93D6"),
		Color("#9A6BD0"),
		Color("#FFFDF6")
	]


class Ease:
	const OUT: Vector2i = Vector2i(Tween.TRANS_CUBIC, Tween.EASE_OUT)
	const IN: Vector2i = Vector2i(Tween.TRANS_CUBIC, Tween.EASE_IN)
	const IN_OUT: Vector2i = Vector2i(Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	const SPRING: Vector2i = Vector2i(Tween.TRANS_BACK, Tween.EASE_OUT)


## @api Accent for one island theme and mood; unknown names use the default primary.
static func island_accent(theme_name: StringName, mood: StringName) -> Color:
	var accents: Dictionary = (Accent as GDScript).get_script_constant_map()
	return accents.get(("%s_%s" % [theme_name, mood]).to_upper(), Palette.PRIMARY)


## @api Top and bottom map colours for a mood.
static func sky(mood: StringName) -> PackedColorArray:
	match mood:
		&"dusk":
			return [SkyTone.DUSK_TOP, SkyTone.DUSK_BOTTOM]
		&"night":
			return [SkyTone.NIGHT_TOP, SkyTone.NIGHT_BOTTOM]
		&"winter":
			return [SkyTone.WINTER_TOP, SkyTone.WINTER_BOTTOM]
	return [SkyTone.DAY_TOP, SkyTone.DAY_BOTTOM]


## @api Token milliseconds to seconds; long transitions are instant with reduced motion.
static func dur(milliseconds: int) -> float:
	if reduced_motion and milliseconds > Motion.FAST:
		return 0.0
	return maxf(milliseconds, 0) / 1000.0
