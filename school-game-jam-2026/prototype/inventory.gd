extends Node
## Autoload "ProtoInventory": the player's 10 item slots. Slot k is used with key k (slot 10 with 0).
## Holds data only; the game applies an item's effect and calls consume(). Saves to and loads from a Dictionary.

signal changed
signal used(slot: int)

const SIZE := 10
const ITEM_DIR := "res://prototype/items/"
const IDS := ["coffee_cup", "cookie_tin", "energy_drink", "first_aid_spray", "h200_access_card", "lab_key", "laptop",
	"paper_draft", "red_pen", "usb_stick"]

var slots: Array[Dictionary] = []     # {} or {item: ProtoItem, charges: int}
var equipped := ""                    # id of the equipped weapon, or ""
var ready_at := 0.0                   # seconds (game clock) when the hotbar can be used again
var _db := {}


func _ready() -> void:
	for id in IDS:
		_db[id] = load(ITEM_DIR + id + ".tres")
	clear()


func clear() -> void:
	slots.clear()
	for k in SIZE:
		slots.append({})
	equipped = ""
	ready_at = 0.0
	changed.emit()


func item(id: String) -> ProtoItem:
	return _db.get(id)


## Adds the item to the first free slot. Returns false when all 10 slots are full.
func add(id: String) -> bool:
	assert(_db.has(id), "unknown item " + id)
	for k in SIZE:
		if slots[k].is_empty():
			slots[k] = {"item": _db[id], "charges": (_db[id] as ProtoItem).charges}
			changed.emit()
			return true
	return false


func has(id: String) -> bool:
	return slot_of(id) >= 0


func slot_of(id: String) -> int:
	for k in SIZE:
		if not slots[k].is_empty() and (slots[k].item as ProtoItem).id == id:
			return k
	return -1


func remove(id: String) -> void:
	var k := slot_of(id)
	if k >= 0:
		slots[k] = {}
		if equipped == id:
			equipped = ""
		changed.emit()


func count() -> int:
	return slots.filter(func(s): return not s.is_empty()).size()


func cooldown_left(now: float) -> float:
	return maxf(ready_at - now, 0.0)


## Called by the game after it applied a slot's effect: starts the cooldown and spends a charge.
func consume(k: int, now: float, spend := true) -> void:
	var s: Dictionary = slots[k]
	ready_at = now + (s.item as ProtoItem).cooldown
	if spend:
		s.charges -= 1
		if s.charges <= 0:
			slots[k] = {}
	used.emit(k)
	changed.emit()


func to_save() -> Dictionary:
	var out := []
	for s in slots:
		out.append({} if s.is_empty() else {"id": (s.item as ProtoItem).id, "charges": s.charges})
	return {"slots": out, "equipped": equipped}


func from_save(d: Dictionary) -> void:
	clear()
	var src: Array = d.get("slots", [])
	for k in mini(src.size(), SIZE):
		var s: Dictionary = src[k]
		if not s.is_empty() and _db.has(s.id):
			slots[k] = {"item": _db[s.id], "charges": int(s.charges)}
	equipped = d.get("equipped", "")
	changed.emit()
