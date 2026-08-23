## ShopScreen — attach to ScreenContainer/ShopScreen
class_name ShopScreen
extends Control

signal close_requested

@onready var tier_list:      GridContainer   = $ScrollContainer/TierList
@onready var error_label:    Label           = $ErrorLabel
@onready var close_btn:      Button          = $TitleBar/CloseBtn
@onready var scroll_container: ScrollContainer = $ScrollContainer

var _drag_scrolling := false
var _drag_start_y   := 0.0
var _scroll_start   := 0

func _ready() -> void:
	close_btn.pressed.connect(func(): close_requested.emit())
	refresh()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag_scrolling = event.pressed
		if event.pressed:
			_drag_start_y = event.position.y
			_scroll_start = scroll_container.scroll_vertical
	elif event is InputEventMouseMotion and _drag_scrolling:
		var delta: float = _drag_start_y - event.position.y
		scroll_container.scroll_vertical = _scroll_start + int(delta)
	elif event is InputEventScreenDrag:
		scroll_container.scroll_vertical -= int(event.relative.y)

func refresh() -> void:
	_build_tier_list()

func _build_tier_list() -> void:
	for child in tier_list.get_children():
		child.queue_free()
	for tier_key in CrystalData.tier_keys():
		var tier: Dictionary = CrystalData.TIERS[tier_key]
		tier_list.add_child(_make_card(tier_key, tier))

func _make_card(tier_key: String, tier: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.302, 0.137, 0.514, 0.6)
	cs.set_corner_radius_all(12)
	cs.border_width_top = 2; cs.border_width_right = 2
	cs.border_width_bottom = 2; cs.border_width_left = 2
	cs.border_color = Color(0.655, 0.545, 0.980, 0.3)
	cs.content_margin_left = 12; cs.content_margin_right = 12
	cs.content_margin_top = 12; cs.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", cs)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	# Image area
	var img_bg := ColorRect.new()
	img_bg.color = Color(0.427, 0.157, 0.851, 0.4)
	img_bg.custom_minimum_size = Vector2(0, 110)
	img_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(img_bg)
	var img_lbl := Label.new()
	img_lbl.text = "💎"
	img_lbl.add_theme_font_size_override("font_size", 44)
	img_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	img_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img_bg.add_child(img_lbl)

	# Name + description
	var name_lbl := Label.new()
	name_lbl.text = tier["display_name"] + " Kit"
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", Color(0.929, 0.914, 0.996, 1))
	vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = "Perfect for growing rare crystals"
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", Color(0.867, 0.839, 0.996, 0.75))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# Buy button
	var buy_btn := Button.new()
	buy_btn.text = "Buy  —  %d 💰" % tier["kit_price"]
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.486, 0.227, 0.929, 1)
	bs.set_corner_radius_all(8)
	bs.content_margin_top = 6; bs.content_margin_bottom = 6
	buy_btn.add_theme_stylebox_override("normal", bs)
	buy_btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_btn.pressed.connect(_on_buy_pressed.bind(tier_key, tier["kit_price"]))
	vbox.add_child(buy_btn)

	return card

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
