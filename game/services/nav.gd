# gdlint: disable=max-public-methods
extends ServiceStub
## @api Screen state machine and boot sequence (ARCHITECTURE.md#boot-and-navigation).
## P1: boot goes straight to Level for the saved slot; Home exists empty, reachable from Debug.

## @api Emitted after a screen is entered and its scene (if any) is mounted.
signal screen_changed(screen: Screen)
## @api Boot stopped before the first screen; Nav stays on BOOT.
signal boot_failed(error: Error)
signal campaign_continue_failed(error: Error)
signal transition_finished

enum Screen { BOOT, LEVEL, HOME, JOURNEY, POSTCARD, SETTINGS, DAILY, COLLECTION, DEBUG }

const MONETIZATION_SCRIPT: Script = preload("res://services/monetization.gd")
const SAVE_SCRIPT = preload("res://services/save.gd")
const CONFIG_SCRIPT = preload("res://services/config.gd")
const CONTENT_SCRIPT = preload("res://services/content.gd")
## Screens without a scene file yet are entered as empty states (Level arrives in T-0116).
const SCENES: Dictionary = {
	Screen.LEVEL: "res://features/level/level.tscn",
	Screen.HOME: "res://features/home/home.tscn",
	Screen.JOURNEY: "res://features/journey/journey.tscn",
	Screen.POSTCARD: "res://features/journey/postcard.tscn",
	Screen.DAILY: "res://features/daily/daily.tscn",
	Screen.DEBUG: "res://features/debug/debug.tscn",
}
const BACK_GROUP: StringName = &"nav_back_owner"
const AUTOLOADS: PackedStringArray = [
	"Config",
	"Save",
	"Progress",
	"Economy",
	"Daily",
	"Content",
	"Monetization",
	"Analytics",
	"Audio",
	"Nav",
	"Events",
	"Platform",
]

var boot_failure_stage: StringName:
	get:
		return _boot_failure_stage
var _boot_failure_stage: StringName = &""
var _screen: Screen = Screen.BOOT
var _level_slot: int = 0
var _host: Node = null
var _mounted: Node = null
var _save: SAVE_SCRIPT = null
var _config: CONFIG_SCRIPT = null
var _content: CONTENT_SCRIPT = null
var _debug_enabled: bool = true
var _screen_factory: Callable = Callable()
# Load after asset import: UI dependencies include generated CSV translations.
var _p2: RefCounted
var _offline_campaign: RefCounted
var _settings_host: Control
var _settings_session: Node
var _islands: CampaignIslands
var _debug_tools: RefCounted
var _continue_service: Node
var _continue_economy: Node
var _continue_intent: Vector2i = Vector2i.ZERO


## @api Explicitly inject one Clock into the closed autoload list. No domain work.
func boot(clock: Clock) -> void:
	for service_name: String in AUTOLOADS:
		var service: ServiceStub = get_node("/root/" + service_name) as ServiceStub
		assert(service != null, "Missing autoload: " + service_name)
		service.initialize(clock)


## @api Replace the services start() uses (tests/tools only). Defaults are the autoloads.
func configure(
	save: SAVE_SCRIPT,
	config: CONFIG_SCRIPT,
	content: CONTENT_SCRIPT,
	debug_tools: RefCounted = null
) -> void:
	if _p2 != null and _p2.busy:
		return
	if _save != null and (_save != save or _config != config or _content != content):
		_debug_tools = null
		_disconnect_continue()
		if _p2 != null:
			_p2.close()
			_p2 = null
		remove_from_group(BACK_GROUP)
		_discard_mounted()
		_screen = Screen.BOOT
		_level_slot = 0
	if is_instance_valid(_save) and _save.backup_restored.is_connected(_on_backup_restored):
		_save.backup_restored.disconnect(_on_backup_restored)
	_save = save
	if _p2 != null and not _save.backup_restored.is_connected(_on_backup_restored):
		_save.backup_restored.connect(_on_backup_restored)
	_config = config
	_content = content
	if OS.is_debug_build() and debug_tools != null and debug_tools.matches_save(save):
		_debug_tools = debug_tools


