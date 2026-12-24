extends ServiceStub
## @api Content autoload: manifest, campaign packs on demand, LevelData by slot.
## ARCHITECTURE.md#content.
## Loading is explicit (Nav calls load_manifest); a broken pack fails softly via pack_failed.

## @api A pack could not be read, failed its hash in debug, or did not match the manifest.
signal pack_failed(file: String, error: Error)

const SCHEMA_VERSION: int = 1
const PACK_PATH: String = "packs/"

var _language: String = ""
var _directory: String = ""
var _content_version: int = 0
var _manifest_hash: String = ""
var _slots: int = 0
var _packs: Array[Dictionary] = []
var _cached_file: String = ""
var _cached_levels: Array[LevelData] = []
var _catalog: ContentCatalog
var _daily: Dictionary = {}
var _daily_levels: Array[LevelData] = []
var _check_hashes: bool = OS.is_debug_build()


## @api Read <root>/<language>/manifest.json. On any error the previous manifest stays active.
func load_manifest(language: String, root: String = "res://content") -> Error:
	var directory: String = root.path_join(language)
	var path: String = directory.path_join("manifest.json")
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var accepted_bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var data: Variant = JSON.parse_string(accepted_bytes.get_string_from_utf8())
	if not data is Dictionary:
		return ERR_PARSE_ERROR
	var manifest: Dictionary = data
	if (
		_positive(manifest.get("schema_version")) != SCHEMA_VERSION
		or not manifest.get("lang") is String
		or manifest["lang"] != language
	):
		return ERR_INVALID_DATA
	var version: int = _positive(manifest.get("content_version"))
	var slots: int = _positive(manifest.get("slots"))
	var packs: Array[Dictionary] = _read_packs(manifest.get("packs"), slots)
	if version < 1 or slots < 1 or packs.is_empty():
		return ERR_INVALID_DATA
	var catalog: ContentCatalog = ContentCatalog.from_manifest(manifest)
	var daily: Variant = _daily_entry(manifest.get("daily"))
	if catalog == null or daily == null:
		return ERR_INVALID_DATA
	var hash: HashingContext = HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(accepted_bytes)
	_manifest_hash = hash.finish().hex_encode()
	_catalog = catalog
	_daily = daily
	_daily_levels = []
	_language = language
	_directory = directory
	_content_version = version
	_slots = slots
	_packs = packs
	_cached_file = ""
	_cached_levels = []
	return OK


## @api True once a manifest has loaded.
func is_loaded() -> bool:
	return _slots > 0


## @api Language of the loaded manifest; "" before load.
func get_language() -> String:
	return _language


## @api Manifest content_version (FR-ANL-03); 0 before load.
func content_version() -> int:
	return _content_version


## @api Number of campaign slots in the loaded manifest.
func slot_count() -> int:
	return _slots


## @api Level for a campaign slot, or null. A slot outside 1..slot_count() is null without a signal.
func level_for_slot(slot: int) -> LevelData:
	if slot < 1 or slot > _slots:
		return null
	for pack: Dictionary in _packs:
		if slot >= pack["first"] and slot <= pack["last"]:
			if _cached_file != pack["file"] and not _load_pack(pack):
				return null
			return _cached_levels[slot - int(pack["first"])]
	return null


## @api Independent ordered regions, or [] before a manifest loads.
func regions() -> Array[Dictionary]:
	return _catalog.regions() if _catalog != null else []


## @api Independent ordered locations, or [] before a manifest loads.
func locations() -> Array[Dictionary]:
	return _catalog.locations() if _catalog != null else []


## @api Number of puzzles in the daily pool; 0 when this content ships none.
func daily_count() -> int:
	return int(_daily.get("count", 0))


## @api Daily puzzle by 1-based pool index, or null. The pool is read once and kept.
func daily_level(index: int) -> LevelData:
	if index < 1 or index > daily_count():
		return null
	if _daily_levels.is_empty():
		var error: Error = _read_daily()
		if error != OK:
			pack_failed.emit(str(_daily["file"]), error)
			return null
	return _daily_levels[index - 1]


## @api Independent location metadata; legacy campaign uses a virtual campaign location.
func location_for_slot(slot: int) -> Dictionary:
	return _catalog.location_for_slot(slot) if _catalog != null else {}


