extends RefCounted
## 随身储物戒：同类物品按堆叠上限占格，不保存机器缓冲或货币类营造匣。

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
	return capacity_slots() - used_slots()


func _added_slots(item: String, amount: int) -> int:
	if amount <= 0:
		return 0
	var have: int = count(item)
	return _slots_for(have + amount) - _slots_for(have)


func can_add(item: String, amount: int) -> bool:
	if amount <= 0 or not Defs.ITEMS.has(item):
		return false
	return _added_slots(item, amount) <= free_slots()


func can_add_many(amounts: Dictionary) -> bool:
	var added: int = 0
	for key in amounts.keys():
		if typeof(key) != TYPE_STRING or not Defs.ITEMS.has(str(key)):
			return false
		var amount: int = int(amounts[key])
		if amount <= 0:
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


func to_save() -> Dictionary:
	return items.duplicate(true)


func restore(raw) -> bool:
	if typeof(raw) != TYPE_DICTIONARY:
		return false
	var candidate := {}
	for key in raw.keys():
		if typeof(key) != TYPE_STRING or not Defs.ITEMS.has(str(key)):
			return false
		var value = raw[key]
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var amount: int = int(value)
		if amount <= 0 or float(amount) != float(value):
			return false
		candidate[str(key)] = amount
	items = candidate
	if used_slots() > capacity_slots():
		items.clear()
		return false
	return true
