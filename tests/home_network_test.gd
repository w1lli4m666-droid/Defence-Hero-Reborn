extends SceneTree

const LanLobbyScript = preload("res://scripts/network/lan_lobby.gd")
const HomeMenuScript = preload("res://scripts/ui/home_menu.gd")
const BattleControllerScript = preload("res://scripts/combat/battle_controller.gd")
const MetaProgressionScript = preload("res://scripts/meta/meta_progression.gd")
const MetaOverlayScript = preload("res://scripts/ui/meta_overlay.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var lobby = LanLobbyScript.new()
	root.add_child(lobby)
	await process_frame
	lobby.room_name = "Test Room"
	lobby.room_state = lobby._empty_room_state()
	lobby.room_state["slots"]["1"] = lobby._make_player(1, "Player 1", "alliance", "holy_archer", true)
	lobby.room_state["slots"]["2"] = lobby._make_player(2, "Player 2", "undead", "dark_paladin", true)
	lobby.room_state["spectators"] = [{"peer_id": 3, "name": "Viewer", "role": "spectator"}]
	lobby.local_role = "slot1"
	lobby.local_hero_id = "holy_archer"
	lobby.local_ready = true
	lobby.is_hosting = true

	var config: Dictionary = lobby.build_match_config()
	_assert(config.get("symmetric_start", false), "LAN match must use symmetric starting rules")
	_assert(not config.get("inherit_meta_upgrades", true) and config["rules"]["initial_buffs"].is_empty(), "LAN players must start without account or run buffs")
	_assert(config["slots"]["1"]["faction"] == "alliance" and config["slots"]["2"]["faction"] == "undead", "slot 1/2 factions must stay Alliance/Undead")
	_assert(config["slots"]["1"]["hero_id"] == "holy_archer" and config["slots"]["2"]["hero_id"] == "dark_paladin", "both slots must choose heroes independently")
	_assert(config["rules"]["hero_stat_policy"] == "original_like_per_hero" and not config["rules"]["normalize_hero_or_unit_stats"], "hero and unit identities must keep original-like distinct stats")
	var mirrored: Dictionary = config["rules"]["mirrored_structures"]
	_assert(mirrored["tower"]["hp"] == mirrored["castle"]["hp"] and mirrored["tower"]["shield"] == mirrored["castle"]["shield"], "competitive towers must use the requested castle-class durability")
	_assert(mirrored["tower"]["projectile"] == "mortar_shell" and mirrored["tower"]["splash_radius"] > 0.0, "both competitive towers must use identical mortar splash attacks")

	var menu = HomeMenuScript.new()
	root.add_child(menu)
	menu.setup(lobby, "en", 80.0, 70.0)
	await process_frame
	_assert(menu.main_page.visible and not menu.subpage_backdrop.visible, "game must open on the original-style main page")
	menu._show_page(menu.multiplayer_page)
	_assert(menu.subpage_backdrop.visible and menu.subpage_backdrop.texture.resource_path.ends_with("heroui_bg.png"), "multiplayer pages must use the original APK vaulted-hall background")
	_assert(menu.multiplayer_page.find_child("PlayerNameEdit", true, false) == null and menu.multiplayer_page.find_child("RoomNameEdit", true, false) == null, "multiplayer browser must not expose redundant player or room-name fields")
	_assert(menu.multiplayer_page.find_child("HostAddressEdit", true, false) == null, "multiplayer browser must not show a manual host-IP field")
	menu._show_page(menu.lobby_page)
	menu._refresh_lobby(lobby.room_state)
	await process_frame
	_assert(menu.lobby_slots.get_child_count() == 3, "lobby must display exactly two battle slots plus the spectator line")
	_assert(menu.hero_select.get_item_count() == 2, "each playable slot must choose Dark Paladin or Holy Archer")

	var battle = BattleControllerScript.new()
	root.add_child(battle)
	await process_frame
	var progression = MetaProgressionScript.new()
	root.add_child(progression)
	progression.setup(battle)
	var meta_overlay = MetaOverlayScript.new()
	root.add_child(meta_overlay)
	meta_overlay.setup(progression)
	_assert(ResourceLoader.exists("res://assets_local/original/assets/wm/inchant_bg.png") and ResourceLoader.exists("res://assets_local/original/assets/wm/enchant_hammer.png"), "forge animation must use original APK forge art")
	progression.forge_resolved.emit("unit_militia", true, "Forge succeeded")
	await process_frame
	_assert(meta_overlay.forge_animation_overlay.visible and meta_overlay.forge_animation_playing, "a forge result must trigger the blocking hammer animation")
	_assert(meta_overlay.forge_hammer_animator._animation_name == "stand", "forge result must play the original hammer strike timeline")

	paused = false
	print("HOME_NETWORK_TEST_OK fixed_factions=alliance/undead heroes=independent structures=mirrored forge=animated")
	quit(0)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error("HOME_NETWORK_TEST_FAILED: " + message)
	quit(1)