## @api Boot sequence: Save, Config, Content manifest, then Level for the saved slot.
## Screens mount under host. Any failure emits boot_failed and leaves Nav on BOOT.
func start(host: Node, content_root: String = "res://content") -> Error:
	if _p2 != null:
		if not is_instance_valid(host) or not host.is_inside_tree():
			return ERR_UNCONFIGURED
		if _p2.busy:
			return ERR_BUSY
		_p2.reset()
		add_to_group(BACK_GROUP)
	OS.low_processor_usage_mode = true
	_discard_mounted()
	if is_instance_valid(_settings_session):
		_settings_session.free()
	_screen = Screen.BOOT
	_level_slot = 0
	_islands = null
	if is_instance_valid(_host) and _host.tree_exiting.is_connected(_on_host_exit):
		_host.tree_exiting.disconnect(_on_host_exit)
	_host = host
	if _p2 != null and is_instance_valid(_host):
		_host.tree_exiting.connect(_on_host_exit)
	if _save == null:
		configure(Save, Config, Content)
	if _p2 != null:
		_p2.busy = true
	_boot_failure_stage = &"save"
	var campaign: RefCounted = _active_campaign()
	var error: Error = campaign.bind_before_load() if campaign != null else OK
	if error == OK:
		error = _save.load()
	if error == OK:
		_boot_failure_stage = &"config"
		error = _config.load()
	var language: String = ""
	if error == OK:
		language = str(_save.get_setting(&"language"))
		_boot_failure_stage = &"content"
		error = _content.load_manifest(language, content_root)
	if error == OK:
		_islands = CampaignIslands.load_for(_content)
	if error == OK and campaign != null:
		# StartupRecovery owns the first write after the player acknowledges a wholly lost save.
		if _save.migration_state() == "ready" and not _save.last_load_report().corrupted:
			_boot_failure_stage = &"save"
			error = _save.flush()
		if error == OK:
			_boot_failure_stage = &"route"
			error = campaign.activate()
	if error == OK:
		Daily.configure(_save, _config, _content, _wallet_owner())
	if error == OK and _host == _settings_host:
		_boot_failure_stage = &"route"
		error = _start_settings(content_root)
	if error == OK:
		# Analytics is nonessential: a damaged telemetry queue must not block offline gameplay.
		if Analytics.start_runtime(_save, _config, _content) == OK:
			if Analytics.configure_listener(_save, _content, self, get_clock()) == OK:
				Analytics._begin_listener_boot()
		# Remote config is optional: cache first, HTTPS fetching only with a configured endpoint.
		_config.start_remote(str(_save.get_section(&"meta").get("install_id", "")), Analytics)
	if _p2 != null:
		_p2.busy = false
	if error == OK:
		var slot: int = clampi(_saved_slot(language), 1, _content.slot_count())
		if _content.level_for_slot(slot) == null:
			error = ERR_INVALID_PARAMETER
		else:
			_boot_failure_stage = &"route"
			TranslationServer.set_locale(language)
			if _p2 != null and can_open_home() and _saved_slot(language) > 1:
				error = _p2.route(Screen.HOME, slot)
			else:
				error = go_to_level(slot)
	Analytics._finish_listener_boot(error == OK)
	if error != OK:
		boot_failed.emit(error)
	else:
		_boot_failure_stage = &""
	return error


## @api Current screen.
func current_screen() -> Screen:
	return _screen


## @api Slot of the Level screen; 0 before the first level.
func level_slot() -> int:
	return _level_slot


## @api Screen node mounted under the host, or null for screens without a scene yet.
func mounted_screen() -> Node:
	return _mounted if is_instance_valid(_mounted) else null


## @api Enter Level for a slot that Content can load.
func go_to_level(slot: int) -> Error:
	if not _valid_level(slot):
		return ERR_INVALID_PARAMETER
	if _p2 != null:
		return _p2.route(Screen.LEVEL, slot)
	_level_slot = slot
	_enter(Screen.LEVEL)
	return OK


## @api Enter Home (empty in P1). Only after boot reached a screen.
func go_home(recovery: bool = false) -> Error:
	if (
		recovery
		and _screen == Screen.BOOT
		and _boot_failure_stage == &"content"
		and is_instance_valid(_host)
		and _host.is_inside_tree()
		and _save.is_loaded()
		and _config.has_key(&"meta.postcard.pieces")
	):
		if _p2 != null:
			return _p2.route(Screen.HOME, 0)
		_enter(Screen.HOME)
		return OK
	if _screen == Screen.BOOT:
		return ERR_UNCONFIGURED
	if _p2 != null:
		return ERR_UNAVAILABLE if not can_open_home() else _p2.route(Screen.HOME, _level_slot)
	_enter(Screen.HOME)
	return OK


## @api Tests/tools may disable debug routing; release gating cannot be bypassed.
func configure_debug(enabled: bool) -> void:
	_debug_enabled = enabled


