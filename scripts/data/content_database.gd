class_name ContentDatabase
extends RefCounted

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

const HEROES_PATH := "res://data/heroes.json"
const UNITS_PATH := "res://data/units.json"
const ORIGINAL_UNIT_STATS_PATH := "res://data/original_unit_stats.json"
const SKILLS_PATH := "res://data/skills.json"
const META_CARDS_PATH := "res://data/meta_cards.json"
const COMBAT_EFFECTS_PATH := "res://data/combat_effects.json"

var heroes: Dictionary = {}
var units: Dictionary = {}
var skills: Dictionary = {}
var meta_cards: Dictionary = {}
var meta_settings: Dictionary = {}
var projectile_profiles: Dictionary = {}
var effect_profiles: Dictionary = {}
var sound_profiles: Dictionary = {}
var loaded_mods: Array[String] = []


func load_all() -> bool:
	heroes = _load_index(HEROES_PATH, "heroes")
	units = _load_index(UNITS_PATH, "units")
	_merge_category(units, _load_json(ORIGINAL_UNIT_STATS_PATH).get("units", {}))
	skills = _load_index(SKILLS_PATH, "skills")
	meta_cards = _load_index(META_CARDS_PATH, "cards")
	projectile_profiles = _load_index(COMBAT_EFFECTS_PATH, "projectiles")
	effect_profiles = _load_index(COMBAT_EFFECTS_PATH, "effects")
	sound_profiles = _load_json(COMBAT_EFFECTS_PATH).get("sounds", {})
	var meta_root := _load_json(META_CARDS_PATH)
	meta_settings = {
		"starting_gold": int(meta_root.get("starting_gold", 0)),
		"starting_gems": int(meta_root.get("starting_gems", 0)),
		"population_cap": int(meta_root.get("population_cap", 20))
	}
	_load_mod_overrides()
	GameLocalization.localize_index(heroes, "heroes")
	GameLocalization.localize_index(units, "units")
	GameLocalization.localize_index(skills, "skills")
	GameLocalization.localize_index(meta_cards, "meta_cards")
	return not heroes.is_empty() and not units.is_empty()


func get_hero(id: String) -> Dictionary:
	return heroes.get(id, {}).duplicate(true)


func get_unit(id: String) -> Dictionary:
	return units.get(id, {}).duplicate(true)


func get_skill(id: String) -> Dictionary:
	return skills.get(id, {}).duplicate(true)


func get_projectile(id: String) -> Dictionary:
	return projectile_profiles.get(id, {}).duplicate(true)


func get_effect(id: String) -> Dictionary:
	return effect_profiles.get(id, {}).duplicate(true)


func get_sound(id: String) -> String:
	return str(sound_profiles.get(id, ""))


func _load_index(path: String, list_key: String) -> Dictionary:
	var root := _load_json(path)
	var result := {}
	for entry in root.get(list_key, []):
		if entry is Dictionary and entry.has("id"):
			result[str(entry["id"])] = entry
	return result


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error(GameLocalization.text("内容配置不存在：") + path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is not Dictionary:
		push_error(GameLocalization.text("内容配置格式错误：") + path)
		return {}
	return parsed


func _load_mod_overrides() -> void:
	loaded_mods.clear()
	var candidates: Array[String] = [
		ProjectSettings.globalize_path("res://mods/content_override.json"),
		ProjectSettings.globalize_path("user://mods/content_override.json"),
		OS.get_executable_path().get_base_dir().path_join("mods/content_override.json")
	]
	for path in candidates:
		if path in loaded_mods or not FileAccess.file_exists(path):
			continue
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is not Dictionary:
			push_warning(GameLocalization.text("忽略格式错误的 MOD：") + path)
			continue
		_merge_category(heroes, parsed.get("heroes", {}))
		_merge_category(units, parsed.get("units", {}))
		_merge_category(skills, parsed.get("skills", {}))
		_merge_category(meta_cards, parsed.get("meta_cards", {}))
		_merge_category(projectile_profiles, parsed.get("projectiles", {}))
		_merge_category(effect_profiles, parsed.get("effects", {}))
		if parsed.get("sounds", {}) is Dictionary:
			sound_profiles.merge(parsed["sounds"], true)
		if parsed.get("settings", {}) is Dictionary:
			meta_settings.merge(parsed["settings"], true)
		loaded_mods.append(path)


func _merge_category(target: Dictionary, overrides) -> void:
	if overrides is not Dictionary:
		return
	for id in overrides:
		var patch = overrides[id]
		if patch is not Dictionary:
			continue
		var entry: Dictionary = target.get(str(id), {"id": str(id)}).duplicate(true)
		entry.merge(patch, true)
		entry["id"] = str(id)
		target[str(id)] = entry
