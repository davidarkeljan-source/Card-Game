extends Node

const SAVE_PATH: String = "user://savegame.json"
const TMP_PATH: String = "user://savegame.tmp"
const BAK_PATH: String = "user://savegame.bak"
const CURRENT_VERSION: int = 1
const MIN_DECK_SIZE: int = 20
const MAX_DECK_SIZE: int = 25
const MAX_COPIES_PER_CREATURE: int = 2
const MAX_DECK_SLOTS: int = 3
const DEFAULT_ENV_ID: String = "ENV_WRATH_ARENA"
const SUPPORTED_LOCALES: Array[String] = ["ru", "en", "fr"]
const STARTER_CREATURE_IDS: Array[String] = ["CARD_01", "CARD_11", "CARD_12", "CARD_17", "CARD_22"]

const LEGACY_CREATURE_IDS: Dictionary = {
	"Бес": "CARD_01",
	"IMP": "CARD_01",
	"Собиратель": "CARD_17",
	"Купец": "CARD_17",
	"COLLECTOR": "CARD_17",
	"Страж": "CARD_12",
	"GUARD": "CARD_12",
	"Храмовник": "CARD_11",
	"TEMPLAR": "CARD_11",
	"Пожиратель": "CARD_22",
	"DEVOURER": "CARD_22",
	"Берсерк": "CARD_09",
	"BERSERKER": "CARD_09"
}

const LEGACY_ENV_IDS: Dictionary = {
	"Арена Гнева": "ENV_WRATH_ARENA",
	"Жар Крылышек": "ENV_WING_HEAT",
	"ENV_WINGS_HEAT": "ENV_WING_HEAT"
}

var locale: String = "ru"
var owned_creatures: Dictionary = {}
var decks: Array[Dictionary] = []
var active_deck_index: int = 0
var unlocked_env_ids: Array[String] = []
var equipped_env_id: String = DEFAULT_ENV_ID
var defeated_bosses: Array[String] = []
var story_flags: Dictionary = {}
var story_choices: Dictionary = {}
var unlocked_lore_ids: Array[String] = []
var unread_lore_char_ids: Array[String] = []


func _ready() -> void:
	if not load_game():
		reset_to_new_game()
		save_game()
	TranslationServer.set_locale(locale)


func set_locale(new_locale: String) -> void:
	if SUPPORTED_LOCALES.has(new_locale):
		locale = new_locale
		TranslationServer.set_locale(locale)
		save_game()


func ensure_creature_entry(creature_id: String) -> Dictionary:
	if not owned_creatures.has(creature_id):
		var is_starter: bool = get_starter_creature_ids().has(creature_id)
		owned_creatures[creature_id] = {
			"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0
		}
	return owned_creatures[creature_id] as Dictionary


func get_starter_creature_ids() -> Array[String]:
	GameData.ensure_loaded()
	var starters: Array[String] = []
	for cid in STARTER_CREATURE_IDS:
		if GameData.creatures.has(cid):
			starters.append(cid)
	if starters.is_empty():
		for cid in GameData.creatures.keys():
			starters.append(str(cid))
			if starters.size() >= 3:
				break
	return starters


func _resolve_default_env_id() -> String:
	GameData.ensure_loaded()
	if GameData.environments.has(DEFAULT_ENV_ID):
		return DEFAULT_ENV_ID
	if not GameData.environments.is_empty():
		return str(GameData.environments.keys()[0])
	return DEFAULT_ENV_ID


func _normalize_creature_id(raw_id: String) -> String:
	return str(LEGACY_CREATURE_IDS.get(raw_id, raw_id))


func _normalize_env_id(raw_id: String) -> String:
	return str(LEGACY_ENV_IDS.get(raw_id, raw_id))


