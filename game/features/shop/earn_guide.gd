class_name EarnGuide
extends VBoxContainer
## Ways to earn coins by playing. Shown wherever this build has no store to open.

const CONFIG_SCRIPT: Script = preload("res://services/config.gd")
const ROWS: Array[Array] = [
	[&"economy.reward.level_complete", "shop.earn.level", "res://assets/icons/star.svg"],
	[&"economy.reward.bonus_chest", "shop.earn.chest", "res://assets/icons/gift.svg"],
	[&"economy.reward.daily", "shop.earn.daily", "res://assets/icons/calendar-days.svg"]
]

var _config: CONFIG_SCRIPT
var _labels: Array[Label] = []
var _panels: Array[PanelContainer] = []
var _icons: Array[TextureRect] = []


func configure(config: CONFIG_SCRIPT) -> void:
	_config = config


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", Tokens.Space.S)
	for entry: Array in ROWS:
		if _config == null or not _config.has_key(entry[0]):
			continue
		var panel: PanelContainer = PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		_panels.append(panel)
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", Tokens.Space.M)
		panel.add_child(row)
		var icon: TextureRect = CatalogSurface.icon(
			load(str(entry[2])) as Texture2D, Tokens.Space.XL
		)
		row.add_child(icon)
		_icons.append(icon)
		var label: Label = CatalogSurface.label()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		label.set_meta(&"key", str(entry[1]))
		row.add_child(label)
		_labels.append(label)
		var amount: CurrencyPill = CurrencyPill.new()
		row.add_child(amount)
		amount.set_value(_config.get_int(entry[0]), false)
		amount.fit_value()
	_refresh()


func _refresh() -> void:
	for label: Label in _labels:
		label.text = tr(str(label.get_meta(&"key")))
	for index: int in _panels.size():
		var box: StyleBoxFlat = CatalogSurface.panel(self, Tokens.Space.S, Tokens.Radius.M, &"NONE")
		box.content_margin_left = Tokens.Space.M
		box.bg_color = get_theme_color(&"SURFACE_ALT", &"Palette")
		_panels[index].add_theme_stylebox_override("panel", box)
		_icons[index].modulate = get_theme_color(&"PRIMARY", &"Palette")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_TRANSLATION_CHANGED, NOTIFICATION_THEME_CHANGED]:
		_refresh()
