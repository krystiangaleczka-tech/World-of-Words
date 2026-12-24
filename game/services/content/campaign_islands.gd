class_name CampaignIslands
extends RefCounted
## @api Illustrated islands of the shipped campaign: manifest locations plus their artwork.
## Metadata is read once; textures load on demand so only the visible island stays in memory.

const CONTENT_SCRIPT: Script = preload("res://services/content.gd")
const ART_DIRECTORY: String = "res://assets/art/islands"
const CATALOG: String = ART_DIRECTORY + "/islands.json"
const VIEWS_PER_ISLAND: int = 3
const THEMES: Array[StringName] = [&"river", &"orchard", &"lake", &"foothills"]
const MOODS: Array[StringName] = [&"day", &"dusk", &"night", &"winter"]


class Island:
	extends RefCounted
	## One campaign location with its painted theme and time of day.
	var id: String
	var name_key: String
	var first: int
	var last: int
	var theme_name: StringName
	var mood: StringName

	func level_count() -> int:
		return last - first + 1

	func accent() -> Color:
		return Tokens.island_accent(theme_name, mood)

	func marker() -> Texture2D:
		return load("%s/island-%s-%s.webp" % [ART_DIRECTORY, theme_name, mood]) as Texture2D

	## Each view holds for a stretch of levels, so scenery changes as a small reward.
	func background(slot: int) -> Texture2D:
		var step: int = clampi(slot - first, 0, level_count() - 1)
		var view: int = step * VIEWS_PER_ISLAND / level_count() + 1
		return view_texture(view)

	func view_texture(view: int) -> Texture2D:
		return load("%s/%s-%d-%s.webp" % [ART_DIRECTORY, theme_name, view, mood]) as Texture2D


var islands: Array[Island] = []


## @api Null when the manifest has no illustrated locations (legacy or fixture content).
static func load_for(content: CONTENT_SCRIPT) -> CampaignIslands:
	if not is_instance_valid(content) or not content.is_loaded():
		return null
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	if not catalog is Dictionary:
		return null
	var result: CampaignIslands = CampaignIslands.new()
	for location: Dictionary in content.locations():
		var art: Variant = catalog.get(location["id"])
		if not art is Dictionary:
			return null
		var island: Island = Island.new()
		island.id = location["id"]
		island.name_key = location["name_key"]
		island.first = location["first"]
		island.last = location["last"]
		island.theme_name = StringName(str(art.get("theme")))
		island.mood = StringName(str(art.get("mood")))
		if island.theme_name not in THEMES or island.mood not in MOODS:
			return null
		result.islands.append(island)
	return result if not result.islands.is_empty() else null


func background_for_slot(slot: int) -> Texture2D:
	var island: Island = island_for_slot(slot)
	return island.background(slot) if island != null else null


func island_for_slot(slot: int) -> Island:
	var index: int = index_for_slot(slot)
	return islands[index] if index >= 0 else null


func index_for_slot(slot: int) -> int:
	for index: int in islands.size():
		if slot >= islands[index].first and slot <= islands[index].last:
			return index
	return -1
