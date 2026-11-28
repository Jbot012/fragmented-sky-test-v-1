class_name PlayerInventory
extends RefCounted
## Process-lifetime inventory and gold.
##
## Items are stored as stack dictionaries: {"id": StringName, "count": int}.
## Temp items stack; retain items usually occupy one slot each. A normal pouch
## holds 4 slots, and using a Pouch Upgrade permanently raises it to 6.

const BASE_SLOTS := 4
const UPGRADED_SLOTS := 6
const SKY_MAX_HEALTH := 50

static var items: Array[Dictionary] = []
static var gold := 0
static var pouch_upgraded := false
static var lantern_used := false
static var sky_health := SKY_MAX_HEALTH
static var vow_wrath_combats := 0
static var vow_wrath_player_power := 0
static var vow_wrath_enemy_power := 0
static var vow_lantern_locked_until_rest := false


static func reset() -> void:
	items.clear()
	gold = 0
	pouch_upgraded = false
	lantern_used = false
	vow_wrath_combats = 0
	vow_wrath_player_power = 0
	vow_wrath_enemy_power = 0
	vow_lantern_locked_until_rest = false
	start_sky_run()


static func start_sky_run() -> void:
	sky_health = randi_range(int(ceil(SKY_MAX_HEALTH * 2.0 / 3.0)), SKY_MAX_HEALTH)


static func tick_sky(amount: int = 1) -> int:
	sky_health = maxi(sky_health - amount, 0)
	return sky_health


static func is_sky_dead() -> bool:
	return sky_health <= 0


## Clears the carried items but leaves gold alone. Used by the item test scene.
static func clear_items() -> void:
	items.clear()
	pouch_upgraded = false


static func capacity() -> int:
	return UPGRADED_SLOTS if pouch_upgraded else BASE_SLOTS


static func item_count() -> int:
	return items.size()


static func count_of(id: StringName) -> int:
	var total := 0
	for stack in items:
		if stack["id"] == id:
			total += int(stack["count"])
	return total


static func has_item(id: StringName) -> bool:
	return count_of(id) > 0


static func can_add(id: StringName, count: int = 1) -> bool:
	if count <= 0:
		return true
	if not ItemDB.has_item(id):
		return false
	if ItemDB.is_stackable(id) and count_of(id) > 0:
		return true
	var slots_needed := 1 if ItemDB.is_stackable(id) else count
	return items.size() + slots_needed <= capacity()


## Checks a whole batch before a purchase so a two-potion buy cannot half-apply.
static func can_add_ids(ids: Array) -> bool:
	var used := items.size()
	var planned := {}
	for raw_id in ids:
		var id := StringName(raw_id)
		if not ItemDB.has_item(id):
			return false
		if ItemDB.is_stackable(id):
			if count_of(id) > 0 or planned.has(id):
				continue
			planned[id] = true
		used += 1
		if used > capacity():
			return false
	return true


static func add_item(id: StringName, count: int = 1) -> bool:
	if count <= 0:
		return true
	if not can_add(id, count):
		return false
	if ItemDB.is_stackable(id):
		for stack in items:
			if stack["id"] == id:
				stack["count"] = int(stack["count"]) + count
				return true
		items.append({"id": id, "count": count})
		return true
	for i in count:
		items.append({"id": id, "count": 1})
	return true


## Removes items. Protection is checked unless `bypass_protection` is set, which
## is what consuming an item does.
static func remove_item(id: StringName, count: int = 1, bypass_protection: bool = false) -> bool:
	if count <= 0:
		return true
	if not bypass_protection and not ItemDB.is_discardable(id):
		return false
	var remaining := count
	for i in range(items.size() - 1, -1, -1):
		var stack: Dictionary = items[i]
		if stack["id"] != id:
			continue
		var take := mini(remaining, int(stack["count"]))
		stack["count"] = int(stack["count"]) - take
		remaining -= take
		if int(stack["count"]) <= 0:
			items.remove_at(i)
		if remaining <= 0:
			break
	return remaining <= 0


static func consume_item(id: StringName) -> bool:
	return remove_item(id, 1, true)


static func add_gold(amount: int) -> void:
	gold = maxi(gold + amount, 0)


static func spend_gold(amount: int) -> bool:
	if amount <= 0:
		return true
	if gold < amount:
		return false
	gold -= amount
	return true
