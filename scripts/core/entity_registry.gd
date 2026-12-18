extends Node
## Mahalledeki her bina, sokak, işletme ve önemli nesne için benzersiz kimlik kaydı.
## İleride girilebilir binalar, görevler, NPC rutinleri ve kayıt sistemi bu
## kimlikler üzerinden çalışacak.

signal registered(id: String)

var _entries := {}   # id -> {"type": String, "node": Node, "data": Dictionary}
var duplicates := 0


func register(id: String, type: String, node: Node, data := {}) -> void:
	if _entries.has(id):
		push_warning("Kimlik tekrar kaydedildi: " + id)
		duplicates += 1
	_entries[id] = {"type": type, "node": node, "data": data}
	if node:
		node.set_meta("balat_id", id)
	registered.emit(id)


func get_entry(id: String) -> Dictionary:
	return _entries.get(id, {})


func ids_of_type(type: String) -> Array:
	var out := []
	for id in _entries:
		if _entries[id]["type"] == type:
			out.append(id)
	return out


func count() -> int:
	return _entries.size()


func clear() -> void:
	_entries.clear()
