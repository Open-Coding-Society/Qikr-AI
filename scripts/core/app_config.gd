extends RefCounted
## Reads data/config.json: the one file that says which backend and which
## tutor the app uses. Services ask here, so switching is a config change.
##
## A missing file, a missing key or a value of the wrong type falls back to
## DEFAULTS, so a bad config never stops the app: it runs locally instead.

const DEFAULT_PATH := "res://data/config.json"
const DEFAULTS := {
	"schema_version": 1,
	"backend_url": "",
	"api_enabled": false,
	"tutor_provider": "local",
	"tutor_timeout_s": 4,
	"save_sync": "",
}

static var _shared: Dictionary = {}


## The app's config, read once.
static func shared() -> Dictionary:
	if _shared.is_empty():
		_shared = load_from()
	return _shared


## One setting from the app's config.
static func value(key: String, default = null):
	return shared().get(key, default)


## Reads a config file and fills in anything missing or wrong from DEFAULTS.
static func load_from(path := DEFAULT_PATH) -> Dictionary:
	var config := DEFAULTS.duplicate(true)
	if not FileAccess.file_exists(path):
		push_warning("Config %s is missing; using the defaults" % path)
		return config
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Config %s isn't a JSON object; using the defaults" % path)
		return config
	if typeof(data.get("schema_version", 1)) in [TYPE_INT, TYPE_FLOAT] and data.get("schema_version", 1) > DEFAULTS.schema_version:
		push_warning("Config %s is from a newer version of the app; unknown settings are ignored" % path)
	for key in data:
		if not DEFAULTS.has(key):
			config[key] = data[key]
		elif _same_kind(data[key], DEFAULTS[key]):
			config[key] = data[key]
		else:
			push_warning("Config %s: %s has the wrong type; using the default" % [path, key])
	return config


## Tests swap the config; pass {} to read the file again next time.
static func use(config: Dictionary) -> void:
	_shared = config


## JSON numbers are floats, so an int default accepts any number.
static func _same_kind(a, b) -> bool:
	var numbers := [TYPE_INT, TYPE_FLOAT]
	return typeof(a) == typeof(b) or (typeof(a) in numbers and typeof(b) in numbers)
