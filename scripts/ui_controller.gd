## UIController — attached to the root Control node of main.tscn
## Handles all navigation, header updates, and draggable crystals on the table.
extends Control

# ── Node references ────────────────────────────────────────────────────────────
@onready var coins_label:    Label  = $HeaderBar/CoinBadge/CoinRow/CoinsLabel
@onready var username_label: Label  = $HeaderBar/UsernameLabel
@onready var settings_btn:   Button = $HeaderBar/SettingsButton

@onready var home_screen:       Control = $ScreenContainer/HomeScreen
@onready var shop_screen:       Control = $ScreenContainer/ShopScreen
@onready var grow_screen:       Control = $ScreenContainer/GrowScreen
@onready var collection_screen: Control = $ScreenContainer/CollectionScreen

@onready var shop_btn:      Button = $BottomNav/ShopBtn
@onready var grow_btn:      Button = $BottomNav/GrowBtn
@onready var gems_btn:      Button = $BottomNav/GemsBtn
@onready var add_funds_btn: Button = $HeaderBar/AddFundsBtn

# Created dynamically in _setup_geode() — not in the scene file.
var geode_screen: GeodeScreen = null
var geode_btn:    Button       = null

# Android notification scheduler (null on non-Android builds).
var _notif_scheduler = null

# ── Multi-crystal state ────────────────────────────────────────────────────────
var _crystal_containers: Array    = []
var _dragging_container: Control  = null
var _drag_offset: Vector2         = Vector2.ZERO

const TABLE_TOP_RATIO:    float = 0.62
const TABLE_BOTTOM_RATIO: float = 0.92
const FALLBACK_CRYSTAL := "res://assets/crystals/crystal_amethyst.png"

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	# Hide the static placeholder left in the scene tree.
	$CrystalContainer.visible = false
	_setup_notifications()
	_setup_geode()            # must run before _connect_nav_buttons
	_connect_game_state_signals()
	_connect_nav_buttons()
	_refresh_header()
	_navigate_to("home")

# ── Notification setup ────────────────────────────────────────────────────────

func _setup_notifications() -> void:
	if not OS.has_feature("android"):
		return
	if not ClassDB.class_exists("NotificationScheduler"):
		return
	_notif_scheduler = NotificationScheduler.new()
	_notif_scheduler.add_to_group("notification_scheduler")
	add_child(_notif_scheduler)
	_notif_scheduler.initialization_completed.connect(_on_notif_initialized)
	_notif_scheduler.initialize()

func _on_notif_initialized() -> void:
	_notif_scheduler.request_post_notifications_permission()
	var channel := NotificationChannel.new()
	channel.set_id("geode").set_name("Geode Ready").set_importance(NotificationChannel.Importance.DEFAULT)
	_notif_scheduler.create_notification_channel(channel)

func schedule_geode(delay_secs: int) -> void:
	if _notif_scheduler == null:
		return
	_notif_scheduler.cancel(1001)
	var data := NotificationData.new()
	data.set_id(1001).set_channel_id("geode") \
		.set_title("Your geode is ready!") \
		.set_content("Crack it open for a daily reward 💎") \
		.set_delay(delay_secs)
	_notif_scheduler.schedule(data)

# ── Geode setup ───────────────────────────────────────────────────────────────

func _setup_geode() -> void:
	# Instantiate screen and attach to ScreenContainer.
	geode_screen = GeodeScreen.new()
	$ScreenContainer.add_child(geode_screen)

	# Build nav button and append to BottomNav.
	geode_btn = Button.new()
	geode_btn.text = "Geode"
	geode_btn.custom_minimum_size = Vector2(0, 44)
	var bs := StyleBoxFlat.new()
	bs.bg_color     = Color(0.10, 0.07, 0.24, 1)
	bs.border_color = Color(0.52, 0.38, 0.88, 1)
	bs.border_width_top    = 2; bs.border_width_right  = 2
	bs.border_width_bottom = 2; bs.border_width_left   = 2
	bs.set_corner_radius_all(12)
	geode_btn.add_theme_stylebox_override("normal", bs)
	geode_btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	$BottomNav.add_child(geode_btn)

# ── Signal wiring ──────────────────────────────────────────────────────────────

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
	geode_btn.pressed.connect(func(): _navigate_to("geode"))
	settings_btn.pressed.connect(_on_settings_pressed)
	add_funds_btn.pressed.connect(func(): GameState.earn_coins(1000))
	(shop_screen as ShopScreen).close_requested.connect(func(): _navigate_to("home"))
	(grow_screen as GrowScreen).close_requested.connect(func(): _navigate_to("home"))
	(collection_screen as CollectionScreen).close_requested.connect(func(): _navigate_to("home"))
	geode_screen.close_requested.connect(func(): _navigate_to("home"))

# ── Navigation ─────────────────────────────────────────────────────────────────

