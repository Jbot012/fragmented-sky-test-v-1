class_name ItemDB
extends RefCounted
## Every item the player can carry.
##
## Retain items are the rare, rest-site rewards. Temp items are the one-use oils
## and potions that drop from combat. Textures live under assets/items so the
## catalog and the bag use the same source art.

const RETAIN := &"retain"
const TEMP := &"temp"

const ITEMS := {
	&"pouch_upgrade": {
		"name": "Pouch Upgrade",
		"kind": RETAIN,
		"texture": preload("res://assets/items/retain/Upgrade_Pouch.png"),
		"description": "Permanently expands the pouch to 6 inventory slots.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": false,
		"effect": &"pouch_upgrade",
	},
	&"whetstone": {
		"name": "Whetstone",
		"kind": RETAIN,
		"texture": preload("res://assets/items/retain/Whetstone.png"),
		"description": "Double weapon damage for the rest of this combat. Once per combat.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": false,
		"effect": &"whetstone",
	},
	&"broken_runic_relic": {
		"name": "Broken Runic Relic",
		"kind": RETAIN,
		"texture": preload("res://assets/items/retain/Broken_Runic_Relic.png"),
		"description": "Cracked and unstable. Use it for a random effect.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": true,
		"effect": &"broken_relic",
	},
	&"sharp_runic_relic": {
		"name": "Sharp Runic Relic",
		"kind": RETAIN,
		"texture": preload("res://assets/items/retain/Runic_Relic_1.png"),
		"description": "While carried, weapon damage is increased by 1.",
		"passive": true,
		"stackable": false,
		"discardable": false,
		"sellable": false,
		"effect": &"sharp",
	},
	&"five_corner_runic_relic": {
		"name": "Five Corner Runic Relic",
		"kind": RETAIN,
		"texture": preload("res://assets/items/retain/Runic_Relic_2.png"),
		"description": "While carried, regain 5 energy every 5 attacks.",
		"passive": true,
		"stackable": false,
		"discardable": false,
		"sellable": false,
		"effect": &"five_corner",
	},
	&"cursed_runic_relic": {
		"name": "Cursed Runic Relic",
		"kind": RETAIN,
		"texture": preload("res://assets/items/retain/Cursed_Runic_Relic.png"),
		"description": "Cannot be discarded. Each attack costs a random 0-5 energy.",
		"passive": true,
		"stackable": false,
		"discardable": false,
		"sellable": false,
		"effect": &"cursed",
	},
	&"fiery_oil": {
		"name": "Fiery Oil",
		"kind": TEMP,
		"texture": preload("res://assets/items/temp/Fiery_Oil.png"),
		"description": "Coat the weapon. The next hit enrages the enemy: it deals +1 damage, but takes 3 damage each time it attacks.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": false,
		"effect": &"fiery_oil",
	},
	&"hollow_oil": {
		"name": "Hollow Oil",
		"kind": TEMP,
		"texture": preload("res://assets/items/temp/Hollow_Oil.png"),
		"description": "The next hit deals double damage, or triple at full health. Later hits deal half damage.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": false,
		"effect": &"hollow_oil",
	},
	&"healthy_strike": {
		"name": "Healthy Strike",
		"kind": TEMP,
		"texture": preload("res://assets/items/temp/Healthy_Strike.png"),
		"description": "The next attack costs 0 energy.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": false,
		"effect": &"healthy_strike",
	},
	&"light_replenish_potion": {
		"name": "Light Replenish Potion",
		"kind": TEMP,
		"texture": preload("res://assets/items/temp/Light_Replenish_Potion.png"),
		"description": "Restore 2 energy.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": false,
		"effect": &"replenish",
	},
	&"strength_enhance_potion": {
		"name": "Strength Enhance",
		"kind": TEMP,
		"texture": preload("res://assets/items/temp/Strength_Enhance_Potion.png"),
		"description": "The next attack deals +2 damage.",
		"passive": false,
		"stackable": false,
		"discardable": true,
		"sellable": false,
		"effect": &"strength",
	},
}

## The three potions the seller can hand out.
const POTION_IDS := [
	&"healthy_strike",
	&"light_replenish_potion",
	&"strength_enhance_potion",
]


static func get_item(id: StringName) -> Dictionary:
	return ITEMS.get(id, {})


static func has_item(id: StringName) -> bool:
	return ITEMS.has(id)


static func display_name(id: StringName) -> String:
	return String(get_item(id).get("name", ""))


static func description(id: StringName) -> String:
	return String(get_item(id).get("description", ""))


static func texture(id: StringName) -> Texture2D:
	return get_item(id).get("texture") as Texture2D


static func kind(id: StringName) -> StringName:
	return get_item(id).get("kind", TEMP) as StringName


static func is_passive(id: StringName) -> bool:
	return bool(get_item(id).get("passive", false))


static func is_stackable(id: StringName) -> bool:
	return bool(get_item(id).get("stackable", true))


static func is_discardable(id: StringName) -> bool:
	return bool(get_item(id).get("discardable", true))


static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in ITEMS.keys():
		ids.append(StringName(id))
	return ids


static func retain_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in ITEMS.keys():
		if kind(StringName(id)) == RETAIN:
			ids.append(StringName(id))
	return ids


static func temp_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in ITEMS.keys():
		if kind(StringName(id)) == TEMP:
			ids.append(StringName(id))
	return ids


static func random_temp_item_id() -> StringName:
	return _pick(temp_ids())


static func random_retain_item_id() -> StringName:
	return _pick(retain_ids())


static func random_potion_id() -> StringName:
	return _pick(POTION_IDS)


## Rolls a combat drop. `retain_chance` is the chance of the rare retain pool
## once the drop itself has already been confirmed.
static func random_drop_id(retain_chance: float) -> StringName:
	if randf() < retain_chance:
		return random_retain_item_id()
	return random_temp_item_id()


static func _pick(ids: Array) -> StringName:
	if ids.is_empty():
		return &""
	return StringName(ids[randi() % ids.size()])