## @api Tests/tools may inject a screen factory taking Screen and returning Node/null.
func configure_screens(factory: Callable) -> void:
	_screen_factory = factory


## @api Debug-only diagnostic route, including a boot stopped on missing content.
func go_debug() -> Error:
	if not OS.is_debug_build() or not _debug_enabled:
		return ERR_UNAVAILABLE
	if not is_instance_valid(_host) or _save == null or not _save.is_loaded():
		return ERR_UNCONFIGURED
	if _p2 != null:
		return _p2.route(Screen.DEBUG, _level_slot)
	_enter(Screen.DEBUG)
	return OK


# Read-only view of the saved slot until Progress owns it (T-0111).
func _saved_slot(language: String) -> int:
	var progress: Dictionary = (
		_save.committed_view().sections.progress if _p2 != null else _save.get_section(&"progress")
	)
	var by_language: Dictionary = progress.get("by_lang", {})
	var state: Dictionary = by_language.get(language, {})
	return int(state.get("current_slot", 1))


func _discard_mounted() -> void:
	if is_instance_valid(_mounted):
		var parent: Node = _mounted.get_parent()
		if parent != null:
			parent.remove_child(_mounted)
		_mounted.queue_free()
	_mounted = null


func _enter(screen: Screen, reveal_latest: bool = false) -> void:
	OS.low_processor_usage_mode = screen != Screen.LEVEL
	_discard_mounted()
	var path: String = SCENES.get(screen, "")
	if is_instance_valid(_host):
		if _screen_factory.is_valid():
			_mounted = _screen_factory.call(screen) as Node
		elif screen == Screen.SETTINGS and settings_available():
			_mounted = _settings_session.build_screen()
		elif screen == Screen.HOME and _islands != null:
			var map: Node = load("res://features/home/island_home.gd").new()
			map.configure_islands(_islands, _saved_slot(_content.get_language()), self)
			map.configure_dock(_wallet_owner(), Daily)
			_mounted = map
		elif not path.is_empty() and ResourceLoader.exists(path):
			_mounted = (load(path) as PackedScene).instantiate()
		if _mounted != null:
			var campaign: RefCounted = _active_campaign()
			if screen == Screen.LEVEL and _mounted.has_method("configure"):
				_mounted.call("configure", _save, _content, _level_slot)
				if _mounted.has_method("configure_navigation"):
					_mounted.call("configure_navigation", self)
				if campaign != null and not _screen_factory.is_valid():
					_prepare_offline_level(campaign, _mounted, path)
				if _islands != null and "island" in _mounted:
					_mounted.set("island", _islands.island_for_slot(_level_slot))
			elif screen == Screen.POSTCARD and _mounted.has_method("configure"):
				if _islands != null and _mounted.has_method("configure_island"):
					_mounted.call("configure_island", _islands.island_for_slot(_level_slot))
				_mounted.call(
					"configure", _save, _content, _config, self, _level_slot, reveal_latest
				)
			elif (
				screen in [Screen.HOME, Screen.JOURNEY, Screen.DAILY]
				and _mounted.has_method("configure")
			):
				_mounted.call("configure", _save, _content, _config, self)
				if (
					screen == Screen.JOURNEY
					and _islands != null
					and _mounted.has_method("configure_mood")
				):
					_mounted.call("configure_mood", _islands.island_for_slot(_resume_slot()).mood)
				if screen == Screen.DAILY and _mounted.has_method("configure_daily"):
					_mounted.call("configure_daily", Daily, _wallet_owner(), Events, _islands)
				if screen == Screen.HOME and campaign != null:
					campaign.prepare_home(_mounted)
			elif screen == Screen.DEBUG and _mounted.has_method("configure"):
				_mounted.call("configure", _save, _content, self)
				if _debug_tools != null and _mounted.has_method("configure_p2_tools"):
					_mounted.call("configure_p2_tools", _debug_tools)
			_host.add_child(_mounted)
			if screen == Screen.LEVEL and campaign != null:
				var island: CampaignIslands.Island = null
				var next_island: CampaignIslands.Island = null
				if _islands != null:
					island = _islands.island_for_slot(_level_slot)
					if island != null and _level_slot == island.last:
						next_island = _islands.island_for_slot(_level_slot + 1)
				campaign.finish_level_mount(_mounted, settings_available(), island, next_island)
			if (
				screen == Screen.SETTINGS
				and settings_available()
				and not _screen_factory.is_valid()
			):
				_settings_session.bind_visit(_mounted, handle_back)
	_screen = screen
	screen_changed.emit(screen)


