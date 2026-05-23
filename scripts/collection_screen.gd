## CollectionScreen — attach to ScreenContainer/CollectionScreen (Control)
## Mirrors CollectionFragment + CollectionViewModel.
extends Control

@onready var crystal_list: VBoxContainer = $ScrollContainer/CrystalList
@onready var empty_label:  Label         = $EmptyLabel
@onready var count_label:  Label         = $Header/CountLabel

func _ready() -> void:
	GameState.crystal_collected.connect(func(_c): refresh())
	GameState.crystal_sold.connect(func(_c, _v): refresh())
	refresh()

func refresh() -> void:
	_build_crystal_list()
	var n := GameState.collection.size()
	count_label.text  = "%d crystal%s" % [n, "s" if n != 1 else ""]
	empty_label.visible = GameState.collection.is_empty()

func _build_crystal_list() -> void:
	for child in crystal_list.get_children():
		child.queue_free()

	for crystal in GameState.collection:
		var row := HBoxContainer.new()

		var name_lbl := Label.new()
		name_lbl.text = crystal.get("name", "?")
		name_lbl.add_theme_color_override(
			"font_color", CrystalData.tier_color(crystal.get("tier", "BASIC"))
		)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_lbl)

		var value_lbl := Label.new()
		value_lbl.text = "~%d ✦" % GameState._sell_value(crystal)
		row.add_child(value_lbl)

		var sell_btn := Button.new()
		sell_btn.text = "SELL"
		sell_btn.pressed.connect(_on_sell_pressed.bind(crystal["id"]))
		row.add_child(sell_btn)

		crystal_list.add_child(row)

func _on_sell_pressed(crystal_id: String) -> void:
	GameState.sell_collected_crystal(crystal_id)
