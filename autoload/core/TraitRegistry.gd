class_name TraitRegistry
extends RefCounted

const TRAITS: Dictionary = {
	"taunt": {
		"short_key": "TAG_SHORT_TAUNT",
		"name_key": "TAG_TAUNT",
		"desc_key": "TAG_DESC_TAUNT",
		"param": 0
	},
	"divine_shield": {
		"short_key": "TAG_SHORT_SHIELD",
		"name_key": "TAG_DIVINE_SHIELD",
		"desc_key": "TAG_DESC_DIVINE_SHIELD",
		"param": 0
	},
	"lifesteal": {
		"short_key": "TAG_SHORT_LIFESTEAL",
		"name_key": "TAG_LIFESTEAL",
		"desc_key": "TAG_DESC_LIFESTEAL",
		"param": 0
	},
	"spell_lifesteal": {
		"short_key": "TAG_SHORT_SPELL_LIFESTEAL",
		"name_key": "TAG_SPELL_LIFESTEAL",
		"desc_key": "TAG_DESC_SPELL_LIFESTEAL",
		"param": 0
	},
	"deathrattle_draw": {
		"short_key": "TAG_SHORT_DEATHRATTLE",
		"name_key": "TAG_DEATHRATTLE_DRAW",
		"desc_key": "TAG_DESC_DEATHRATTLE_DRAW",
		"param": 1
	},
	"poisonous": {
		"short_key": "TAG_SHORT_POISONOUS",
		"name_key": "TAG_POISONOUS",
		"desc_key": "TAG_DESC_POISONOUS",
		"param": 0
	},
	"spell_poisonous": {
		"short_key": "TAG_SHORT_SPELL_POISONOUS",
		"name_key": "TAG_SPELL_POISONOUS",
		"desc_key": "TAG_DESC_SPELL_POISONOUS",
		"param": 0
	},
	"rush": {
		"short_key": "TAG_SHORT_RUSH",
		"name_key": "TAG_RUSH",
		"desc_key": "TAG_DESC_RUSH",
		"param": 0
	},
	"charge": {
		"short_key": "TAG_SHORT_CHARGE",
		"name_key": "TAG_CHARGE",
		"desc_key": "TAG_DESC_CHARGE",
		"param": 0
	},
	"spell_rush": {
		"short_key": "TAG_SHORT_SPELL_RUSH",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_SPELL_RUSH",
		"param": 0
	},
	"windfury": {
		"short_key": "TAG_SHORT_WINDFURY",
		"name_key": "TAG_WINDFURY",
		"desc_key": "TAG_DESC_WINDFURY",
		"param": 2
	},
	"stealth": {
		"short_key": "TAG_SHORT_STEALTH",
		"name_key": "TAG_STEALTH",
		"desc_key": "TAG_DESC_STEALTH",
		"param": 0
	},
	"reborn": {
		"short_key": "TAG_SHORT_REBORN",
		"name_key": "TAG_REBORN",
		"desc_key": "TAG_DESC_REBORN",
		"param": 0
	},
	"elusive": {
		"short_key": "TAG_SHORT_ELUSIVE",
		"name_key": "TAG_ELUSIVE",
		"desc_key": "TAG_DESC_ELUSIVE",
		"param": 0
	},
	"cleave": {
		"short_key": "TAG_SHORT_CLEAVE",
		"name_key": "TAG_CLEAVE",
		"desc_key": "TAG_DESC_CLEAVE",
		"param": 0
	},
	"frenzy": {
		"short_key": "TAG_SHORT_FRENZY",
		"name_key": "TAG_FRENZY",
		"desc_key": "TAG_DESC_FRENZY",
		"param": 2
	},
	"overheal": {
		"short_key": "TAG_SHORT_OVERHEAL",
		"name_key": "TAG_OVERHEAL",
		"desc_key": "TAG_DESC_OVERHEAL",
		"param": 1
	},
	"overkill": {
		"short_key": "TAG_SHORT_OVERKILL",
		"name_key": "TAG_OVERKILL",
		"desc_key": "TAG_DESC_OVERKILL",
		"param": 0
	},
	"honorable_kill": {
		"short_key": "TAG_SHORT_HONORABLE_KILL",
		"name_key": "TAG_HONORABLE_KILL",
		"desc_key": "TAG_DESC_HONORABLE_KILL",
		"param": 1
	},
	"dormant_2": {
		"short_key": "TAG_SHORT_DORMANT",
		"name_key": "TAG_DORMANT",
		"desc_key": "TAG_DESC_DORMANT",
		"param": 2
	},
	"combo": {
		"short_key": "TAG_SHORT_COMBO",
		"name_key": "TAG_COMBO",
		"desc_key": "TAG_DESC_COMBO",
		"param": 1
	},
	"finale": {
		"short_key": "TAG_SHORT_FINALE",
		"name_key": "TAG_FINALE",
		"desc_key": "TAG_DESC_FINALE",
		"param": 1
	},
	"overload_1": {
		"short_key": "TAG_SHORT_OVERLOAD",
		"name_key": "TAG_OVERLOAD",
		"desc_key": "TAG_DESC_OVERLOAD",
		"param": 1
	},
	"manathirst_4": {
		"short_key": "TAG_SHORT_MANATHIRST",
		"name_key": "TAG_MANATHIRST",
		"desc_key": "TAG_DESC_MANATHIRST",
		"param": 4
	},
	"infuse_2": {
		"short_key": "TAG_SHORT_INFUSE",
		"name_key": "TAG_INFUSE",
		"desc_key": "TAG_DESC_INFUSE",
		"param": 2
	},
	"corrupt": {
		"short_key": "TAG_SHORT_CORRUPT",
		"name_key": "TAG_CORRUPT",
		"desc_key": "TAG_DESC_CORRUPT",
		"param": 1
	},
	"magnetic": {
		"short_key": "TAG_SHORT_MAGNETIC",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_MAGNETIC",
		"param": 1
	}
}


