## GameState — Autoload singleton
## Replaces: AuthRepository + CrystalRepository + ShopRepository + all ViewModels.
## Manages player currency, active kits, collected crystals, and idle growth.
## Attach as Autoload named "GameState" in Project Settings.
extends Node

# ── Signals (replaces LiveData observers) ─────────────────────────────────────
signal coins_changed(new_amount: int)
signal kit_added(kit: Dictionary)
signal kit_updated(kit: Dictionary)
signal kit_removed(kit_id: String)
signal crystal_collected(crystal: Dictionary)
signal crystal_sold(crystal: Dictionary, coins_earned: int)
signal profile_loaded()
signal geode_cracked(loot: Dictionary)

# ── Idle growth config ────────────────────────────────────────────────────────
## Seconds between automatic waterings while the app is closed.
## 3600 = one watering per hour offline.  Lower for testing (e.g. 60).
const AUTO_WATER_INTERVAL_SECS: float = 3600.0
## Set to 60.0 while testing so you don't wait 24 h.
## original: 86400.0
const GEODE_COOLDOWN_SECS: float = 60.0

const SAVE_PATH := "user://save_data.cfg"

# ── Player profile (mirrors UserProfile.kt) ───────────────────────────────────
var username: String = ""
var coins: int = 500
var total_crystals_grown: int = 0
var total_crystals_sold: int = 0
var total_coins_earned: int = 0

## Unix timestamp (float) saved on every write; used to calculate idle time.
var last_online_time: float    = 0.0
var geode_last_cracked: float  = 0.0

# ── Game data ─────────────────────────────────────────────────────────────────
## Each entry mirrors CrystalKit.toMap():
##   id, tier, waterings_done, waterings_required, is_grown,
##   grown_crystal (dict or {}), purchased_at
var active_kits: Array = []

## Each entry mirrors Crystal.toMap():
##   id, template_id, name, tier, description, base_value, grown_at
var collection: Array = []

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	load_game()
	_apply_idle_growth()
	profile_loaded.emit()

## Save on quit or when the app is suspended (mobile background).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()

# ── Currency ──────────────────────────────────────────────────────────────────

## Returns false if the player can't afford it (equivalent to the Firestore
## balance check in ShopRepository.purchaseKit).
func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	save_game()
	return true

## Used after selling a crystal; also bumps lifetime earnings counter.
func earn_coins(amount: int) -> void:
	coins += amount
	total_coins_earned += amount
	coins_changed.emit(coins)
	save_game()

# ── Kits ──────────────────────────────────────────────────────────────────────

## Buy a kit for `tier_key`.  Returns the new kit dict or {} on failure.
## Mirrors ShopRepository.purchaseKit.
func purchase_kit(tier_key: String) -> Dictionary:
	var tier_data: Dictionary = CrystalData.TIERS.get(tier_key, {})
	if tier_data.is_empty():
		return {}
	if not spend_coins(tier_data["kit_price"]):
		return {}

	var kit := {
		"id":                 _make_id(),
		"tier":               tier_key,
		"waterings_done":     0,
		"waterings_required": tier_data["waterings_required"],
		"is_grown":           false,
		"grown_crystal":      {},
		"purchased_at":       Time.get_unix_time_from_system(),
		"crystal_size":       _roll_crystal_size(tier_key),
	}
	active_kits.append(kit)
	kit_added.emit(kit)
	save_game()
	return kit

## Apply one manual watering.  Rolls the crystal when fully watered.
## Mirrors CrystalRepository.waterKit.
func water_kit(kit_id: String) -> Dictionary:
	var idx := _kit_index(kit_id)
	if idx < 0:
		return {}
	var kit: Dictionary = active_kits[idx]
	if kit["is_grown"]:
		return kit

	kit["waterings_done"] += 1
	if kit["waterings_done"] >= kit["waterings_required"]:
		kit["grown_crystal"] = CrystalData.roll_crystal(kit["tier"])
		kit["is_grown"] = true
		total_crystals_grown += 1

	active_kits[idx] = kit
	kit_updated.emit(kit)
	save_game()
	return kit

## Move the grown crystal to the collection and delete the kit.
## Mirrors CrystalRepository.collectCrystal.
func collect_crystal(kit_id: String) -> Dictionary:
	var idx := _kit_index(kit_id)
	if idx < 0:
		return {}
	var kit: Dictionary = active_kits[idx]
	var crystal: Dictionary = kit.get("grown_crystal", {})
	if crystal.is_empty():
		return {}

	collection.append(crystal)
	active_kits.remove_at(idx)
	kit_removed.emit(kit_id)
	crystal_collected.emit(crystal)
	save_game()
	return crystal

