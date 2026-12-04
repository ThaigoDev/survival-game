class_name SaveSystem
## Salvamento em JSON (user://saves/<id>.json).
## O terreno NÃO é salvo: ele é reconstruído pela Seed. Só as alterações do
## jogador ficam no arquivo (posição, inventário, recursos coletados...).
## No Windows os arquivos ficam em %APPDATA%/Godot/app_userdata/Lost Island/saves.

const SAVE_DIR := "user://saves"
const VERSION := 1


static func _path(id: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, id.validate_filename()]


static func save_world(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(_path(str(data.get("id", "mundo"))), FileAccess.WRITE)
	if f == null:
		push_error("Falha ao salvar: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


static func list_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		return out
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var d := _read(SAVE_DIR + "/" + file_name)
		if not d.is_empty() and d.has("seed"):
			out.append(d)
	# ordena do mais recente para o mais antigo (insertion sort: poucos itens)
	for i in range(1, out.size()):
		var item: Dictionary = out[i]
		var t := float(item.get("saved_at", 0.0))
		var j := i - 1
		while j >= 0 and float(out[j].get("saved_at", 0.0)) < t:
			out[j + 1] = out[j]
			j -= 1
		out[j + 1] = item
	return out


static func latest() -> Dictionary:
	var saves := list_saves()
	if saves.is_empty():
		return {}
	return saves[0]


static func delete_world(id: String) -> void:
	var path := _path(id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func _read(path: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return {}
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	return {}
