class_name RewardManager
extends Node

const GameLocalization = preload("res://scripts/i18n/game_localization.gd")

signal progress_changed(current_score: int, next_threshold: int, reward_index: int)
signal offer_opened(cards: Array, rerolled: Array, roles: Array)
signal offer_updated(cards: Array, rerolled: Array, roles: Array)
signal offer_closed(card: Dictionary)

var ROLE_NAMES := [GameLocalization.text("强化"), GameLocalization.text("扩展"), GameLocalization.text("奇策")]
const RARITY_ORDER := ["common", "rare", "epic", "legendary", "evolution"]
const HERO_CARDS_PATH := "res://data/hero_rogue_cards.json"

var battle: BattleController
var cards: Array = []
var owned := {}
var owned_tags := {}
var score := 0
var reward_index := 0
var next_threshold := 100
var active_offer := false
var current_cards: Array = []
var rerolled := [false, false, false]
var slot_rarities := ["common", "common", "rare"]
var rng := RandomNumberGenerator.new()
var run_seed := 0
var selection_in_progress := false


func setup(battle_ref: BattleController) -> void:
	battle = battle_ref
	run_seed = int(Time.get_unix_time_from_system()) ^ int(Time.get_ticks_usec())
	rng.seed = run_seed
	_load_cards()
	progress_changed.emit(score, next_threshold, reward_index)


func reset_run() -> void:
	owned.clear()
	owned_tags.clear()
	score = 0
	reward_index = 0
	next_threshold = 100
	active_offer = false
	current_cards.clear()
	rerolled = [false, false, false]
	slot_rarities = ["common", "common", "rare"]
	selection_in_progress = false
	run_seed = int(Time.get_unix_time_from_system()) ^ int(Time.get_ticks_usec())
	rng.seed = run_seed
	progress_changed.emit(score, next_threshold, reward_index)


func _load_cards() -> void:
	var file := FileAccess.open("res://data/cards.json", FileAccess.READ)
	if file == null:
		push_error(GameLocalization.text("无法读取 cards.json"))
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("cards"):
		push_error(GameLocalization.text("cards.json 格式错误"))
		return
	cards = GameLocalization.localize_array(parsed["cards"], "cards")
	if FileAccess.file_exists(HERO_CARDS_PATH):
		var hero_parsed = JSON.parse_string(FileAccess.get_file_as_string(HERO_CARDS_PATH))
		if hero_parsed is Dictionary:
			cards.append_array(GameLocalization.localize_array(hero_parsed.get("cards", []), "hero_cards"))


func add_score(amount: int) -> void:
	score += amount
	progress_changed.emit(score, next_threshold, reward_index)
	if score >= next_threshold and not active_offer:
		active_offer = true
		call_deferred("_build_offer")


func _build_offer() -> void:
	selection_in_progress = false
	rerolled = [false, false, false]
	current_cards.clear()
	slot_rarities = [
		_roll_rarity(0),
		_roll_rarity(1),
		_roll_rarity(2)
	]
	var selected_ids: Array[String] = []
	for slot in 3:
		var selected := _pick_card(slot, slot_rarities[slot], selected_ids)
		if selected.is_empty():
			selected = _pick_card(slot, slot_rarities[slot], [])
		current_cards.append(selected)
		selected_ids.append(str(selected.get("id", "")))
	offer_opened.emit(current_cards, rerolled, ROLE_NAMES)


func reroll_slot(slot: int) -> void:
	if not active_offer or slot < 0 or slot >= 3 or rerolled[slot]:
		return
	var excluded: Array = []
	for card in current_cards:
		excluded.append(str(card.get("id", "")))
	var replacement := _pick_card(slot, slot_rarities[slot], excluded)
	if replacement.is_empty():
		excluded.erase(str(current_cards[slot].get("id", "")))
		replacement = _pick_card(slot, slot_rarities[slot], excluded)
	if replacement.is_empty():
		return
	current_cards[slot] = replacement
	rerolled[slot] = true
	offer_updated.emit(current_cards, rerolled, ROLE_NAMES)


