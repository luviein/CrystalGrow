## GeodeScreen — Daily geode crack mechanic.
## Instantiated dynamically by UIController; builds its entire UI in _ready().
class_name GeodeScreen
extends Control

signal close_requested

# ── Rarity / loot display config ──────────────────────────────────────────────
const RARITY_COLORS: Dictionary = {
	"COMMON":    Color(0.62, 0.62, 0.62),
	"UNCOMMON":  Color(0.298, 0.686, 0.314),
	"RARE":      Color(0.129, 0.588, 0.953),
	"LEGENDARY": Color(1.0, 0.596, 0.0),
}

const LOOT_ICONS: Dictionary = {
	"coins": "💰",
	"kit":   "🌱",
}

# ── Dynamic UI refs (assigned in _build_ui) ───────────────────────────────────
var _geode_lbl:         Label        = null
var _crack_rect:        TextureRect  = null
var _status_lbl:        Label        = null
var _reward_panel:      ColorRect    = null
var _reward_icon:       Label        = null
var _reward_rarity:     Label        = null
var _reward_name:       Label        = null
var _reward_card_style: StyleBoxFlat = null

# ── Internal timers ───────────────────────────────────────────────────────────
var _countdown_tick: float = 0.0
var _shake_tick:     float = 0.0
var _tap_count:      int   = 0

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	# Full-rect within ScreenContainer
	anchor_right  = 1.0
	anchor_bottom = 1.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical   = Control.GROW_DIRECTION_BOTH
	_build_ui()
	_update_state()

func _process(delta: float) -> void:
	if not visible:
		return
	# Refresh countdown text once per second.
	_countdown_tick += delta
	if _countdown_tick >= 1.0:
		_countdown_tick = 0.0
		_update_state()
	# Idle wiggle every ~4 s when geode is available.
	if GameState.is_geode_available() and _geode_lbl != null:
		_shake_tick += delta
		if _shake_tick < 0.28:
			_geode_lbl.position.x = sin(_shake_tick * 75.0) * 10.0
		else:
			_geode_lbl.position.x = 0.0
			if _shake_tick >= 4.0:
				_shake_tick = 0.0

func refresh() -> void:
	_shake_tick     = 0.0
	_countdown_tick = 0.0
	_update_state()

# ── UI construction ───────────────────────────────────────────────────────────

func _build_ui() -> void:
	_build_background()
	_build_title_bar()
	_build_content()
	_build_crack_overlay()
	_build_reward_overlay()

func _build_background() -> void:
	var bg := ColorRect.new()
	bg.anchor_right  = 1.0
	bg.anchor_bottom = 1.0
	bg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bg.grow_vertical   = Control.GROW_DIRECTION_BOTH
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.06, 0.03, 0.14, 0.92)
	add_child(bg)

func _build_title_bar() -> void:
	var bar := HBoxContainer.new()
	bar.anchor_right   = 1.0
	bar.offset_left    = 16.0
	bar.offset_right   = -132.0
	bar.offset_bottom  = 76.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.add_theme_constant_override("separation", 12)
	add_child(bar)

	var lbl := Label.new()
	lbl.layout_mode = 2
	lbl.text = "Daily Geode"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 52)
	lbl.add_theme_color_override("font_color", Color(0.929, 0.914, 0.996, 1))
	bar.add_child(lbl)

	var close_btn := Button.new()
	close_btn.layout_mode = 2
	close_btn.text = "×"
	close_btn.flat = true
	close_btn.add_theme_font_size_override("font_size", 32)
	close_btn.add_theme_color_override("font_color", Color(0.929, 0.914, 0.996, 1))
	close_btn.pressed.connect(func(): close_requested.emit())
	bar.add_child(close_btn)

func _build_content() -> void:
	var vbox := VBoxContainer.new()
	vbox.anchor_right  = 1.0
	vbox.anchor_bottom = 1.0
	vbox.offset_top    = 84.0
	vbox.offset_right  = -132.0
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical   = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	add_child(vbox)

	# Geode emoji — tappable focal point
	_geode_lbl = Label.new()
	_geode_lbl.layout_mode = 2
	_geode_lbl.text = "🪨"
	_geode_lbl.add_theme_font_size_override("font_size", 108)
	_geode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_geode_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_geode_lbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_geode_lbl.gui_input.connect(_on_geode_input)
	vbox.add_child(_geode_lbl)

	# Status / countdown text
	_status_lbl = Label.new()
	_status_lbl.layout_mode = 2
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 20)
	vbox.add_child(_status_lbl)