## @api Navigation mode only; does not configure atomic gameplay owners.
func configure_p2(background: Callable = Callable(), animate: bool = true) -> Error:
	if _p2 != null:
		return OK
	if _screen != Screen.BOOT:
		return ERR_ALREADY_IN_USE
	var navigation_script: Script = load("res://services/nav/p2_navigation.gd") as Script
	_p2 = navigation_script.new() as RefCounted
	_p2.configure(self, background, animate)
	if is_instance_valid(_save):
		_save.backup_restored.connect(_on_backup_restored)
	return OK


## @api Boot provides the actual campaign owners before Save.load can bind its coordinator.
func configure_offline_campaign(campaign: RefCounted) -> void:
	if _offline_campaign == null:
		_offline_campaign = campaign


func _active_campaign() -> RefCounted:
	if (
		_p2 != null
		and _offline_campaign != null
		and _offline_campaign.matches(_save, _config, _content)
	):
		return _offline_campaign
	return null


## The campaign composes one economy for the whole launch; everything else shows that wallet.
func _wallet_owner() -> Node:
	var campaign: RefCounted = _active_campaign()
	return campaign.economy() if campaign != null else Economy


func _prepare_offline_level(campaign: RefCounted, level: Node, path: String) -> void:
	var error: Error = campaign.prepare_level(level, _level_slot, get_clock())
	if error != OK:
		# An unexpected setup failure cannot leave a partly configured screen consuming input.
		push_error("Offline campaign level setup failed: %s" % error_string(error))
		level.free()
		var fallback: Node = (load(path) as PackedScene).instantiate()
		fallback.call("configure", _save, _content, _level_slot)
		fallback.call("configure_navigation", self)
		_mounted = fallback
		return
	level.connect(&"navigation_requested", _on_level_navigation.bind(level))


func _on_level_navigation(target: StringName, level: Node) -> void:
	if _mounted != level or _screen != Screen.LEVEL:
		return
	if target == &"home":
		go_home()
	elif target == &"settings" and settings_available():
		go_to_screen(Screen.SETTINGS)


## @api Boot opts in using the same control that inherits preferences into each routed screen.
func configure_settings_host(host: Control) -> void:
	_settings_host = host


func settings_available() -> bool:
	return (
		is_instance_valid(_settings_host)
		and _settings_host == _host
		and _settings_host.is_inside_tree()
		and is_instance_valid(_settings_session)
	)


func _start_settings(content_root: String) -> Error:
	var script: Script = load("res://services/nav/settings_session.gd") as Script
	var session: Node = script.new()
	_host.add_child(session)
	var error: Error = session.configure(
		_save, _content, _settings_host, content_root, _reload_settings_content.bind(content_root)
	)
	if error != OK:
		session.free()
	else:
		_settings_session = session
	return error


func _reload_settings_content(phase: StringName, language: String, content_root: String) -> Error:
	if _screen != Screen.SETTINGS or not settings_available() or _p2.busy:
		return ERR_BUSY
	if phase == &"prepare":
		var candidate: CONTENT_SCRIPT = CONTENT_SCRIPT.new()
		var error: Error = candidate.load_manifest(language, content_root)
		if error == OK:
			var slot: int = clampi(_saved_slot(language), 1, candidate.slot_count())
			if candidate.level_for_slot(slot) == null:
				error = ERR_INVALID_DATA
		candidate.free()
		return _save.flush() if error == OK else error
	var error: Error = _content.load_manifest(language, content_root)
	if error == OK:
		_islands = CampaignIslands.load_for(_content)
		# Keep the source screen and replace previous-language slots with the committed target slot.
		var source: Screen = Screen.LEVEL
		if (
			not _p2.history.is_empty()
			and _p2.history.back().screen == Screen.HOME
			and can_open_home()
		):
			source = Screen.HOME
		_p2.history.clear()
		_level_slot = _resume_slot()
		_p2.history.append({"screen": source, "slot": _level_slot})
	return error


## @api Available main screen. Postcards and Journey still use their normal unlock.
func can_open_home() -> bool:
	return _islands != null or home_unlocked()


func home_unlocked() -> bool:
	return (
		is_instance_valid(_save)
		and _save.is_loaded()
		and is_instance_valid(_config)
		and _config.has_key(&"unlocks.journey_slot")
		and (
			_saved_slot(str(_save.get_setting(&"language")))
			>= _config.get_int(&"unlocks.journey_slot")
		)
	)


