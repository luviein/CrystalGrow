## GrowScreen — attach to ScreenContainer/GrowScreen
class_name GrowScreen
extends Control

signal close_requested

@onready var kit_list:       GridContainer       = $ScrollContainer/KitList
@onready var empty_label:    Label               = $EmptyLabel
@onready var harvest_dialog: ConfirmationDialog  = $HarvestDialog
@onready var close_btn:      Button              = $TitleBar/CloseBtn

var _pending_kit_id: String = ""

const TIER_EMOJI: Dictionary = {
	"BASIC": "🌱", "UNCOMMON": "🌿", "RARE": "💎", "EPIC": "✨", "LEGENDARY": "🌟"
}

func _ready() -> void:
	close_btn.pressed.connect(func(): close_requested.emit())
	GameState.kit_updated.connect(_on_kit_updated)
	GameState.kit_removed.connect(func(_id): refresh())
	harvest_dialog.confirmed.connect(_on_harvest_confirm)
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
		kit_list.add_child(_make_card(kit))

func _make_card(kit: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.529, 0.251, 0.047, 0.6)
	cs.set_corner_radius_all(12)
	cs.border_width_top = 2; cs.border_width_right = 2
	cs.border_width_bottom = 2; cs.border_width_left = 2
	cs.border_color = Color(0.984, 0.749, 0.141, 0.3)
	cs.content_margin_left = 16; cs.content_margin_right = 16
	cs.content_margin_top = 16; cs.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", cs)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	card.add_child(hbox)

	# Left: crystal image
	var img_bg := ColorRect.new()
	img_bg.color = Color(0.706, 0.325, 0.035, 0.4)
	img_bg.custom_minimum_size = Vector2(100, 100)
	hbox.add_child(img_bg)
	var emoji: String = TIER_EMOJI.get(kit["tier"], "💎")
	if kit["is_grown"]:
		emoji = "💎"
	var img_lbl := Label.new()
	img_lbl.text = emoji
	img_lbl.add_theme_font_size_override("font_size", 44)
	img_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	img_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	img_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img_bg.add_child(img_lbl)

	# Right: info
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	hbox.add_child(vbox)

	var name_lbl := Label.new()
	name_lbl.text = CrystalData.tier_display_name(kit["tier"]) + " Crystal"
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", Color(0.992, 0.906, 0.541, 1))
	vbox.add_child(name_lbl)

	var stage_lbl := Label.new()
	stage_lbl.text = "Stage %d / %d" % [kit["waterings_done"], kit["waterings_required"]]
	stage_lbl.add_theme_font_size_override("font_size", 14)
	stage_lbl.add_theme_color_override("font_color", Color(0.992, 0.906, 0.541, 0.75))
	vbox.add_child(stage_lbl)

	var status_lbl := Label.new()
	if kit["is_grown"]:
		status_lbl.text = "Ready!"
	else:
		var remaining: int = kit["waterings_required"] - kit["waterings_done"]
		status_lbl.text = "%d watering%s left" % [remaining, "s" if remaining != 1 else ""]
	status_lbl.add_theme_font_size_override("font_size", 14)
	status_lbl.add_theme_color_override("font_color", Color(0.984, 0.749, 0.141, 1))
	vbox.add_child(status_lbl)

	# Progress bar
	var progress := ProgressBar.new()
	progress.min_value = 0
	progress.max_value = kit["waterings_required"]
	progress.value = kit["waterings_done"]
	progress.custom_minimum_size = Vector2(0, 12)
	progress.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.18, 0.09, 0.02, 0.6)
	track.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.984, 0.749, 0.141, 1)
	fill.set_corner_radius_all(6)
	progress.add_theme_stylebox_override("background", track)
	progress.add_theme_stylebox_override("fill", fill)
	vbox.add_child(progress)

	# Action button
	var action_btn := Button.new()
	var bs := StyleBoxFlat.new()
	bs.set_corner_radius_all(8)
	bs.content_margin_top = 5; bs.content_margin_bottom = 5
	bs.content_margin_left = 12; bs.content_margin_right = 12

	if kit["is_grown"]:
		action_btn.text = "Harvest"
		bs.bg_color = Color(0.984, 0.749, 0.141, 1)
		action_btn.add_theme_color_override("font_color", Color(0.2, 0.1, 0.0, 1))
		action_btn.pressed.connect(_show_harvest_dialog.bind(kit["id"]))
	else:
		action_btn.text = "Boost Growth"
		bs.bg_color = Color(0.851, 0.467, 0.024, 1)
		action_btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
		action_btn.pressed.connect(_on_water_pressed.bind(kit["id"]))

	action_btn.add_theme_stylebox_override("normal", bs)
	vbox.add_child(action_btn)

	return card

func _on_water_pressed(kit_id: String) -> void:
	GameState.water_kit(kit_id)

func _show_harvest_dialog(kit_id: String) -> void:
	_pending_kit_id = kit_id
	var kit := _find_kit(kit_id)
	if kit.is_empty():
		return
	var crystal: Dictionary = kit["grown_crystal"]
	harvest_dialog.title = crystal.get("name", "Crystal")
	harvest_dialog.dialog_text = "%s\n\nEst. value: ~%d ✦" % [
		crystal.get("description", ""),
		GameState._sell_value(crystal)
	]
	harvest_dialog.popup_centered()

func _on_harvest_confirm() -> void:
	GameState.collect_crystal(_pending_kit_id)
	_pending_kit_id = ""
	refresh()

func _on_harvest_custom(action: StringName) -> void:
	if action == "sell":
		GameState.sell_kit_crystal(_pending_kit_id)
		_pending_kit_id = ""
		harvest_dialog.hide()
		refresh()

func _on_kit_updated(kit: Dictionary) -> void:
	if visible:
		refresh()

func _find_kit(kit_id: String) -> Dictionary:
	for kit in GameState.active_kits:
		if kit["id"] == kit_id:
			return kit
	return {}