func _ensure_deck_slots_initialized() -> void:
	GameData.ensure_loaded()
	var starters: Array[String] = get_starter_creature_ids()
	var fallback_copies: Dictionary = {}
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var entry: Dictionary = owned_creatures.get(cid_str, {}) as Dictionary
		var default_c: int = MAX_COPIES_PER_CREATURE if starters.has(cid_str) else 0
		fallback_copies[cid_str] = clampi(int(entry.get("deck_copies", default_c)), 0, MAX_COPIES_PER_CREATURE)

	var normalized: Array[Dictionary] = []
	for i in range(MAX_DECK_SLOTS):
		var src: Dictionary = decks[i] if i < decks.size() else {}
		var slot_name: String = str(src.get("name", "Deck %d" % (i + 1)))
		var src_cards: Dictionary = src.get("cards", {}) as Dictionary if typeof(src.get("cards", {})) == TYPE_DICTIONARY else {}
		var cards_map: Dictionary = {}
		for cid in GameData.creatures.keys():
			var cid_str: String = str(cid)
			if i == 0 and src_cards.is_empty():
				cards_map[cid_str] = int(fallback_copies.get(cid_str, 0))
			else:
				cards_map[cid_str] = clampi(int(src_cards.get(cid_str, 0)), 0, MAX_COPIES_PER_CREATURE)
		normalized.append({
			"name": slot_name,
			"cards": cards_map
		})

	decks = normalized
	active_deck_index = clampi(active_deck_index, 0, MAX_DECK_SLOTS - 1)
	_sync_owned_from_active_deck()


func _sync_owned_from_active_deck() -> void:
	var active_cards: Dictionary = decks[active_deck_index].get("cards", {}) as Dictionary
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var entry: Dictionary = ensure_creature_entry(cid_str)
		entry["deck_copies"] = clampi(int(active_cards.get(cid_str, 0)), 0, MAX_COPIES_PER_CREATURE)


func switch_deck_slot(index: int) -> bool:
	if index < 0 or index >= MAX_DECK_SLOTS:
		return false
	_ensure_deck_slots_initialized()
	active_deck_index = index
	_sync_owned_from_active_deck()
	save_game()
	return true


func reset_to_new_game() -> void:
	GameData.ensure_loaded()
	var starters: Array[String] = get_starter_creature_ids()
	var start_env: String = _resolve_default_env_id()
	owned_creatures.clear()
	decks.clear()
	active_deck_index = 0
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var is_starter: bool = starters.has(cid_str)
		owned_creatures[cid_str] = {
			"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0
		}
	_ensure_deck_slots_initialized()
	unlocked_env_ids = [start_env]
	equipped_env_id = start_env
	defeated_bosses.clear()
	story_flags.clear()
	story_choices.clear()
	unlocked_lore_ids.clear()
	unread_lore_char_ids.clear()


func record_choice(group: String, value: String) -> bool:
	var g: String = group.strip_edges()
	var v: String = value.strip_edges()
	if g == "" or v == "":
		return false
	if story_choices.has(g) and str(story_choices[g]) == v:
		return false
	story_choices[g] = v
	save_game()
	return true


func unlock_lore(lore_id: String, char_id: String) -> bool:
	var lid: String = lore_id.strip_edges()
	var cid: String = char_id.strip_edges()
	if lid == "" or unlocked_lore_ids.has(lid):
		return false
	unlocked_lore_ids.append(lid)
	if cid != "" and not unread_lore_char_ids.has(cid):
		unread_lore_char_ids.append(cid)
	save_game()
	return true


func mark_lore_read(char_id: String) -> void:
	var cid: String = char_id.strip_edges()
	if cid == "" or not unread_lore_char_ids.has(cid):
		return
	unread_lore_char_ids.erase(cid)
	save_game()


func get_deck_copies(creature_id: String) -> int:
	if not owned_creatures.has(creature_id):
		return 0
	var entry: Dictionary = owned_creatures[creature_id]
	return clampi(int(entry.get("deck_copies", 0)), 0, MAX_COPIES_PER_CREATURE)


func get_active_deck_size() -> int:
	var total: int = 0
	for cid in owned_creatures.keys():
		total += get_deck_copies(str(cid))
	return total


func set_deck_copies(creature_id: String, copies: int) -> bool:
	GameData.ensure_loaded()
	if not GameData.creatures.has(creature_id):
		return false
	_ensure_deck_slots_initialized()
	var entry: Dictionary = ensure_creature_entry(creature_id)
	var clamped: int = clampi(copies, 0, MAX_COPIES_PER_CREATURE)
	entry["deck_copies"] = clamped
	var active_cards: Dictionary = decks[active_deck_index].get("cards", {}) as Dictionary
	active_cards[creature_id] = clamped
	save_game()
	return true