func go_to_screen(screen: Screen) -> Error:
	if _p2 == null or _screen == Screen.BOOT:
		return ERR_UNCONFIGURED
	if screen in [Screen.BOOT, Screen.LEVEL, Screen.DEBUG] or not Screen.values().has(screen):
		return ERR_INVALID_PARAMETER
	if screen == Screen.HOME:
		return go_home()
	if screen == Screen.POSTCARD:
		return go_to_postcard(_resume_slot())
	if screen == Screen.DAILY and not Daily.is_unlocked():
		return ERR_UNAVAILABLE
	return _p2.route(screen, _level_slot)


func handle_back() -> Error:
	if _screen == Screen.SETTINGS and settings_available() and _p2 != null and not _p2.busy:
		if _settings_session.handle_licences_back():
			return OK
		if not _settings_session.can_leave():
			return ERR_BUSY
	if (
		_screen == Screen.DAILY
		and is_instance_valid(_mounted)
		and _mounted.has_method("handle_back")
		and _mounted.call("handle_back")
	):
		return OK
	return _p2.back() if _p2 != null else ERR_UNAVAILABLE


func enqueue_toast(key: String, variant: StringName = &"info", first_screen: bool = false) -> Error:
	return _p2.enqueue(key, variant, first_screen) if _p2 != null else ERR_UNAVAILABLE


func _on_backup_restored() -> void:
	enqueue_toast("nav.toast.backup_restored", &"info", true)


func _resume_slot() -> int:
	return clampi(_saved_slot(str(_save.get_setting(&"language"))), 1, _content.slot_count())


func _prepare_leave() -> Error:
	if _screen == Screen.BOOT:
		return OK
	if not is_instance_valid(_save) or not _save.is_loaded():
		return OK if _screen == Screen.BOOT else ERR_UNCONFIGURED
	if _save.writes_blocked():
		return ERR_BUSY
	if _screen == Screen.SETTINGS and settings_available() and not _settings_session.can_leave():
		return ERR_BUSY
	if _screen in [Screen.LEVEL, Screen.HOME] and is_instance_valid(_mounted):
		if _mounted.has_method("prepare_navigation"):
			var error: Error = _mounted.call("prepare_navigation")
			if error != OK:
				return error
	return _save.flush()


func _mount_p2(screen: Screen, slot: int, reveal_latest: bool = false) -> void:
	_level_slot = slot
	_enter(screen, reveal_latest)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _p2 != null and is_in_group(BACK_GROUP):
		handle_back()


func _unhandled_input(event: InputEvent) -> void:
	if (
		_p2 != null
		and is_in_group(BACK_GROUP)
		and event.is_action_pressed(&"ui_cancel")
		and not event.is_echo()
	):
		handle_back()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	_disconnect_continue()
	if _p2 != null:
		_p2.close()
	_discard_mounted()
	if is_instance_valid(_host) and _host.tree_exiting.is_connected(_on_host_exit):
		_host.tree_exiting.disconnect(_on_host_exit)
	if is_instance_valid(_save) and _save.backup_restored.is_connected(_on_backup_restored):
		_save.backup_restored.disconnect(_on_backup_restored)


func _on_host_exit() -> void:
	_continue_intent = Vector2i.ZERO
	remove_from_group(BACK_GROUP)
	if _p2 != null:
		_p2.reset()


func _valid_level(slot: int) -> bool:
	return is_instance_valid(_content) and _content.level_for_slot(slot) != null


## @api Location selection is a route slot, never a change to campaign progress.
func go_to_postcard(slot: int, reveal_latest: bool = false) -> Error:
	if _p2 == null or _screen == Screen.BOOT:
		return ERR_UNCONFIGURED
	return _p2.route(Screen.POSTCARD, slot, true, reveal_latest)


## @api Committed location credits, including before Home unlock; no grants or live writes.
func postcard_piece_count(slot: int) -> int:
	if _p2 == null:
		return 0
	var context: Dictionary = _postcard_context(slot)
	if context.is_empty():
		return 0
	return clampi(
		int(context.progress.get("location_pieces", {}).get(context.location.id, 0)),
		0,
		maxi(_config.get_int(&"meta.postcard.pieces"), 0)
	)


