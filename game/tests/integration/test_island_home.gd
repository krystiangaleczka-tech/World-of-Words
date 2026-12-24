extends GutTest

const CONTENT: Script = preload("res://services/content.gd")
const LAYOUTS: Array[Vector2i] = [Vector2i(1080, 1920), Vector2i(1080, 2340), Vector2i(1440, 1920)]


class NavStub:
	extends Node
	enum Screen { BOOT, LEVEL, HOME, JOURNEY, POSTCARD, SETTINGS, DAILY }
	var calls: Array[Array] = []
	var unlocked: bool = true

	func home_unlocked() -> bool:
		return unlocked

	func settings_available() -> bool:
		return true

	func go_to_level(slot: int) -> Error:
		calls.append([&"level", slot])
		return OK

	func go_to_postcard(slot: int) -> Error:
		calls.append([&"postcard", slot])
		return OK

	func go_to_screen(screen: Screen) -> Error:
		calls.append([&"screen", screen])
		return OK

	func enqueue_toast(key: String) -> Error:
		calls.append([&"toast", key])
		return OK


var _catalog: LocaleCatalog = LocaleCatalog.new()
var _content: CONTENT
var _nav: NavStub
var _old_motion: bool
var _old_locale: String


func before_each() -> void:
	_old_motion = Tokens.reduced_motion
	_old_locale = TranslationServer.get_locale()
	Tokens.reduced_motion = true
	TranslationServer.set_locale("pl")
	assert_eq(_catalog.register_all(), OK)
	_content = CONTENT.new()
	_nav = NavStub.new()
	add_child_autofree(_content)
	add_child_autofree(_nav)
	assert_eq(_content.load_manifest("pl"), OK)


func after_each() -> void:
	Tokens.reduced_motion = _old_motion
	TranslationServer.set_locale(_old_locale)
	_catalog.unregister()
	await get_tree().process_frame


func _home(slot: int, size: Vector2i = Vector2i(1080, 2340), hc: bool = false) -> IslandHome:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = size
	add_child_autofree(viewport)
	var home: IslandHome = IslandHome.new()
	home.theme = load(
		"res://ui/theme/generated/theme_%s.tres" % ("hc_130" if hc else "default_100")
	)
	home.configure_islands(CampaignIslands.load_for(_content), slot, _nav)
	viewport.add_child(home)
	return home


func _island(home: IslandHome, id: String) -> IslandMarker:
	return home.find_child("Island_" + id, true, false) as IslandMarker


func test_every_shipped_island_has_art_accent_and_a_name() -> void:
	var artwork: CampaignIslands = CampaignIslands.load_for(_content)
	assert_eq(artwork.islands.size(), 16)
	for island: CampaignIslands.Island in artwork.islands:
		assert_eq(island.level_count(), 25)
		assert_not_null(island.marker(), island.id)
		assert_ne(tr(island.name_key), island.name_key)
		for view: int in CampaignIslands.VIEWS_PER_ISLAND:
			assert_not_null(island.view_texture(view + 1), "%s %d" % [island.id, view + 1])
	assert_eq(artwork.index_for_slot(400), 15)
	assert_eq(artwork.index_for_slot(401), -1)


func test_markers_follow_progress_and_open_the_right_destination() -> void:
	var home: IslandHome = _home(40)
	await wait_process_frames(4)
	assert_eq(home.find_child("Play", true, false).text, "Graj · poziom 40")
	assert_eq(_island(home, "RiverValley").state, IslandMarker.State.COMPLETE)
	assert_eq(_island(home, "BlossomOrchard").state, IslandMarker.State.CURRENT)
	assert_eq(_island(home, "WoodlandLake").state, IslandMarker.State.LOCKED)
	_island(home, "RiverValley").pressed.emit()
	_island(home, "BlossomOrchard").pressed.emit()
	_island(home, "WoodlandLake").pressed.emit()
	home.find_child("Album", true, false).pressed.emit()
	home.find_child("Settings", true, false).pressed.emit()
	assert_eq(
		_nav.calls,
		[
			[&"postcard", 1],
			[&"level", 40],
			[&"toast", "home.toast.island_locked"],
			[&"screen", NavStub.Screen.JOURNEY],
			[&"screen", NavStub.Screen.SETTINGS]
		]
	)


func test_locked_album_explains_itself() -> void:
	_nav.unlocked = false
	var home: IslandHome = _home(5)
	await wait_process_frames(2)
	home.find_child("Album", true, false).pressed.emit()
	assert_eq(_nav.calls, [[&"toast", "home.toast.album_locked"]])


func test_finished_campaign_has_a_closed_play_button_and_a_celebration_line() -> void:
	var home: IslandHome = _home(401)
	await wait_process_frames(2)
	assert_true(home.find_child("Play", true, false).disabled)
	assert_true(home.find_child("Status", true, false).visible)
	assert_eq(_island(home, "SkySummits").state, IslandMarker.State.COMPLETE)


func test_current_island_is_in_view_on_every_layout_and_contrast() -> void:
	for dimensions: Vector2i in LAYOUTS:
		for hc: bool in [false, true]:
			for slot: int in [1, 230, 400]:
				var home: IslandHome = _home(slot, dimensions, hc)
				await wait_process_frames(5)
				var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(dimensions))
				var artwork: CampaignIslands = CampaignIslands.load_for(_content)
				var id: String = artwork.island_for_slot(slot).id.to_pascal_case()
				var place: Rect2 = _island(home, id).get_global_rect()
				assert_true(bounds.intersects(place), "%s %s" % [dimensions, slot])
				assert_true(bounds.has_point(place.get_center()), "%s %s" % [dimensions, slot])
				for control: String in ["Play", "Album", "Settings"]:
					var rect: Rect2 = home.find_child(control, true, false).get_global_rect()
					assert_true(bounds.encloses(rect), control)
				home.get_parent().free()