func build_player_deck() -> Array[CardDefinition]:
	GameData.ensure_loaded()
	var deck: Array[CardDefinition] = []
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var copies: int = get_deck_copies(cid_str)
		var base_def: CardDefinition = GameData.get_creature(cid_str)
		if base_def == null or copies <= 0:
			continue
		for copy_idx in range(copies):
			if deck.size() >= MAX_DECK_SIZE:
				return deck
			deck.append(_make_custom_card_def(base_def))

	if deck.is_empty():
		var starters: Array[String] = get_starter_creature_ids()
		for cid in starters:
			var base_def: CardDefinition = GameData.get_creature(cid)
			if base_def == null:
				continue
			for copy_idx in range(MAX_COPIES_PER_CREATURE):
				if deck.size() >= MAX_DECK_SIZE:
					return deck
				deck.append(_make_custom_card_def(base_def))
	return deck


func _make_custom_card_def(base_def: CardDefinition) -> CardDefinition:
	var custom_def := CardDefinition.new()
	custom_def.id = base_def.id
	custom_def.name_key = base_def.name_key
	custom_def.desc_key = base_def.desc_key
	custom_def.school = base_def.school
	custom_def.mana_cost = base_def.mana_cost
	custom_def.attack = base_def.attack
	custom_def.health = base_def.health
	custom_def.tags = base_def.tags.duplicate()
	custom_def.default_spell_id = base_def.default_spell_id
	custom_def.ability_ids = base_def.ability_ids.duplicate()
	custom_def.art_path = base_def.art_path
	return custom_def


func snapshot() -> Dictionary:
	_ensure_deck_slots_initialized()
	return {
		"save_version": CURRENT_VERSION,
		"locale": locale,
		"owned_creatures": owned_creatures.duplicate(true),
		"decks": decks.duplicate(true),
		"active_deck_index": active_deck_index,
		"unlocked_env_ids": unlocked_env_ids.duplicate(),
		"equipped_env_id": equipped_env_id,
		"defeated_bosses": defeated_bosses.duplicate(),
		"story_flags": story_flags.duplicate(true),
		"story_choices": story_choices.duplicate(true),
		"unlocked_lore_ids": unlocked_lore_ids.duplicate(),
		"unread_lore_char_ids": unread_lore_char_ids.duplicate()
	}


func restore(data: Dictionary) -> bool:
	var version: int = int(data.get("save_version", 0))
	if version != CURRENT_VERSION:
		return false

	GameData.ensure_loaded()
	var starters: Array[String] = get_starter_creature_ids()
	var fallback_env: String = _resolve_default_env_id()

	var saved_locale: String = str(data.get("locale", "ru"))
	locale = saved_locale if SUPPORTED_LOCALES.has(saved_locale) else "ru"

	var raw_equipped_env: String = _normalize_env_id(str(data.get("equipped_env_id", fallback_env)))
	equipped_env_id = raw_equipped_env if GameData.environments.has(raw_equipped_env) else fallback_env

	unlocked_env_ids.clear()
	for eid in data.get("unlocked_env_ids", [fallback_env]):
		var eid_str: String = _normalize_env_id(str(eid))
		if GameData.environments.has(eid_str) and not unlocked_env_ids.has(eid_str):
			unlocked_env_ids.append(eid_str)
	if unlocked_env_ids.is_empty():
		unlocked_env_ids.append(fallback_env)

	defeated_bosses.clear()
	for bid in data.get("defeated_bosses", []):
		defeated_bosses.append(str(bid))
	story_flags = data.get("story_flags", {}).duplicate(true)

	story_choices.clear()
	var raw_choices: Variant = data.get("story_choices", {})
	if typeof(raw_choices) == TYPE_DICTIONARY:
		var choices_dict: Dictionary = raw_choices as Dictionary
		for ck in choices_dict.keys():
			var ck_str: String = str(ck)
			if ck_str != "":
				story_choices[ck_str] = str(choices_dict[ck])

	unlocked_lore_ids.clear()
	var raw_lore: Variant = data.get("unlocked_lore_ids", [])
	if typeof(raw_lore) == TYPE_ARRAY:
		for lid in raw_lore as Array:
			var lid_str: String = str(lid)
			if lid_str != "" and not unlocked_lore_ids.has(lid_str):
				unlocked_lore_ids.append(lid_str)

	unread_lore_char_ids.clear()
	var raw_unread: Variant = data.get("unread_lore_char_ids", [])
	if typeof(raw_unread) == TYPE_ARRAY:
		for chid in raw_unread as Array:
			var chid_str: String = str(chid)
			if chid_str != "" and not unread_lore_char_ids.has(chid_str):
				unread_lore_char_ids.append(chid_str)

	owned_creatures.clear()
	var raw_creatures: Dictionary = data.get("owned_creatures", {})
	for cid in raw_creatures.keys():
		var raw_cid_str: String = str(cid)
		var cid_str: String = _normalize_creature_id(raw_cid_str)
		if not GameData.creatures.has(cid_str):
			continue
		if raw_cid_str != cid_str and owned_creatures.has(cid_str):
			continue
		var e: Dictionary = raw_creatures[cid]
		var default_copies: int = MAX_COPIES_PER_CREATURE if starters.has(cid_str) else 0
		owned_creatures[cid_str] = {
			"deck_copies": clampi(int(e.get("deck_copies", default_copies)), 0, MAX_COPIES_PER_CREATURE)
		}

	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		if not owned_creatures.has(cid_str):
			var is_starter: bool = starters.has(cid_str)
			owned_creatures[cid_str] = {
				"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0
			}

	decks.clear()
	var raw_decks: Variant = data.get("decks", [])
	if typeof(raw_decks) == TYPE_ARRAY:
		for d_item in raw_decks as Array:
			if typeof(d_item) != TYPE_DICTIONARY:
				continue
			var d_dict: Dictionary = d_item as Dictionary
			var d_name: String = str(d_dict.get("name", "Deck"))
			var raw_cards: Variant = d_dict.get("cards", {})
			var clean_cards: Dictionary = {}
			if typeof(raw_cards) == TYPE_DICTIONARY:
				var c_dict: Dictionary = raw_cards as Dictionary
				for cid in c_dict.keys():
					var norm_cid: String = _normalize_creature_id(str(cid))
					if GameData.creatures.has(norm_cid):
						clean_cards[norm_cid] = clampi(int(c_dict[cid]), 0, MAX_COPIES_PER_CREATURE)
			decks.append({
				"name": d_name,
				"cards": clean_cards
			})

	active_deck_index = clampi(int(data.get("active_deck_index", 0)), 0, MAX_DECK_SLOTS - 1)
	_ensure_deck_slots_initialized()
	return true


