extends RefCounted
## Keeps the save on this device, as one JSON file (user://qikr_save.json).
##
## SaveService writes through a backend with two calls, load_data() and
## save_data(). This one is the local file, and it is always in use: sending
## results to a server is a separate sync on top (see save_service.gd).

const DEFAULT_PATH := "user://qikr_save.json"

var path := DEFAULT_PATH


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path


## The saved data, or {} when there is none yet. Tried in order: the save,
## then the .tmp (a complete new save whose rename a crash interrupted), then
## the .bak (the save before it). A file that isn't valid JSON is kept next
## to it as .bad, so nothing is silently lost, and the next one is tried.
func load_data() -> Dictionary:
	for candidate in [path, path + ".tmp", path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(candidate))
		if typeof(data) == TYPE_DICTIONARY:
			return data
		if candidate != path + ".tmp":
			push_warning("Save file %s isn't valid JSON; kept as %s.bad" % [candidate, candidate])
			DirAccess.copy_absolute(candidate, candidate + ".bad")
	return {}


## Writes the data. It goes to a .tmp file first, the old save becomes .bak,
## and the .tmp is renamed into place, so a crash mid-write never leaves half
## a file. True when saved.
func save_data(data: Dictionary) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("Can't write the save to %s (error %d)" % [temp, FileAccess.get_open_error()])
		return false
	var written := file.store_string(JSON.stringify(data, "  "))
	file.flush()
	file.close()
	if not written:
		push_error("Writing the save to %s failed" % temp)
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			push_error("Can't back up the old save %s" % path)
			return false
	if DirAccess.rename_absolute(temp, path) != OK:
		push_error("Can't move the new save into place at %s" % path)
		return false
	return true