func _navigate_to(screen: String) -> void:
	home_screen.visible       = screen == "home"
	shop_screen.visible       = screen == "shop"
	grow_screen.visible       = screen == "grow"
	collection_screen.visible = screen == "collection"
	geode_screen.visible      = screen == "geode"

	if screen == "home":
		_refresh_crystal_on_table()
	else:
		_set_crystals_visible(false)

	match screen:
		"shop":       shop_screen.refresh()
		"grow":       grow_screen.refresh()
		"collection": collection_screen.refresh()
		"geode":      geode_screen.refresh()

# ── Header ─────────────────────────────────────────────────────────────────────

func _refresh_header() -> void:
	coins_label.text    = str(GameState.coins)
	var name := GameState.username
	username_label.text = name if name != "" else "Traveller"

# ── Crystals on table ──────────────────────────────────────────────────────────

func _set_crystals_visible(show: bool) -> void:
	for c in _crystal_containers:
		(c as Control).visible = show

func _refresh_crystal_on_table() -> void:
	# Destroy old containers and rebuild from current active_kits.
	for c in _crystal_containers:
		(c as Control).queue_free()
	_crystal_containers.clear()
	_dragging_container = null

	if GameState.active_kits.is_empty():
		return

	var kits: Array  = GameState.active_kits
	var count: int   = kits.size()
	var vp: Vector2  = get_viewport_rect().size

	for i in range(count):
		var kit: Dictionary = kits[i]
		var container := _make_crystal_container(kit, i, count, vp)
		add_child(container)
		_crystal_containers.append(container)

func _make_crystal_container(kit: Dictionary, index: int, total: int, vp: Vector2) -> Control:
	var container := Control.new()
	container.mouse_filter = Control.MOUSE_FILTER_STOP

	var size_px: int = kit.get("crystal_size", 90)
	container.size = Vector2(size_px, size_px)

	# Spread crystals evenly across the table width.
	var x_step: float      = vp.x / (total + 1.0)
	var cx: float          = x_step * (index + 1.0) - size_px * 0.5
	var table_top: float   = vp.y * TABLE_TOP_RATIO
	var table_h: float     = vp.y * (TABLE_BOTTOM_RATIO - TABLE_TOP_RATIO)
	var cy: float          = table_top + table_h * 0.35
	container.position     = Vector2(cx, cy)

	# Crystal image.
	var tex := TextureRect.new()
	tex.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	tex.expand_mode   = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	tex.stretch_mode  = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var template_id: String = "amethyst"
	if kit["is_grown"]:
		var grown: Dictionary = kit.get("grown_crystal", {})
		if not grown.is_empty():
			template_id = str(grown.get("template_id", "amethyst"))
	tex.texture = _load_texture_safe("res://assets/crystals/crystal_%s.png" % template_id)
	container.add_child(tex)

	# Label below the crystal.
	var lbl := Label.new()
	lbl.mouse_filter              = Control.MOUSE_FILTER_IGNORE
	lbl.position                  = Vector2(0.0, size_px + 2.0)
	lbl.size                      = Vector2(size_px, 20.0)
	lbl.horizontal_alignment      = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.9))
	if kit["is_grown"]:
		lbl.text = "✦ Ready!"
	else:
		lbl.text = CrystalData.tier_display_name(kit["tier"])
	container.add_child(lbl)

	container.gui_input.connect(_on_crystal_gui_input.bind(container))
	return container

func _load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	return load(FALLBACK_CRYSTAL)

# ── Crystal drag ───────────────────────────────────────────────────────────────

func _on_crystal_gui_input(event: InputEvent, container: Control) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_dragging_container = container
			_drag_offset = container.position - event.position
		else:
			_dragging_container = null
	elif event is InputEventScreenDrag and _dragging_container == container:
		container.position = _clamp_to_table(event.position + _drag_offset, container.size)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging_container = container
			_drag_offset = container.position - event.global_position
		else:
			_dragging_container = null

func _input(event: InputEvent) -> void:
	if _dragging_container == null:
		return
	if event is InputEventMouseMotion:
		_dragging_container.position = _clamp_to_table(event.position + _drag_offset, _dragging_container.size)
	elif event is InputEventMouseButton and not event.pressed:
		_dragging_container = null

func _clamp_to_table(pos: Vector2, size: Vector2) -> Vector2:
	var vp        := get_viewport_rect().size
	var half_w    := size.x / 2.0
	var half_h    := size.y / 2.0
	var table_top := vp.y * TABLE_TOP_RATIO
	var table_bot := vp.y * TABLE_BOTTOM_RATIO
	return Vector2(
		clampf(pos.x, half_w,             vp.x - half_w),
		clampf(pos.y, table_top + half_h, table_bot - half_h)
	)

# ── GameState signal handlers ──────────────────────────────────────────────────

func _on_coins_changed(new_amount: int) -> void:
	coins_label.text = str(new_amount)

func _on_kit_changed(_kit: Dictionary) -> void:
	if home_screen.visible:
		_refresh_crystal_on_table()

func _on_kit_removed(_kit_id: String) -> void:
	if home_screen.visible:
		_refresh_crystal_on_table()

func _on_profile_loaded() -> void:
	_refresh_header()
	if home_screen.visible:
		_refresh_crystal_on_table()

func _on_settings_pressed() -> void:
	print("Settings / sign-out pressed")
