class_name Inventory
extends RefCounted
## Inventário em slots. Os primeiros HOTBAR_SIZE slots formam a barra de atalhos.
## Cada slot é null ou {"id": String, "count": int} (+ "dur": int nas ferramentas).

signal changed

const SIZE := 24
const HOTBAR_SIZE := 6

var slots: Array = []


func _init() -> void:
	slots.resize(SIZE)


## Adiciona itens. Retorna a quantidade que NÃO coube.
func add(id: String, count: int) -> int:
	var left := _add_into(slots, id, count)
	if left != count:
		changed.emit()
	return left


## Verifica se todos os itens cabem, sem alterar o inventário.
func can_add_all(items: Dictionary) -> bool:
	var copy := slots.duplicate(true)
	for id in items:
		if _add_into(copy, str(id), int(items[id])) > 0:
			return false
	return true


func count_of(id: String) -> int:
	var total := 0
	for s in slots:
		if s != null and s["id"] == id:
			total += int(s["count"])
	return total


## Remove itens (do último slot para o primeiro). Retorna false se não houver o suficiente.
func remove(id: String, count: int) -> bool:
	if count_of(id) < count:
		return false
	for i in range(SIZE - 1, -1, -1):
		if count <= 0:
			break
		var s = slots[i]
		if s == null or s["id"] != id:
			continue
		var take := mini(int(s["count"]), count)
		s["count"] = int(s["count"]) - take
		count -= take
		if int(s["count"]) <= 0:
			slots[i] = null
	changed.emit()
	return true


## Move o conteúdo de um slot para outro (junta pilhas iguais ou troca).
func move(from: int, to: int) -> void:
	if from == to or from < 0 or to < 0 or from >= SIZE or to >= SIZE:
		return
	var a = slots[from]
	var b = slots[to]
	if a == null:
		return
	if b != null and b["id"] == a["id"]:
		var max_stack := ItemDB.max_stack(str(a["id"]))
		var space := max_stack - int(b["count"])
		var moved := mini(space, int(a["count"]))
		b["count"] = int(b["count"]) + moved
		a["count"] = int(a["count"]) - moved
		if int(a["count"]) <= 0:
			slots[from] = null
	else:
		slots[from] = b
		slots[to] = a
	changed.emit()


func get_slot(index: int) -> Dictionary:
	if index < 0 or index >= SIZE or slots[index] == null:
		return {}
	return slots[index]


func is_empty() -> bool:
	for s in slots:
		if s != null:
			return false
	return true


func to_data() -> Array:
	return slots.duplicate(true)


func from_data(data: Array) -> void:
	slots.clear()
	slots.resize(SIZE)
	for i in mini(data.size(), SIZE):
		var s = data[i]
		if s is Dictionary and ItemDB.exists(str(s.get("id", ""))) and int(s.get("count", 0)) > 0:
			var slot := {"id": str(s["id"]), "count": int(s["count"])}
			if ItemDB.max_durability(slot["id"]) > 0:
				slot["dur"] = int(s.get("dur", ItemDB.max_durability(slot["id"])))
			slots[i] = slot
	changed.emit()


static func _add_into(arr: Array, id: String, count: int) -> int:
	if not ItemDB.exists(id) or count <= 0:
		return count
	var max_stack := ItemDB.max_stack(id)
	for i in arr.size():
		if count <= 0:
			break
		var s = arr[i]
		if s != null and s["id"] == id and int(s["count"]) < max_stack:
			var amount := mini(max_stack - int(s["count"]), count)
			s["count"] = int(s["count"]) + amount
			count -= amount
	for i in arr.size():
		if count <= 0:
			break
		if arr[i] == null:
			var amount := mini(max_stack, count)
			var slot := {"id": id, "count": amount}
			if ItemDB.max_durability(id) > 0:
				slot["dur"] = ItemDB.max_durability(id)
			arr[i] = slot
			count -= amount
	return count


## Remove itens de um slot específico (ex.: comer o item selecionado na barra).
func remove_at(index: int, count: int = 1) -> void:
	if index < 0 or index >= SIZE or slots[index] == null:
		return
	var s: Dictionary = slots[index]
	s["count"] = int(s["count"]) - count
	if int(s["count"]) <= 0:
		slots[index] = null
	changed.emit()


## Gasta durabilidade da ferramenta no slot. Retorna true se ela quebrou.
func wear_tool(index: int, amount: int = 1) -> bool:
	if index < 0 or index >= SIZE or slots[index] == null:
		return false
	var s: Dictionary = slots[index]
	if not s.has("dur"):
		return false
	s["dur"] = int(s["dur"]) - amount
	if int(s["dur"]) <= 0:
		slots[index] = null
		changed.emit()
		return true
	changed.emit()
	return false
