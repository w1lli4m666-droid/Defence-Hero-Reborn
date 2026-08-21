class_name GameLocalization
extends RefCounted

const ENGLISH_PATH := "res://data/localization_en.json"

static var _english: Dictionary = {}


static func is_english() -> bool:
	return TranslationServer.get_locale().to_lower().begins_with("en")


static func text(source: String) -> String:
	if not is_english() or source.is_empty():
		return source
	_load()
	var ui: Dictionary = _english.get("ui", {})
	if ui.has(source):
		return str(ui[source])
	var terms: Dictionary = _english.get("terms", {})
	if terms.has(source):
		return str(terms[source])
	return source


static func localize_entry(entry_value: Dictionary, category: String) -> Dictionary:
	var entry := entry_value.duplicate(true)
	if not is_english():
		return entry
	_load()
	var section: Dictionary = _english.get(category, {})
	var patch: Dictionary = section.get(str(entry.get("id", "")), {})
	for key in patch:
		entry[key] = patch[key]
	for array_key in ["tags"]:
		if entry.get(array_key, null) is Array:
			var localized: Array = []
			for value in entry[array_key]:
				localized.append(text(str(value)))
			entry[array_key] = localized
	return entry


static func localize_array(values: Array, category: String) -> Array:
	var result: Array = []
	for value in values:
		result.append(localize_entry(value, category) if value is Dictionary else value)
	return result


static func localize_index(values: Dictionary, category: String) -> void:
	if not is_english():
		return
	for id in values.keys():
		var entry = values[id]
		if entry is Dictionary:
			values[id] = localize_entry(entry, category)


static func _load() -> void:
	if not _english.is_empty():
		return
	if not FileAccess.file_exists(ENGLISH_PATH):
		push_error("Missing English localization file: " + ENGLISH_PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ENGLISH_PATH))
	if parsed is Dictionary:
		_english = parsed
	else:
		push_error("Invalid English localization file: " + ENGLISH_PATH)