static func get_trait_info(trait_id: String) -> Dictionary:
	if TRAITS.has(trait_id):
		return TRAITS[trait_id]
	var base_prefix: String = _extract_prefix(trait_id)
	for key in TRAITS.keys():
		var key_str: String = str(key)
		if key_str == base_prefix or key_str.begins_with(base_prefix + "_"):
			return TRAITS[key_str]
	return {}


static func get_short_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("short_key", ""))


static func get_name_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("name_key", ""))


static func get_desc_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("desc_key", ""))


static func get_trait_param(trait_id: String) -> int:
	var parts: PackedStringArray = trait_id.split("_")
	if parts.size() >= 2 and parts[parts.size() - 1].is_valid_int():
		return int(parts[parts.size() - 1])
	var info: Dictionary = get_trait_info(trait_id)
	return int(info.get("param", 0))


static func has_family(tags: Array[String], family_prefix: String) -> bool:
	for t in tags:
		if t == family_prefix or t.begins_with(family_prefix + "_"):
			return true
	return false


static func get_family_param(tags: Array[String], family_prefix: String) -> int:
	for t in tags:
		if t == family_prefix or t.begins_with(family_prefix + "_"):
			return get_trait_param(t)
	return 0


static func format_short_badges(tags: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for t in tags:
		var sk: String = get_short_key(t)
		if sk != "":
			var translated: String = TranslationServer.translate(sk)
			result.append(translated if translated != sk else t)
		else:
			result.append(t)
	return result


static func format_full_descriptions(tags: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for t in tags:
		var dk: String = get_desc_key(t)
		if dk != "":
			var translated: String = TranslationServer.translate(dk)
			result.append(translated if translated != dk else t)
		else:
			result.append(t)
	return result


static func _extract_prefix(trait_id: String) -> String:
	var idx: int = trait_id.rfind("_")
	if idx > 0 and trait_id.substr(idx + 1).is_valid_int():
		return trait_id.substr(0, idx)
	return trait_id