func _replace_file_safe(abs_from: String, abs_to: String) -> Error:
	var err: Error = DirAccess.rename_absolute(abs_from, abs_to)
	if err == OK:
		return OK
	var copy_err: Error = DirAccess.copy_absolute(abs_from, abs_to)
	if copy_err != OK:
		return copy_err
	var rm_err: Error = DirAccess.remove_absolute(abs_from)
	if rm_err != OK:
		push_warning("SaveManager: copied '%s' to '%s', but failed to remove source (%d)" % [abs_from, abs_to, rm_err])
	return OK


func save_game() -> bool:
	var text: String = JSON.stringify(snapshot(), "\t")
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: failed to open tmp file (%d)" % FileAccess.get_open_error())
		return false
	f.store_string(text)
	f.close()

	var verify_text: String = FileAccess.get_file_as_string(TMP_PATH)
	var json := JSON.new()
	if json.parse(verify_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("SaveManager: tmp file verification failed")
		return false

	var abs_save: String = ProjectSettings.globalize_path(SAVE_PATH)
	var abs_tmp: String = ProjectSettings.globalize_path(TMP_PATH)
	var abs_bak: String = ProjectSettings.globalize_path(BAK_PATH)

	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BAK_PATH):
			var rm_err: Error = DirAccess.remove_absolute(abs_bak)
			if rm_err != OK:
				push_warning("SaveManager: failed to remove old backup (%d)" % rm_err)
				return false
		var bak_err: Error = _replace_file_safe(abs_save, abs_bak)
		if bak_err != OK:
			push_warning("SaveManager: failed to rotate save to backup (%d)" % bak_err)
			return false

	var move_err: Error = _replace_file_safe(abs_tmp, abs_save)
	if move_err != OK:
		push_warning("SaveManager: failed to commit tmp save (%d)" % move_err)
		if not FileAccess.file_exists(SAVE_PATH) and FileAccess.file_exists(BAK_PATH):
			var rollback_err: Error = _replace_file_safe(abs_bak, abs_save)
			if rollback_err != OK:
				push_warning("SaveManager: failed to rollback backup save (%d)" % rollback_err)
		return false
	return true


func _try_load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text: String = FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false
	return restore(json.data as Dictionary)


func load_game() -> bool:
	if _try_load_file(SAVE_PATH):
		return true
	if _try_load_file(BAK_PATH):
		save_game()
		return true
	return false
