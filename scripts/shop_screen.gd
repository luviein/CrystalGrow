## ShopScreen — attach to ScreenContainer/ShopScreen (Control)
## Mirrors ShopFragment + ShopViewModel + ShopRepository.
extends Control

# Each tier row: a scene you build manually (see node walkthrough).
# For now we generate labels/buttons in code for each tier.

@onready var tier_list: VBoxContainer = $ScrollContainer/TierList
@onready var error_label: Label       = $ErrorLabel

func _ready() -> void:
	refresh()

func refresh() -> void:
	_build_tier_list()

func _build_tier_list() -> void:
	for child in tier_list.get_children():
		child.queue_free()

	for tier_key in CrystalData.tier_keys():
		var tier: Dictionary = CrystalData.TIERS[tier_key]
		var row := HBoxContainer.new()

		var name_lbl := Label.new()
		name_lbl.text = tier["display_name"]
		name_lbl.add_theme_color_override("font_color", tier["color"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var price_lbl := Label.new()
		price_lbl.text = "✦ %d" % tier["kit_price"]
		row.add_child(price_lbl)

		var buy_btn := Button.new()
		buy_btn.text = "BUY"
		buy_btn.pressed.connect(_on_buy_pressed.bind(tier_key, tier["kit_price"]))
		row.add_child(buy_btn)

		tier_list.add_child(row)

func _on_buy_pressed(tier_key: String, price: int) -> void:
	if GameState.coins < price:
		error_label.text = "Not enough coins!"
		error_label.visible = true
		return
	error_label.visible = false
	var kit := GameState.purchase_kit(tier_key)
	if kit.is_empty():
		error_label.text = "Purchase failed."
		error_label.visible = true
