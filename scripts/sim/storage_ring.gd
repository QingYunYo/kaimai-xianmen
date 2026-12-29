extends RefCounted
## 随身储物戒：同类物品按堆叠上限占格；营造匣也是其中一种真实库存，不再另设钱包。

const Defs := preload("res://scripts/sim/game_defs.gd")

var items: Dictionary = {}


func clear() -> void:
	items.clear()


func count(item: String) -> int:
	return int(items.get(item, 0))


func _slots_for(amount: int) -> int:
	if amount <= 0:
		return 0
	return (amount + Defs.STORAGE_STACK_CAP - 1) / Defs.STORAGE_STACK_CAP


func used_slots() -> int:
	var total: int = 0
	for item in items.keys():
		total += _slots_for(int(items[item]))
	return total


func capacity_slots() -> int:
	return Defs.STORAGE_RING_SLOTS


func free_slots() -> int:
	return maxi(0, capacity_slots() - used_slots())


func _added_slots(item: String, amount: int) -> int:
	if amount <= 0:
		return 0
	var have: int = count(item)
	return _slots_for(have + amount) - _slots_for(have)


func max_addable(item: String) -> int:
	if not Defs.is_storable_item(item):
		return 0
	var have: int = count(item)
	var stack_room: int = 0
	if have > 0 and have % Defs.STORAGE_STACK_CAP != 0:
		stack_room = Defs.STORAGE_STACK_CAP - have % Defs.STORAGE_STACK_CAP
	return stack_room + free_slots() * Defs.STORAGE_STACK_CAP


func can_add(item: String, amount: int) -> bool:
	if amount <= 0 or not Defs.is_storable_item(item):
		return false
	return _added_slots(item, amount) <= free_slots()


func can_add_many(amounts: Dictionary) -> bool:
	var added: int = 0
	for key in amounts.keys():
		if typeof(key) != TYPE_STRING or not Defs.is_storable_item(str(key)):
			return false
		var raw_amount = amounts[key]
		if typeof(raw_amount) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var amount: int = int(raw_amount)
		if amount <= 0 or float(amount) != float(raw_amount):
			return false
		added += _added_slots(str(key), amount)
	return added <= free_slots()


## 整笔存入成功才改库存，满戒不截断、不丢料。
func add(item: String, amount: int) -> bool:
	if not can_add(item, amount):
		return false
	items[item] = count(item) + amount
	return true


func add_many(amounts: Dictionary) -> bool:
	if not amounts.is_empty() and not can_add_many(amounts):
		return false
	for key in amounts.keys():
		items[str(key)] = count(str(key)) + int(amounts[key])
	return true


## 取回一份；不满足时保持原样，供炉前送回逐份调用。
func take_one(item: String) -> bool:
	var have: int = count(item)
	if have <= 0:
		return false
	if have == 1:
		items.erase(item)
	else:
		items[item] = have - 1
	return true


## 重种整笔消耗；库存不足时不改戒指。
func take(item: String, amount: int) -> bool:
	if amount <= 0:
		return false
	var have: int = count(item)
	if have < amount:
		return false
	if have == amount:
		items.erase(item)
	else:
		items[item] = have - amount
	return true


func to_save() -> Dictionary:
	return items.duplicate(true)


func restore(raw, allow_casket: bool = true, allow_over_capacity: bool = false) -> bool:
	if typeof(raw) != TYPE_DICTIONARY:
		return false
	var candidate := {}
	for key in raw.keys():
		if typeof(key) != TYPE_STRING:
			return false
		var item_id: String = str(key)
		var accepted: bool = Defs.ITEMS.has(item_id) or (allow_casket and item_id == Defs.CASKET_OUTPUT)
		if not accepted:
			return false
		var value = raw[key]
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var amount: int = int(value)
		if amount <= 0 or float(amount) != float(value):
			return false
		candidate[item_id] = amount
	items = candidate
	var overcap: bool = used_slots() > capacity_slots()
	if overcap != allow_over_capacity:
		items.clear()
		return false
	if overcap:
		var ordinary_slots: int = 0
		for item in items.keys():
			if item != Defs.CASKET_OUTPUT:
				ordinary_slots += _slots_for(int(items[item]))
		if not items.has(Defs.CASKET_OUTPUT) or ordinary_slots > capacity_slots():
			items.clear()
			return false
	return true


## 旧档把营造匣另存为钱包。合并进已满的戒时暂许超格，确保不吞旧资产；腾格前不能继续添新堆。
func adopt_legacy_caskets(amount: int) -> bool:
	if amount < 0 or items.has(Defs.CASKET_OUTPUT):
		return false
	if amount > 0:
		items[Defs.CASKET_OUTPUT] = amount
	return true
