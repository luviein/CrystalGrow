## UIController — attached to the root Control node of main.tscn
## Handles all navigation, header updates, and the draggable crystal on the table.
## Replaces: HomeFragment + nav graph + BottomNavigationView logic.
extends Control

# ── Node references — paths must match your scene tree exactly ─────────────────
@onready var coins_label:    Label       = $HeaderBar/CoinBadge/CoinRow/CoinsLabel
@onready var username_label: Label       = $HeaderBar/UsernameLabel
@onready var settings_btn:   Button      = $HeaderBar/SettingsButton

@onready var home_screen:       Control = $ScreenContainer/HomeScreen
@onready var shop_screen:       Control = $ScreenContainer/ShopScreen
@onready var grow_screen:       Control = $ScreenContainer/GrowScreen
@onready var collection_screen: Control = $ScreenContainer/CollectionScreen

@onready var crystal_container: Control    = $CrystalContainer
@onready var crystal_texture:   TextureRect = $CrystalContainer/CrystalTexture
@onready var growing_label:     Label       = $CrystalContainer/GrowingLabel

@onready var shop_btn:  Button = $BottomNav/ShopBtn
@onready var grow_btn:  Button = $BottomNav/GrowBtn
@onready var gems_btn:  Button = $BottomNav/GemsBtn

# ── Crystal drag state ────────────────────────────────────────────────────────
var _drag_active: bool    = false
var _drag_offset: Vector2 = Vector2.ZERO

## Fraction of scene height where the table surface begins and ends.
## Tune these after you see the background in-engine.
const TABLE_TOP_RATIO:    float = 0.62
const TABLE_BOTTOM_RATIO: float = 0.92

# ── Placeholder texture path used when a crystal has no dedicated art yet ──────
const FALLBACK_CRYSTAL := "res://assets/crystals/crystal_amethyst.png"

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	_connect_game_state_signals()
	_connect_nav_buttons()
	_refresh_header()
	_refresh_crystal_on_table()
	_navigate_to("home")

# ── Signal wiring ─────────────────────────────────────────────────────────────

func _connect_game_state_signals() -> void:
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.kit_added.connect(_on_kit_changed)
	GameState.kit_updated.connect(_on_kit_changed)
	GameState.kit_removed.connect(_on_kit_removed)
	GameState.profile_loaded.connect(_on_profile_loaded)

func _connect_nav_buttons() -> void:
	shop_btn.pressed.connect(func(): _navigate_to("shop"))
	grow_btn.pressed.connect(func(): _navigate_to("grow"))
	gems_btn.pressed.connect(func(): _navigate_to("collection"))
	settings_btn.pressed.connect(_on_settings_pressed)
	crystal_container.gui_input.connect(_on_crystal_gui_input)

# ── Navigation ────────────────────────────────────────────────────────────────

func _navigate_to(screen: String) -> void:
	home_screen.visible       = screen == "home"
	shop_screen.visible       = screen == "shop"
	grow_screen.visible       = screen == "grow"
	collection_screen.visible = screen == "collection"

	# Crystal is only shown on the home screen.
	crystal_container.visible = (screen == "home") and (not GameState.active_kits.is_empty())

	# Tell each screen to refresh its own content when it becomes visible.
	match screen:
		"shop":       shop_screen.refresh()
		"grow":       grow_screen.refresh()
		"collection": collection_screen.refresh()

# ── Header ────────────────────────────────────────────────────────────────────

func _refresh_header() -> void:
	coins_label.text    = str(GameState.coins)
	var name := GameState.username
	username_label.text = name if name != "" else "Traveller"

# ── Crystal on table ──────────────────────────────────────────────────────────

func _refresh_crystal_on_table() -> void:
	if GameState.active_kits.is_empty():
		crystal_container.visible = false
		return

	# Show the first active kit.  Extend later to allow multiple kits on the table.
	var kit: Dictionary = GameState.active_kits[0]
	crystal_container.visible = home_screen.visible

	# Apply crystal size (stored per-kit so each roll stays consistent).
	var size_px: int = kit.get("crystal_size", 90)
	crystal_container.size = Vector2(size_px, size_px)
	# Reposition label below the crystal image.
	growing_label.position = Vector2(0.0, size_px + 2.0)
	growing_label.size = Vector2(size_px, 20.0)

	# Snap to table center on first appearance (position starts at 0,0).
	if crystal_container.position == Vector2.ZERO:
		var vp := get_viewport_rect().size
		var cx := vp.x * 0.30 - size_px * 0.5
		var cy := vp.y * TABLE_TOP_RATIO + (vp.y * (TABLE_BOTTOM_RATIO - TABLE_TOP_RATIO)) * 0.35
		crystal_container.position = Vector2(cx, cy)

	# Pick texture: the grown crystal's art, or the amethyst placeholder.
	var template_id := "amethyst"
	if kit["is_grown"] and not kit["grown_crystal"].is_empty():
		template_id = kit["grown_crystal"].get("template_id", "amethyst")

	var tex_path := "res://assets/crystals/crystal_%s.png" % template_id
	crystal_texture.texture = _load_texture_safe(tex_path)

	# Label text mirrors HomeViewModel.kitLabel logic.
	if kit["is_grown"]:
		growing_label.text = "✦ Ready to harvest!"
	else:
		growing_label.text = "Growing: %s" % CrystalData.tier_display_name(kit["tier"])

func _load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return load(FALLBACK_CRYSTAL)

# ── Crystal drag (mirrors HomeFragment touch listener) ────────────────────────
## The crystal_container must have Mouse Filter = "Stop" in the inspector.

func _on_crystal_gui_input(event: InputEvent) -> void:
	# Touch (mobile)
	if event is InputEventScreenTouch:
		if event.pressed:
			_drag_active = true
			_drag_offset = crystal_container.position - event.position
		else:
			_drag_active = false
	elif event is InputEventScreenDrag and _drag_active:
		crystal_container.position = _clamp_to_table(event.position + _drag_offset)

	# Mouse (editor / desktop) — start drag here so _input can track motion
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_active = true
			_drag_offset = crystal_container.position - event.global_position
		else:
			_drag_active = false

func _input(event: InputEvent) -> void:
	if not _drag_active:
		return
	if event is InputEventMouseMotion:
		crystal_container.position = _clamp_to_table(event.position + _drag_offset)
	elif event is InputEventMouseButton and not event.pressed:
		_drag_active = false

func _clamp_to_table(pos: Vector2) -> Vector2:
	var vp         := get_viewport_rect().size
	var half_w     := crystal_container.size.x / 2.0
	var half_h     := crystal_container.size.y / 2.0
	var table_top  := vp.y * TABLE_TOP_RATIO
	var table_bot  := vp.y * TABLE_BOTTOM_RATIO
	return Vector2(
		clampf(pos.x, half_w,      vp.x - half_w),
		clampf(pos.y, table_top + half_h, table_bot - half_h)
	)

# ── GameState signal handlers ─────────────────────────────────────────────────

func _on_coins_changed(new_amount: int) -> void:
	coins_label.text = str(new_amount)

func _on_kit_changed(_kit: Dictionary) -> void:
	_refresh_crystal_on_table()

func _on_kit_removed(_kit_id: String) -> void:
	_refresh_crystal_on_table()

func _on_profile_loaded() -> void:
	_refresh_header()
	_refresh_crystal_on_table()

func _on_settings_pressed() -> void:
	# TODO: Replace with a proper ConfirmationDialog node in the scene.
	print("Settings / sign-out pressed")