## @api Explicit P2 binding; navigation waits for this exact provider before routing.
func configure_campaign_continue(service: Node, economy: Node) -> Error:
	if _p2 == null:
		return ERR_UNCONFIGURED
	if _p2.busy:
		return ERR_BUSY
	if (
		not service is MONETIZATION_SCRIPT
		or not service.matches_tool_owners(_save, economy, _config)
	):
		return ERR_INVALID_PARAMETER
	_disconnect_continue()
	_continue_service = service
	_continue_economy = economy
	service.continuation_ready.connect(_continue_ready)
	return OK


func _disconnect_continue() -> void:
	if (
		is_instance_valid(_continue_service)
		and _continue_service.continuation_ready.is_connected(_continue_ready)
	):
		_continue_service.continuation_ready.disconnect(_continue_ready)
	_continue_service = null
	_continue_economy = null
	_continue_intent = Vector2i.ZERO


func _continue_ready(slot: int) -> void:
	if _continue_intent.x != slot or slot == 0:
		return
	var intent: Vector2i = _continue_intent
	_continue_intent = Vector2i.ZERO
	_p2.busy = false
	var error: Error = ERR_UNCONFIGURED
	if (
		is_instance_valid(_continue_service)
		and _continue_service.matches_tool_owners(_save, _continue_economy, _config)
	):
		error = _route_campaign_continue(intent.x, intent.y)
	if error != OK:
		campaign_continue_failed.emit(error)


## @api Optional exact-owner provider barrier; all screen ordering stays here.
# gdlint: disable=max-returns
func continue_campaign(completed_slot: int, previous_pieces: int) -> Error:
	if _continue_service == null:
		return _route_campaign_continue(completed_slot, previous_pieces)
	if _p2.busy:
		return ERR_BUSY
	if _screen != Screen.LEVEL or _level_slot != completed_slot or previous_pieces < 0:
		return ERR_INVALID_PARAMETER
	var context: Dictionary = _postcard_context(completed_slot)
	if context.is_empty() or int(context.progress.current_slot) <= completed_slot:
		return ERR_UNAVAILABLE
	if (
		not is_instance_valid(_continue_service)
		or not _continue_service.matches_tool_owners(_save, _continue_economy, _config)
	):
		return ERR_UNCONFIGURED
	var leave_error: Error = _prepare_leave()
	if leave_error != OK:
		return leave_error
	_continue_intent = Vector2i(completed_slot, previous_pieces)
	_p2.busy = true
	var error: Error = _continue_service.before_next_level(completed_slot)
	if error != OK:
		_continue_intent = Vector2i.ZERO
		_p2.busy = false
	return error


# gdlint: enable=max-returns
func _route_campaign_continue(completed_slot: int, previous_pieces: int) -> Error:
	if _p2 == null:
		return go_to_level(completed_slot + 1)
	if _p2.busy:
		return ERR_BUSY
	if _screen != Screen.LEVEL or _level_slot != completed_slot or previous_pieces < 0:
		return ERR_INVALID_PARAMETER
	_p2.busy = true
	var context: Dictionary = _postcard_context(completed_slot)
	if context.is_empty() or int(context.progress.current_slot) <= completed_slot:
		_p2.busy = false
		return ERR_UNAVAILABLE
	var show_postcard: bool = (
		home_unlocked()
		and previous_pieces < _config.get_int(&"meta.postcard.pieces")
		and postcard_piece_count(completed_slot) > previous_pieces
	)
	_p2.busy = false
	var next_slot: int = int(context.progress.current_slot)
	if not show_postcard and next_slot > _content.slot_count() and can_continue_after_last_level():
		return go_home()
	return go_to_postcard(completed_slot, true) if show_postcard else go_to_level(next_slot)


## @api The live offline campaign can reach Home after all shipped slots are complete.
func can_continue_after_last_level() -> bool:
	var campaign: RefCounted = _active_campaign()
	return campaign != null and campaign.is_live_level(mounted_screen()) and home_unlocked()


func _postcard_context(slot: int) -> Dictionary:
	if (
		not is_instance_valid(_save)
		or not _save.is_loaded()
		or not is_instance_valid(_content)
		or not _content.is_loaded()
		or not is_instance_valid(_config)
		or not _config.has_key(&"meta.postcard.pieces")
	):
		return {}
	var view: Dictionary = _save.committed_view()
	if view.error != OK or view.sections.settings.language != _content.get_language():
		return {}
	var location: Dictionary = _content.location_for_slot(slot)
	if location.is_empty():
		return {}
	var state: Dictionary = view.sections.progress.by_lang.get(
		str(view.sections.settings.language), SaveSchema.LANGUAGE_STATE
	)
	return {"location": location, "progress": state}