func choose_card(slot: int) -> bool:
	if selection_in_progress or not active_offer or slot < 0 or slot >= current_cards.size():
		return false
	selection_in_progress = true
	var card: Dictionary = current_cards[slot]
	var card_id := str(card.get("id", ""))
	owned[card_id] = int(owned.get(card_id, 0)) + 1
	for tag in card.get("tags", []):
		owned_tags[str(tag)] = int(owned_tags.get(str(tag), 0)) + 1
	# Close and unpause the modal before applying gameplay effects. If a malformed
	# mod card fails while applying, the player must never be trapped in a paused UI.
	active_offer = false
	reward_index += 1
	var next_cost := 100 + 35 * reward_index
	next_threshold += next_cost
	progress_changed.emit(score, next_threshold, reward_index)
	offer_closed.emit(card)
	battle.apply_card(card)
	if score >= next_threshold:
		active_offer = true
		call_deferred("_build_offer")
	return true


func get_owned_level(card_id: String) -> int:
	return int(owned.get(card_id, 0))


func _roll_rarity(slot: int) -> String:
	var roll := rng.randf()
	var phase := reward_index + 1
	var epic_bonus := 0.08 if slot == 2 else 0.0
	if phase <= 2:
		if roll < 0.015:
			return "legendary"
		return "rare" if roll < 0.20 + epic_bonus else "common"
	if phase <= 5:
		if roll < 0.025:
			return "legendary"
		if roll < 0.08 + epic_bonus:
			return "epic"
		if roll < 0.38:
			return "rare"
		return "common"
	if roll < 0.035:
		return "legendary"
	if roll < 0.05 + epic_bonus:
		return "evolution"
	if roll < 0.22 + epic_bonus:
		return "epic"
	if roll < 0.62:
		return "rare"
	return "common"


func _pick_card(slot: int, preferred_rarity: String, excluded_ids: Array) -> Dictionary:
	var eligible := _eligible_cards(slot, excluded_ids)
	if eligible.is_empty():
		return {}

	var same_rarity: Array = []
	for card in eligible:
		if str(card.get("rarity", "common")) == preferred_rarity:
			same_rarity.append(card)
	if not same_rarity.is_empty():
		eligible = same_rarity

	var total_weight := 0.0
	var weighted: Array = []
	for card in eligible:
		var weight := float(card.get("weight", 1.0))
		if slot == 0:
			for tag in card.get("tags", []):
				if owned_tags.has(str(tag)):
					weight += 1.5 * int(owned_tags[str(tag)])
		elif slot == 1:
			var new_direction := true
			for tag in card.get("tags", []):
				if owned_tags.has(str(tag)):
					new_direction = false
			if new_direction:
				weight += 1.25
		weighted.append({"card": card, "weight": weight})
		total_weight += weight

	var cursor := rng.randf() * total_weight
	for entry in weighted:
		cursor -= float(entry["weight"])
		if cursor <= 0.0:
			return entry["card"].duplicate(true)
	return weighted.back()["card"].duplicate(true)


func _eligible_cards(slot: int, excluded_ids: Array) -> Array:
	var role: String = ["strengthen", "expand", "wildcard"][slot]
	var result: Array = []
	for card in cards:
		var card_id := str(card.get("id", ""))
		var hero_id := str(card.get("hero_id", ""))
		if not hero_id.is_empty() and hero_id != battle.get_local_hero_id():
			continue
		if excluded_ids.has(card_id):
			continue
		if int(owned.get(card_id, 0)) >= int(card.get("max_stacks", 1)):
			continue
		if not _requirements_met(card):
			continue
		var roles: Array = card.get("roles", [])
		if roles.has(role) or roles.has("any"):
			result.append(card)
	if not result.is_empty():
		return result

	for card in cards:
		var card_id := str(card.get("id", ""))
		var hero_id := str(card.get("hero_id", ""))
		if not hero_id.is_empty() and hero_id != battle.get_local_hero_id():
			continue
		if not excluded_ids.has(card_id) and int(owned.get(card_id, 0)) < int(card.get("max_stacks", 1)) and _requirements_met(card):
			result.append(card)
	return result


func _requirements_met(card: Dictionary) -> bool:
	for requirement in card.get("requires", []):
		var required_id := str(requirement.get("id", ""))
		var required_level := int(requirement.get("level", 1))
		if int(owned.get(required_id, 0)) < required_level:
			return false
	for conflict in card.get("conflicts", []):
		if int(owned.get(str(conflict), 0)) > 0:
			return false
	var required_traits: Array = card.get("requires_any_traits", [])
	if not required_traits.is_empty() and not battle.roster_has_any_trait(required_traits):
		return false
	var required_kinds: Array = card.get("requires_any_kinds", [])
	if not required_kinds.is_empty() and not battle.roster_has_any_kind(required_kinds):
		return false
	return true
