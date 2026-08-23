## CollectionScreen — attach to ScreenContainer/CollectionScreen
class_name CollectionScreen
extends Control

signal close_requested

@onready var crystal_list: GridContainer = $ScrollContainer/CrystalList
@onready var empty_label:  Label         = $EmptyLabel
@onready var count_label:  Label         = $Header/CountLabel
@onready var close_btn:    Button        = $Header/CloseBtn

const TIER_STARS: Dictionary = {
	"BASIC": "⭐", "UNCOMMON": "⭐⭐", "RARE": "⭐⭐⭐",
	"EPIC": "⭐⭐⭐⭐", "LEGENDARY": "⭐⭐⭐⭐⭐"
}

func _ready() -> void:
	close_btn.pressed.connect(func(): close_requested.emit())
	GameState.crystal_collected.connect(func(_c): refresh())
	GameState.crystal_sold.connect(func(_c, _v): refresh())
	refresh()

func refresh() -> void:
	_build_crystal_list()
	var n := GameState.collection.size()
	count_label.text = "%d crystal%s" % [n, "s" if n != 1 else ""]
	empty_label.visible = GameState.collection.is_empty()

func _build_crystal_list() -> void:
	for child in crystal_list.get_children():
		child.queue_free()
	for crystal in GameState.collection:
		crystal_list.add_child(_make_card(crystal))

func _make_card(crystal: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.047, 0.4, 0.298, 0.6)
	cs.set_corner_radius_all(12)
	cs.border_width_top = 2; cs.border_width_right = 2
	cs.border_width_bottom = 2; cs.border_width_left = 2
	cs.border_color = Color(0.204, 0.827, 0.600, 0.3)
	cs.content_margin_left = 10; cs.content_margin_right = 10
	cs.content_margin_top = 10; cs.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", cs)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	# Image area
	var img_bg := ColorRect.new()
	img_bg.color = Color(0.016, 0.471, 0.341, 0.4)
	img_bg.custom_minimum_size = Vector2(0, 90)
	img_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(img_bg)
	var img_lbl := Label.new()
	img_lbl.text = "💎"
	img_lbl.add_theme_font_size_override("font_size", 38)
	img_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	img_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	img_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img_bg.add_child(img_lbl)

	# Name
	var name_lbl := Label.new()
	name_lbl.text = crystal.get("name", "?")
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color(0.820, 0.980, 0.898, 1))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(name_lbl)

	# Rarity stars
	var tier_key: String = crystal.get("tier", "BASIC")
	var rarity_lbl := Label.new()
	rarity_lbl.text = "Rarity: " + str(TIER_STARS.get(tier_key, "⭐"))
	rarity_lbl.add_theme_font_size_override("font_size", 12)
	rarity_lbl.add_theme_color_override("font_color", Color(0.655, 0.953, 0.816, 0.8))
	vbox.add_child(rarity_lbl)

	# Value
	var value_lbl := Label.new()
	value_lbl.text = "Value: %d ✦" % GameState._sell_value(crystal)
	value_lbl.add_theme_font_size_override("font_size", 13)
	value_lbl.add_theme_color_override("font_color", Color(0.431, 0.906, 0.718, 1))
	vbox.add_child(value_lbl)

	# Sell button
	var sell_btn := Button.new()
	sell_btn.text = "Sell"
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.020, 0.588, 0.412, 1)
	bs.set_corner_radius_all(8)
	bs.content_margin_top = 4; bs.content_margin_bottom = 4
	sell_btn.add_theme_stylebox_override("normal", bs)
	sell_btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_btn.pressed.connect(_on_sell_pressed.bind(crystal["id"]))
	vbox.add_child(sell_btn)

	return card

func _on_sell_pressed(crystal_id: String) -> void:
	GameState.sell_collected_crystal(crystal_id)