## Sell a kit's grown crystal directly (skip collection).
## Mirrors CrystalRepository.sellCrystal.
func sell_kit_crystal(kit_id: String) -> int:
	var idx := _kit_index(kit_id)
	if idx < 0:
		return 0
	var kit: Dictionary = active_kits[idx]
	var crystal: Dictionary = kit.get("grown_crystal", {})
	if crystal.is_empty():
		return 0

	var price := _sell_value(crystal)
	active_kits.remove_at(idx)
	total_crystals_sold += 1
	earn_coins(price)
	kit_removed.emit(kit_id)
	crystal_sold.emit(crystal, price)
	return price

## Sell a crystal that is already in the collection.
## Mirrors CrystalRepository.sellCollectedCrystal.
func sell_collected_crystal(crystal_id: String) -> int:
	var idx := _collection_index(crystal_id)
	if idx < 0:
		return 0
	var crystal: Dictionary = collection[idx]
	var price := _sell_value(crystal)
	collection.remove_at(idx)
	total_crystals_sold += 1
	earn_coins(price)
	crystal_sold.emit(crystal, price)
	return price

# ── Geode (daily crack) ───────────────────────────────────────────────────────

func is_geode_available() -> bool:
	return Time.get_unix_time_from_system() >= geode_last_cracked + GEODE_COOLDOWN_SECS

func geode_seconds_remaining() -> float:
	var next: float = geode_last_cracked + GEODE_COOLDOWN_SECS
	return maxf(0.0, next - Time.get_unix_time_from_system())

## Returns the loot dict on success, or {} if still on cooldown.
func crack_geode() -> Dictionary:
	if not is_geode_available():
		return {}
	geode_last_cracked = Time.get_unix_time_from_system()
	var loot: Dictionary = _roll_geode_loot()
	_apply_geode_loot(loot)
	geode_cracked.emit(loot)
	_schedule_geode_notification()
	save_game()
	return loot

func _schedule_geode_notification() -> void:
	if not OS.has_feature("android"):
		return
	# NotificationScheduler node is added to UIController; signal it via group.
	get_tree().call_group("notification_scheduler", "schedule_geode", int(GEODE_COOLDOWN_SECS))

func _apply_geode_loot(loot: Dictionary) -> void:
	var loot_type: String = loot.get("type", "coins")
	match loot_type:
		"coins": earn_coins(int(loot.get("coins", 0)))
		"kit":   give_free_kit(str(loot.get("tier", "BASIC")))

## Grants a kit without charging coins — used by geode and future gift mechanics.
func give_free_kit(tier_key: String) -> void:
	var tier_data: Dictionary = CrystalData.TIERS.get(tier_key, {})
	if tier_data.is_empty():
		return
	var kit: Dictionary = {
		"id":                 _make_id(),
		"tier":               tier_key,
		"waterings_done":     0,
		"waterings_required": int(tier_data["waterings_required"]),
		"is_grown":           false,
		"grown_crystal":      {},
		"purchased_at":       Time.get_unix_time_from_system(),
		"crystal_size":       _roll_crystal_size(tier_key),
	}
	active_kits.append(kit)
	kit_added.emit(kit)

func _roll_geode_loot() -> Dictionary:
	var table: Array = [
		{"weight": 35, "type": "coins", "coins": 50,  "label": "50 Coins",             "rarity": "COMMON"},
		{"weight": 25, "type": "coins", "coins": 100, "label": "100 Coins",            "rarity": "COMMON"},
		{"weight": 20, "type": "coins", "coins": 250, "label": "250 Coins",            "rarity": "UNCOMMON"},
		{"weight": 12, "type": "kit",   "tier": "BASIC",    "label": "Free Basic Kit",    "rarity": "UNCOMMON"},
		{"weight":  6, "type": "kit",   "tier": "UNCOMMON", "label": "Free Uncommon Kit", "rarity": "RARE"},
		{"weight":  2, "type": "kit",   "tier": "RARE",     "label": "Free Rare Kit",     "rarity": "LEGENDARY"},
	]
	var total: int = 0
	for entry in table:
		total += int(entry["weight"])
	var roll: int = randi() % total
	for entry in table:
		roll -= int(entry["weight"])
		if roll < 0:
			return entry
	return table[table.size() - 1]