func _build_crack_overlay() -> void:
	# Absolutely positioned over the geode; sized/placed at tap time via get_global_rect().
	_crack_rect = TextureRect.new()
	_crack_rect.texture     = load("res://assets/crack_overlay.png")
	_crack_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crack_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crack_rect.modulate    = Color(0, 0, 0, 0.82)
	_crack_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crack_rect.visible = false
	add_child(_crack_rect)

func _build_reward_overlay() -> void:
	# Full-screen dark panel that slides in over everything after a crack.
	_reward_panel = ColorRect.new()
	_reward_panel.anchor_right  = 1.0
	_reward_panel.anchor_bottom = 1.0
	_reward_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_reward_panel.grow_vertical   = Control.GROW_DIRECTION_BOTH
	_reward_panel.color   = Color(0.04, 0.02, 0.12, 0.97)
	_reward_panel.visible = false
	add_child(_reward_panel)

	var vbox := VBoxContainer.new()
	vbox.anchor_right  = 1.0
	vbox.anchor_bottom = 1.0
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical   = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	_reward_panel.add_child(vbox)

	var header := Label.new()
	header.layout_mode = 2
	header.text = "✨ Geode Cracked! ✨"
	header.add_theme_font_size_override("font_size", 28)
	header.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(header)

	# Loot card
	var card := PanelContainer.new()
	card.layout_mode = 2
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reward_card_style = StyleBoxFlat.new()
	_reward_card_style.bg_color = Color(0.10, 0.06, 0.22, 1)
	_reward_card_style.set_corner_radius_all(16)
	_reward_card_style.border_width_top    = 2
	_reward_card_style.border_width_right  = 2
	_reward_card_style.border_width_bottom = 2
	_reward_card_style.border_width_left   = 2
	_reward_card_style.border_color        = Color(0.55, 0.55, 0.55, 0.5)
	_reward_card_style.content_margin_left   = 48
	_reward_card_style.content_margin_right  = 48
	_reward_card_style.content_margin_top    = 28
	_reward_card_style.content_margin_bottom = 28
	card.add_theme_stylebox_override("panel", _reward_card_style)
	vbox.add_child(card)

	var card_vbox := VBoxContainer.new()
	card_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card_vbox.add_theme_constant_override("separation", 10)
	card.add_child(card_vbox)

	_reward_rarity = Label.new()
	_reward_rarity.layout_mode = 2
	_reward_rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_rarity.add_theme_font_size_override("font_size", 16)
	card_vbox.add_child(_reward_rarity)

	_reward_icon = Label.new()
	_reward_icon.layout_mode = 2
	_reward_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_icon.add_theme_font_size_override("font_size", 72)
	card_vbox.add_child(_reward_icon)

	_reward_name = Label.new()
	_reward_name.layout_mode = 2
	_reward_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_name.add_theme_font_size_override("font_size", 22)
	_reward_name.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	card_vbox.add_child(_reward_name)

	var claim_btn := Button.new()
	claim_btn.layout_mode = 2
	claim_btn.text = "Claim! ✓"
	claim_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var cbs := StyleBoxFlat.new()
	cbs.bg_color = Color(0.486, 0.227, 0.929, 1)
	cbs.set_corner_radius_all(10)
	cbs.content_margin_top    = 10; cbs.content_margin_bottom = 10
	cbs.content_margin_left   = 40; cbs.content_margin_right  = 40
	claim_btn.add_theme_stylebox_override("normal", cbs)
	claim_btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	claim_btn.add_theme_font_size_override("font_size", 18)
	claim_btn.pressed.connect(_on_claim_pressed)
	vbox.add_child(claim_btn)

# ── State display ─────────────────────────────────────────────────────────────

