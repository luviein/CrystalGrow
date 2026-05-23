## GrowScreen — attach to ScreenContainer/GrowScreen (Control)
## Mirrors GrowFragment + GrowViewModel.
extends Control

@onready var kit_list:    VBoxContainer     = $ScrollContainer/KitList
@onready var empty_label: Label             = $EmptyLabel
@onready var harvest_dialog: ConfirmationDialog = $HarvestDialog

var _pending_kit_id: String = ""

func _ready() -> void:
	GameState.kit_updated.connect(_on_kit_updated)
	GameState.kit_removed.connect(func(_id): refresh())
	harvest_dialog.confirmed.connect(_on_harvest_confirm)
	# A second button on the dialog: "Sell to Vendor"
	harvest_dialog.add_button("Sell to Vendor", true, "sell")
	harvest_dialog.custom_action.connect(_on_harvest_custom)
	refresh()

func refresh() -> void:
	_build_kit_list()
	empty_label.visible = GameState.active_kits.is_empty()

func _build_kit_list() -> void:
	for child in kit_list.get_children():
		child.queue_free()

	for kit in GameState.active_kits:
		var row := VBoxContainer.new()

		var header := Label.new()
		header.text = "%s Kit" % CrystalData.tier_display_name(kit["tier"])
		header.add_theme_color_override("font_color", CrystalData.tier_color(kit["tier"]))
		row.add_child(header)

		if kit["is_grown"]:
			var ready_lbl := Label.new()
			ready_lbl.text = "✦ Ready to harvest!"
			row.add_child(ready_lbl)

			var harvest_btn := Button.new()
			harvest_btn.text = "HARVEST"
			harvest_btn.pressed.connect(_show_harvest_dialog.bind(kit["id"]))
			row.add_child(harvest_btn)
		else:
			var progress_lbl := Label.new()
			progress_lbl.text = "Waterings: %d / %d" % [kit["waterings_done"], kit["waterings_required"]]
			row.add_child(progress_lbl)

			var water_btn := Button.new()
			water_btn.text = "WATER"
			water_btn.pressed.connect(_on_water_pressed.bind(kit["id"]))
			row.add_child(water_btn)

		kit_list.add_child(row)

func _on_water_pressed(kit_id: String) -> void:
	GameState.water_kit(kit_id)

func _show_harvest_dialog(kit_id: String) -> void:
	_pending_kit_id = kit_id
	var kit := _find_kit(kit_id)
	if kit.is_empty():
		return
	var crystal: Dictionary = kit["grown_crystal"]
	harvest_dialog.title   = crystal.get("name", "Crystal")
	harvest_dialog.dialog_text = "%s\n\nEst. value: ~%d ✦" % [
		crystal.get("description", ""),
		GameState._sell_value(crystal)
	]
	harvest_dialog.popup_centered()

func _on_harvest_confirm() -> void:
	# "Add to Collection" button
	GameState.collect_crystal(_pending_kit_id)
	_pending_kit_id = ""
	refresh()

func _on_harvest_custom(action: StringName) -> void:
	if action == "sell":
		GameState.sell_kit_crystal(_pending_kit_id)
		_pending_kit_id = ""
		refresh()

func _on_kit_updated(kit: Dictionary) -> void:
	if visible:
		refresh()

func _find_kit(kit_id: String) -> Dictionary:
	for kit in GameState.active_kits:
		if kit["id"] == kit_id:
			return kit
	return {}