# ── Idle growth ───────────────────────────────────────────────────────────────
## Called once on startup.  Counts seconds offline and applies auto-waterings.
## This is the idle mechanic that didn't exist in the Android version.
func _apply_idle_growth() -> void:
	if last_online_time <= 0.0:
		# First ever launch — just record the time, nothing to apply.
		last_online_time = Time.get_unix_time_from_system()
		return

	var now := Time.get_unix_time_from_system()
	var elapsed_secs := now - last_online_time
	var auto_waterings := int(elapsed_secs / AUTO_WATER_INTERVAL_SECS)
	if auto_waterings <= 0:
		return

	for i in active_kits.size():
		var kit: Dictionary = active_kits[i]
		if kit["is_grown"]:
			continue
		var remaining: int = kit["waterings_required"] - kit["waterings_done"]
		var to_apply: int = mini(auto_waterings, remaining)
		kit["waterings_done"] += to_apply
		if kit["waterings_done"] >= kit["waterings_required"]:
			kit["grown_crystal"] = CrystalData.roll_crystal(kit["tier"])
			kit["is_grown"] = true
			total_crystals_grown += 1
		active_kits[i] = kit
	# No signals emitted here — UI reads fresh state after profile_loaded fires.

# ── Persistence ───────────────────────────────────────────────────────────────

func save_game() -> void:
	last_online_time = Time.get_unix_time_from_system()
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "username",             username)
	cfg.set_value("profile", "coins",                coins)
	cfg.set_value("profile", "total_crystals_grown", total_crystals_grown)
	cfg.set_value("profile", "total_crystals_sold",  total_crystals_sold)
	cfg.set_value("profile", "total_coins_earned",   total_coins_earned)
	cfg.set_value("profile", "last_online_time",     last_online_time)
	cfg.set_value("geode",   "last_cracked",         geode_last_cracked)
	cfg.set_value("kits",       "data", active_kits)
	cfg.set_value("collection", "data", collection)
	cfg.save(SAVE_PATH)

func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return  # Fresh install — use default values declared above.
	username             = cfg.get_value("profile", "username",             "")
	coins                = cfg.get_value("profile", "coins",                500)
	total_crystals_grown = cfg.get_value("profile", "total_crystals_grown", 0)
	total_crystals_sold  = cfg.get_value("profile", "total_crystals_sold",  0)
	total_coins_earned   = cfg.get_value("profile", "total_coins_earned",   0)
	last_online_time     = cfg.get_value("profile", "last_online_time",     0.0)
	geode_last_cracked   = cfg.get_value("geode",   "last_cracked",         0.0)
	active_kits          = cfg.get_value("kits",       "data", [])
	collection           = cfg.get_value("collection", "data", [])

## Wipe all save data (useful for a "reset" button or testing).
func reset_save() -> void:
	var cfg := ConfigFile.new()
	cfg.save(SAVE_PATH)   # overwrite with empty file
	get_tree().reload_current_scene()

# ── Helpers ───────────────────────────────────────────────────────────────────

## Mirrors Crystal.sellValue(): baseValue * tier.sellMultiplier * rand(0.85..1.15)
func _sell_value(crystal: Dictionary) -> int:
	var base: int            = crystal.get("base_value", 0)
	var tier_key: String     = crystal.get("tier", "BASIC")
	var tier_info: Dictionary = CrystalData.TIERS.get(tier_key, {})
	var mult: float          = tier_info.get("sell_multiplier", 1.0)
	var rand_factor: float   = 0.85 + randf() * 0.30
	return int(base * mult * rand_factor)

func _kit_index(kit_id: String) -> int:
	for i in active_kits.size():
		if active_kits[i]["id"] == kit_id:
			return i
	return -1

func _collection_index(crystal_id: String) -> int:
	for i in collection.size():
		if collection[i]["id"] == crystal_id:
			return i
	return -1

func _make_id() -> String:
	return "%d_%d" % [Time.get_unix_time_from_system(), randi()]

## Returns a pixel size for the crystal on the table, larger for rarer tiers.
func _roll_crystal_size(tier_key: String) -> int:
	var ranges := {
		"BASIC":     [65,  90],
		"UNCOMMON":  [80, 105],
		"RARE":      [95, 125],
		"EPIC":      [115, 150],
		"LEGENDARY": [140, 180],
	}
	var r: Array = ranges.get(tier_key, [70, 95])
	return randi_range(int(r[0]), int(r[1]))