## @api Independent region metadata, or {} before load/outside the campaign.
func region_for_slot(slot: int) -> Dictionary:
	return _catalog.region_for_slot(slot) if _catalog != null else {}


## @api Sparse manifest landmark flag without pack I/O; absent/out-of-range is false.
func is_landmark(slot: int) -> bool:
	return _catalog != null and _catalog.is_landmark(slot)


func _read_packs(value: Variant, slots: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	var next: int = 1
	for entry: Variant in value:
		if not entry is Dictionary:
			return []
		var pack: Dictionary = entry
		var file: Variant = pack.get("file")
		var first: int = _positive(pack.get("first"))
		var last: int = _positive(pack.get("last"))
		if (
			not file is String
			or not _safe_path(file)
			or not pack.get("kind") is String
			or pack["kind"] != "campaign"
		):
			return []
		if not pack.get("sha256") is String or first != next or last < first:
			return []
		result.append({"file": file, "first": first, "last": last, "sha256": pack["sha256"]})
		next = last + 1
	if next != slots + 1:
		return []
	return result


## Empty when daily has not shipped; null when the manifest entry is malformed.
func _daily_entry(value: Variant) -> Variant:
	if value == null:
		return {}
	if (
		not value is Dictionary
		or not value.get("file") is String
		or not _safe_path(value["file"])
		or not value.get("sha256") is String
		or _positive(value.get("count")) == 0
	):
		return null
	return {"file": value["file"], "sha256": value["sha256"], "count": _positive(value["count"])}


func _read_daily() -> Error:
	var path: String = _directory.path_join(str(_daily["file"]))
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	if _check_hashes and FileAccess.get_sha256(path) != str(_daily["sha256"]):
		return ERR_FILE_CORRUPT
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if (
		not data is Dictionary
		or data.get("kind") != "daily"
		or data.get("lang") != _language
		or not data.get("levels") is Array
		or (data["levels"] as Array).size() != daily_count()
	):
		return ERR_INVALID_DATA
	var levels: Array[LevelData] = []
	for entry: Variant in data["levels"]:
		var level: LevelData = LevelData.from_dict(entry) if entry is Dictionary else null
		if level == null:
			return ERR_INVALID_DATA
		levels.append(level)
	_daily_levels = levels
	return OK


func _load_pack(pack: Dictionary) -> bool:
	var file: String = pack["file"]
	var levels: Array[LevelData] = []
	var error: Error = _read_levels(_directory.path_join(file), pack, levels)
	if error != OK:
		pack_failed.emit(file, error)
		return false
	_cached_file = file
	_cached_levels = levels
	return true


func _read_levels(path: String, pack: Dictionary, levels: Array[LevelData]) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	if _check_hashes and FileAccess.get_sha256(path) != (pack["sha256"] as String).to_lower():
		return ERR_FILE_CORRUPT
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return ERR_PARSE_ERROR
	var header: Dictionary = data
	if not _header_ok(header, pack):
		return ERR_INVALID_DATA
	var entries: Array = header["levels"]
	var first: int = pack["first"]
	for index: int in entries.size():
		var level: LevelData = null
		if entries[index] is Dictionary:
			level = LevelData.from_dict(entries[index])
		if level == null or level.get_slot() != first + index:
			return ERR_INVALID_DATA
		levels.append(level)
	return OK


func _header_ok(header: Dictionary, pack: Dictionary) -> bool:
	if (
		_positive(header.get("schema_version")) != SCHEMA_VERSION
		or not header.get("lang") is String
		or header["lang"] != _language
	):
		return false
	if (
		not header.get("kind") is String
		or header["kind"] != "campaign"
		or not header.get("levels") is Array
	):
		return false
	return (header["levels"] as Array).size() == int(pack["last"]) - int(pack["first"]) + 1


func _safe_path(file: String) -> bool:
	return (
		file.begins_with(PACK_PATH)
		and file.get_extension() == "json"
		and not file.contains("..")
		and file.count("/") == 1
	)


static func _positive(value: Variant) -> int:
	if not (value is float or value is int):
		return 0
	var number: float = float(value)
	if number != floorf(number) or number < 1:
		return 0
	return int(number)


## @api Identity of the exact accepted manifest; failed loads retain the prior identity.
func manifest_hash() -> String:
	return _manifest_hash