func _update_state() -> void:
	if _geode_lbl == null:
		return
	if GameState.is_geode_available():
		_status_lbl.text = "Tap the geode to crack it!"
		_status_lbl.add_theme_color_override("font_color", Color(0.55, 0.929, 0.55, 1))
		_geode_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		_geode_lbl.modulate     = Color(1, 1, 1, 1)
	else:
		var secs: float = GameState.geode_seconds_remaining()
		_status_lbl.text = "Next in:  %s" % _format_secs(secs)
		_status_lbl.add_theme_color_override("font_color", Color(0.867, 0.839, 0.996, 0.55))
		_geode_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_geode_lbl.modulate     = Color(0.45, 0.45, 0.45, 0.7)
		_tap_count = 0
		if _crack_rect != null:
			_crack_rect.visible = false
		_geode_lbl.position.x = 0.0
		_shake_tick = 0.0

func _format_secs(total: float) -> String:
	var h: int = int(total) / 3600
	var m: int = (int(total) % 3600) / 60
	var s: int = int(total) % 60
	return "%02d:%02d:%02d" % [h, m, s]

# ── Actions ───────────────────────────────────────────────────────────────────

func _on_geode_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		tapped = true
	elif event is InputEventScreenTouch and event.pressed:
		tapped = true
	if tapped:
		_on_geode_tapped()

func _on_geode_tapped() -> void:
	if not GameState.is_geode_available():
		return
	_tap_count += 1
	if _tap_count == 1:
		# First tap: gentle vibrate shake + crack mark overlay.
		_status_lbl.text = "One more tap to crack it open!"
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3, 1))
		# Position crack overlay exactly over the geode.
		var r         := _geode_lbl.get_global_rect()
		var local_pos := r.position - get_global_rect().position
		var crack_size := r.size * 0.5           # half the geode emoji size
		_crack_rect.size     = crack_size
		_crack_rect.position = local_pos + (r.size - crack_size) * 0.5  # centered
		_crack_rect.visible  = true
		# Vibrate: small left-right position oscillation.
		var tween := create_tween()
		tween.tween_property(_geode_lbl, "position:x", -7.0, 0.05)
		tween.tween_property(_geode_lbl, "position:x",  7.0, 0.05)
		tween.tween_property(_geode_lbl, "position:x", -5.0, 0.04)
		tween.tween_property(_geode_lbl, "position:x",  5.0, 0.04)
		tween.tween_property(_geode_lbl, "position:x",  0.0, 0.04)
	elif _tap_count >= 2:
		# Second tap: shatter animation then reveal reward.
		_tap_count = 0
		_crack_rect.visible = false
		_geode_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_geode_lbl.modulate = Color(1, 1, 1, 1)
		var tween := create_tween().set_trans(Tween.TRANS_BACK)
		tween.tween_property(_geode_lbl, "scale", Vector2(1.4, 1.4), 0.12)
		tween.tween_property(_geode_lbl, "scale", Vector2(0.0, 0.0), 0.18)
		tween.tween_callback(_crack_and_reveal)

func _crack_and_reveal() -> void:
	var loot: Dictionary = GameState.crack_geode()
	if not loot.is_empty():
		_show_reward(loot)

func _show_reward(loot: Dictionary) -> void:
	var rarity:    String = str(loot.get("rarity",    "COMMON"))
	var loot_type: String = str(loot.get("type",      "coins"))
	var label:     String = str(loot.get("label",     "Reward"))

	_reward_icon.text   = str(LOOT_ICONS.get(loot_type, "💰"))
	_reward_name.text   = label
	_reward_rarity.text = rarity.capitalize()

	var rarity_color: Color = RARITY_COLORS.get(rarity, Color(0.62, 0.62, 0.62))
	_reward_rarity.add_theme_color_override("font_color", rarity_color)
	_reward_card_style.border_color = rarity_color

	_reward_panel.visible  = true
	_reward_panel.modulate = Color(1, 1, 1, 0)
	var tween := create_tween()
	tween.tween_property(_reward_panel, "modulate", Color(1, 1, 1, 1), 0.35)

func _on_claim_pressed() -> void:
	_reward_panel.visible   = false
	_crack_rect.visible     = false
	_geode_lbl.scale        = Vector2(1, 1)
	_geode_lbl.position     = Vector2.ZERO
	_geode_lbl.modulate     = Color(1, 1, 1, 1)
	_tap_count  = 0
	_shake_tick = 0.0
	_update_state()
