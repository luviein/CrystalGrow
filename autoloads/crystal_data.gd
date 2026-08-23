## CrystalData — Autoload singleton
## All static game data: tier definitions and crystal pools.
## Attach as Autoload named "CrystalData" in Project Settings.
extends Node

const TIERS: Dictionary = {
	"BASIC": {
		"display_name": "Basic",
		"color": Color("#9E9E9E"),
		"kit_price": 100,
		"waterings_required": 3,
		"sell_multiplier": 1.0,
	},
	"UNCOMMON": {
		"display_name": "Uncommon",
		"color": Color("#4CAF50"),
		"kit_price": 300,
		"waterings_required": 5,
		"sell_multiplier": 1.2,
	},
	"RARE": {
		"display_name": "Rare",
		"color": Color("#2196F3"),
		"kit_price": 800,
		"waterings_required": 8,
		"sell_multiplier": 1.5,
	},
	"EPIC": {
		"display_name": "Epic",
		"color": Color("#9C27B0"),
		"kit_price": 2500,
		"waterings_required": 12,
		"sell_multiplier": 2.0,
	},
	"LEGENDARY": {
		"display_name": "Legendary",
		"color": Color("#FF9800"),
		"kit_price": 10000,
		"waterings_required": 20,
		"sell_multiplier": 3.0,
	},
}

## Each pool matches CrystalTierEngine.crystalPools from the Android project.
const CRYSTAL_POOLS: Dictionary = {
	"BASIC": [
		{"template_id": "clear_quartz",  "name": "Clear Quartz",  "description": "A classic crystal of clarity and amplification.",                        "base_value": 50},
		{"template_id": "amethyst",      "name": "Amethyst",      "description": "A purple stone of calm, intuition, and peace.",                          "base_value": 75},
		{"template_id": "pyrite",        "name": "Pyrite",         "description": "Fool's gold — but its shimmering cubes are still dazzling.",             "base_value": 60},
	],
	"UNCOMMON": [
		{"template_id": "fluorite",      "name": "Fluorite",       "description": "A multi-hued crystal famed for mental clarity.",                         "base_value": 150},
		{"template_id": "labradorite",   "name": "Labradorite",    "description": "Shimmers with an otherworldly blue flash called labradorescence.",       "base_value": 180},
		{"template_id": "celestite",     "name": "Celestite",      "description": "Pale blue clusters that evoke the open sky.",                             "base_value": 160},
		{"template_id": "tigers_eye",    "name": "Tiger's Eye",    "description": "A golden chatoyant stone of courage and confidence.",                     "base_value": 170},
	],
	"RARE": [
		{"template_id": "bismuth",       "name": "Bismuth",        "description": "A hopper crystal with vivid rainbow oxide coatings.",                    "base_value": 400},
		{"template_id": "malachite",     "name": "Malachite",      "description": "Rich swirling green bands of copper carbonate.",                         "base_value": 450},
		{"template_id": "obsidian",      "name": "Obsidian",       "description": "Volcanic glass forged in fire — naturally razor sharp.",                 "base_value": 380},
	],
	"EPIC": [
		{"template_id": "autunite",      "name": "Autunite",       "description": "A uranium phosphate that fluoresces brilliantly under UV light.",         "base_value": 1200},
		{"template_id": "black_opal",    "name": "Black Opal",     "description": "Plays a full spectrum of colour against a deep dark body.",              "base_value": 1500},
		{"template_id": "cavansite",     "name": "Cavansite",      "description": "Stunning peacock-blue rosettes on a white zeolite matrix.",              "base_value": 1300},
	],
	"LEGENDARY": [
		{"template_id": "painite",       "name": "Painite",        "description": "Once the rarest mineral on Earth — a bixbyite-like hexagonal wonder.",   "base_value": 5000},
		{"template_id": "taaffeite",     "name": "Taaffeite",      "description": "So rare it was first identified already faceted as a gemstone.",          "base_value": 6000},
	],
}

## Equivalent of CrystalTierEngine.rollCrystal(tier).
func roll_crystal(tier_key: String) -> Dictionary:
	var pool: Array = CRYSTAL_POOLS.get(tier_key, CRYSTAL_POOLS["BASIC"])
	var template: Dictionary = pool[randi() % pool.size()].duplicate()
	return {
		"id":          "%d_%d" % [Time.get_unix_time_from_system(), randi()],
		"template_id": template["template_id"],
		"name":        template["name"],
		"tier":        tier_key,
		"description": template["description"],
		"base_value":  template["base_value"],
		"grown_at":    Time.get_unix_time_from_system(),
	}

func tier_display_name(tier_key: String) -> String:
	var tier: Dictionary = TIERS.get(tier_key, {})
	return tier.get("display_name", tier_key)

func tier_color(tier_key: String) -> Color:
	var tier: Dictionary = TIERS.get(tier_key, {})
	return tier.get("color", Color.WHITE)

func tier_keys() -> Array:
	return TIERS.keys()
