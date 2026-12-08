extends Node

const SAVE_PATH: String = "user://savegame.json"
const TMP_PATH: String = "user://savegame.tmp"
const BAK_PATH: String = "user://savegame.bak"
const CURRENT_VERSION: int = 1
const MAX_DECK_SIZE: int = 25
const STARTER_CREATURE_IDS: Array[String] = ["IMP", "COLLECTOR", "GUARD", "TEMPLAR", "DEVOURER"]
const DEFAULT_ENV_ID: String = "ENV_WRATH_ARENA"

const LEGACY_CREATURE_MAP: Dictionary = {
	"Бес": "IMP",
	"Собиратель": "COLLECTOR",
	"Страж": "GUARD",
	"Храмовник": "TEMPLAR",
	"Пожиратель": "DEVOURER",
	"Берсерк": "BERSERKER"
}

const LEGACY_ENV_MAP: Dictionary = {
	"Арена Гнева": "ENV_WRATH_ARENA",
	"Жар Крылышек": "ENV_WING_HEAT",
	"ENV_WINGS_HEAT": "ENV_WING_HEAT"
}

var gold: int = 100
var owned_creatures: Dictionary = {}
var unlocked_env_ids: Array[String] = []
var equipped_env_id: String = DEFAULT_ENV_ID
var defeated_bosses: Array[String] = []
var story_flags: Dictionary = {}


func _ready() -> void:
	if not load_game():
		reset_to_new_game()
		save_game()


func _normalize_creature_id(raw_id: String) -> String:
	return str(LEGACY_CREATURE_MAP.get(raw_id, raw_id))


func _normalize_env_id(raw_id: String) -> String:
	return str(LEGACY_ENV_MAP.get(raw_id, raw_id))


func reset_to_new_game() -> void:
	GameData.ensure_loaded()
	gold = 100
	owned_creatures.clear()
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var def: CardDefinition = GameData.creatures[cid]
		var unlocked_sp: Array[String] = []
		if def.default_spell_id != "":
			unlocked_sp.append(def.default_spell_id)
		owned_creatures[cid_str] = {
			"unlocked": STARTER_CREATURE_IDS.has(cid_str),
			"equipped_spell_id": def.default_spell_id,
			"unlocked_spells": unlocked_sp,
			"spell_level": 1
		}
	unlocked_env_ids = [DEFAULT_ENV_ID]
	equipped_env_id = DEFAULT_ENV_ID
	defeated_bosses.clear()
	story_flags.clear()
	
func build_player_deck() -> Array[CardDefinition]:
	GameData.ensure_loaded()
	var deck: Array[CardDefinition] = []
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var entry: Dictionary = owned_creatures.get(cid_str, {})
		if not bool(entry.get("unlocked", false)):
			continue
		var def: CardDefinition = GameData.get_creature(cid_str)
		if def == null:
			continue
		for i in range(2):
			if deck.size() < MAX_DECK_SIZE:
				deck.append(def)
	if deck.is_empty():
		for starter_id in STARTER_CREATURE_IDS:
			var def: CardDefinition = GameData.get_creature(starter_id)
			if def != null:
				for i in range(2):
					if deck.size() < MAX_DECK_SIZE:
						deck.append(def)
	return deck


func snapshot() -> Dictionary:
	return {
		"save_version": CURRENT_VERSION,
		"gold": gold,
		"owned_creatures": owned_creatures.duplicate(true),
		"unlocked_env_ids": unlocked_env_ids.duplicate(),
		"equipped_env_id": equipped_env_id,
		"defeated_bosses": defeated_bosses.duplicate(),
		"story_flags": story_flags.duplicate(true)
	}


func restore(data: Dictionary) -> bool:
	var version: int = int(data.get("save_version", 0))
	if version != CURRENT_VERSION:
		return false

	GameData.ensure_loaded()
	gold = int(data.get("gold", 100))

	var norm_equipped: String = _normalize_env_id(str(data.get("equipped_env_id", DEFAULT_ENV_ID)))
	equipped_env_id = norm_equipped if norm_equipped != "" else DEFAULT_ENV_ID

	unlocked_env_ids.clear()
	for eid in data.get("unlocked_env_ids", [DEFAULT_ENV_ID]):
		var norm_eid: String = _normalize_env_id(str(eid))
		if norm_eid != "" and not unlocked_env_ids.has(norm_eid):
			unlocked_env_ids.append(norm_eid)
	if unlocked_env_ids.is_empty():
		unlocked_env_ids.append(DEFAULT_ENV_ID)

	defeated_bosses.clear()
	for bid in data.get("defeated_bosses", []):
		defeated_bosses.append(str(bid))
	story_flags = data.get("story_flags", {}).duplicate(true)

	owned_creatures.clear()
	var raw_creatures: Dictionary = data.get("owned_creatures", {})
	for cid in raw_creatures.keys():
		var norm_cid: String = _normalize_creature_id(str(cid))
		var e: Dictionary = raw_creatures[cid]
		var sp_list: Array[String] = []
		for sid in e.get("unlocked_spells", []):
			var sid_str: String = str(sid)
			if not sp_list.has(sid_str):
				sp_list.append(sid_str)
		var existing: Dictionary = owned_creatures.get(norm_cid, {})
		var merged_unlocked: bool = bool(existing.get("unlocked", false)) or bool(e.get("unlocked", false))
		var eq_spell: String = str(e.get("equipped_spell_id", ""))
		if eq_spell == "" and existing.has("equipped_spell_id"):
			eq_spell = str(existing["equipped_spell_id"])
		owned_creatures[norm_cid] = {
			"unlocked": merged_unlocked,
			"equipped_spell_id": eq_spell,
			"unlocked_spells": sp_list,
			"spell_level": maxi(int(existing.get("spell_level", 1)), int(e.get("spell_level", 1)))
		}

	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		if not owned_creatures.has(cid_str):
			var def: CardDefinition = GameData.creatures[cid]
			var unlocked_sp: Array[String] = []
			if def.default_spell_id != "":
				unlocked_sp.append(def.default_spell_id)
			owned_creatures[cid_str] = {
				"unlocked": STARTER_CREATURE_IDS.has(cid_str),
				"equipped_spell_id": def.default_spell_id,
				"unlocked_spells": unlocked_sp,
				"spell_level": 1
			}
		else:
			var def: CardDefinition = GameData.creatures[cid]
			var entry: Dictionary = owned_creatures[cid_str]
			if str(entry.get("equipped_spell_id", "")) == "":
				entry["equipped_spell_id"] = def.default_spell_id
			var u_list: Array = entry.get("unlocked_spells", [])
			if def.default_spell_id != "" and not u_list.has(def.default_spell_id):
				u_list.append(def.default_spell_id)
			entry["unlocked_spells"] = u_list
			entry["spell_level"] = maxi(1, int(entry.get("spell_level", 1)))
	return true


func save_game() -> bool:
	var text: String = JSON.stringify(snapshot(), "\t")
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()

	var verify_text: String = FileAccess.get_file_as_string(TMP_PATH)
	var json := JSON.new()
	if json.parse(verify_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false

	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BAK_PATH):
			DirAccess.remove_absolute(BAK_PATH)
		DirAccess.rename_absolute(SAVE_PATH, BAK_PATH)
	DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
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
