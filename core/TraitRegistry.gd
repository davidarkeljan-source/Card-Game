class_name TraitRegistry
extends RefCounted

const TRAITS: Dictionary = {
	"taunt": {
		"short_key": "TAG_SHORT_TAUNT",
		"card_key": "TAG_CARD_TAUNT",
		"name_key": "TAG_TAUNT",
		"desc_key": "TAG_DESC_TAUNT",
		"param": 0,
		"is_bonus": true
	},
	"divine_shield": {
		"short_key": "TAG_SHORT_SHIELD",
		"card_key": "TAG_CARD_SHIELD",
		"name_key": "TAG_DIVINE_SHIELD",
		"desc_key": "TAG_DESC_DIVINE_SHIELD",
		"param": 0,
		"is_bonus": true
	},
	"lifesteal": {
		"short_key": "TAG_SHORT_LIFESTEAL",
		"card_key": "TAG_CARD_LIFESTEAL",
		"name_key": "TAG_LIFESTEAL",
		"desc_key": "TAG_DESC_LIFESTEAL",
		"param": 0,
		"is_bonus": true
	},
	"spell_lifesteal": {
		"short_key": "TAG_SHORT_SPELL_LIFESTEAL",
		"card_key": "TAG_CARD_SPELL_LIFESTEAL",
		"name_key": "TAG_SPELL_LIFESTEAL",
		"desc_key": "TAG_DESC_SPELL_LIFESTEAL",
		"param": 0,
		"is_bonus": true
	},
	"deathrattle_draw": {
		"short_key": "TAG_SHORT_DEATHRATTLE",
		"card_key": "TAG_CARD_DEATHRATTLE",
		"name_key": "TAG_DEATHRATTLE_DRAW",
		"desc_key": "TAG_DESC_DEATHRATTLE_DRAW",
		"param": 1,
		"is_bonus": false
	},
	"death_buff": {
		"short_key": "TAG_SHORT_DEATH_BUFF",
		"card_key": "TAG_CARD_DEATH_BUFF",
		"name_key": "TAG_DEATHRATTLE_DRAW",
		"desc_key": "TAG_DESC_DEATH_BUFF",
		"param": 1,
		"is_bonus": false
	},
	"poisonous": {
		"short_key": "TAG_SHORT_POISON",
		"card_key": "TAG_CARD_POISON",
		"name_key": "TAG_POISONOUS",
		"desc_key": "TAG_DESC_POISON",
		"param": 0,
		"is_bonus": true
	},
	"spell_poisonous": {
		"short_key": "TAG_SHORT_SPELL_POISONOUS",
		"card_key": "TAG_CARD_SPELL_POISONOUS",
		"name_key": "TAG_SPELL_POISONOUS",
		"desc_key": "TAG_DESC_SPELL_POISONOUS",
		"param": 0,
		"is_bonus": true
	},
	"rush": {
		"short_key": "TAG_SHORT_RUSH_ATK",
		"card_key": "TAG_CARD_RUSH_ATK",
		"name_key": "TAG_RUSH",
		"desc_key": "TAG_DESC_RUSH_ATK",
		"param": 0,
		"is_bonus": true
	},
	"rush_attack": {
		"short_key": "TAG_SHORT_RUSH_ATK",
		"card_key": "TAG_CARD_RUSH_ATK",
		"name_key": "TAG_RUSH",
		"desc_key": "TAG_DESC_RUSH_ATK",
		"param": 0,
		"is_bonus": true
	},
	"charge": {
		"short_key": "TAG_SHORT_CHARGE",
		"card_key": "TAG_CARD_CHARGE",
		"name_key": "TAG_CHARGE",
		"desc_key": "TAG_DESC_CHARGE",
		"param": 0,
		"is_bonus": true
	},
	"spell_rush": {
		"short_key": "TAG_SHORT_RUSH_SPELL",
		"card_key": "TAG_CARD_RUSH_SPELL",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_RUSH_SPELL",
		"param": 0,
		"is_bonus": true
	},
	"rush_spell": {
		"short_key": "TAG_SHORT_RUSH_SPELL",
		"card_key": "TAG_CARD_RUSH_SPELL",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_RUSH_SPELL",
		"param": 0,
		"is_bonus": true
	},
	"quickcast": {
		"short_key": "TAG_SHORT_RUSH_SPELL",
		"card_key": "TAG_CARD_RUSH_SPELL",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_RUSH_SPELL",
		"param": 0,
		"is_bonus": true
	},
	"windfury": {
		"short_key": "TAG_SHORT_WINDFURY",
		"card_key": "TAG_CARD_WINDFURY",
		"name_key": "TAG_WINDFURY",
		"desc_key": "TAG_DESC_WINDFURY",
		"param": 2,
		"is_bonus": true
	},
	"stealth": {
		"short_key": "TAG_SHORT_STEALTH",
		"card_key": "TAG_CARD_STEALTH",
		"name_key": "TAG_STEALTH",
		"desc_key": "TAG_DESC_STEALTH",
		"param": 0,
		"is_bonus": true
	},
	"reborn": {
		"short_key": "TAG_SHORT_REBORN",
		"card_key": "TAG_CARD_REBORN",
		"name_key": "TAG_REBORN",
		"desc_key": "TAG_DESC_REBORN",
		"param": 0,
		"is_bonus": true
	},
	"phoenix_rebirth": {
		"short_key": "TAG_SHORT_PHOENIX",
		"card_key": "TAG_CARD_PHOENIX",
		"name_key": "TAG_REBORN",
		"desc_key": "TAG_DESC_PHOENIX",
		"param": 0,
		"is_bonus": false
	},
	"elusive": {
		"short_key": "TAG_SHORT_ELUSIVE",
		"card_key": "TAG_CARD_ELUSIVE",
		"name_key": "TAG_ELUSIVE",
		"desc_key": "TAG_DESC_ELUSIVE",
		"param": 0,
		"is_bonus": true
	},
	"cleave": {
		"short_key": "TAG_SHORT_CLEAVE",
		"card_key": "TAG_CARD_CLEAVE",
		"name_key": "TAG_CLEAVE",
		"desc_key": "TAG_DESC_CLEAVE",
		"param": 0,
		"is_bonus": true
	},
	"adj_buff": {
		"short_key": "TAG_SHORT_ADJ_BUFF",
		"card_key": "TAG_CARD_ADJ_BUFF",
		"name_key": "TAG_CLEAVE",
		"desc_key": "TAG_DESC_ADJ_BUFF",
		"param": 1,
		"is_bonus": false
	},
	"enrage": {
		"short_key": "TAG_SHORT_ENRAGE",
		"card_key": "TAG_CARD_ENRAGE",
		"name_key": "TAG_FRENZY",
		"desc_key": "TAG_DESC_ENRAGE",
		"param": 1,
		"is_bonus": false
	},
	"frenzy": {
		"short_key": "TAG_SHORT_FRENZY",
		"card_key": "TAG_CARD_FRENZY",
		"name_key": "TAG_FRENZY",
		"desc_key": "TAG_DESC_FRENZY",
		"param": 2,
		"is_bonus": false
	},
	"overheal": {
		"short_key": "TAG_SHORT_OVERHEAL",
		"card_key": "TAG_CARD_OVERHEAL",
		"name_key": "TAG_OVERHEAL",
		"desc_key": "TAG_DESC_OVERHEAL",
		"param": 1,
		"is_bonus": false
	},
	"overkill": {
		"short_key": "TAG_SHORT_OVERKILL",
		"card_key": "TAG_CARD_OVERKILL",
		"name_key": "TAG_OVERKILL",
		"desc_key": "TAG_DESC_OVERKILL",
		"param": 0,
		"is_bonus": false
	},
	"honorable_kill": {
		"short_key": "TAG_SHORT_HONORABLE",
		"card_key": "TAG_CARD_HONORABLE",
		"name_key": "TAG_HONORABLE_KILL",
		"desc_key": "TAG_DESC_HONORABLE",
		"param": 1,
		"is_bonus": false
	},
	"dormant": {
		"short_key": "TAG_SHORT_DORMANT",
		"card_key": "TAG_CARD_DORMANT",
		"name_key": "TAG_DORMANT",
		"desc_key": "TAG_DESC_DORMANT",
		"param": 2,
		"is_bonus": false
	},
	"combo": {
		"short_key": "TAG_SHORT_COMBO",
		"card_key": "TAG_CARD_COMBO",
		"name_key": "TAG_COMBO",
		"desc_key": "TAG_DESC_COMBO",
		"param": 1,
		"is_bonus": false
	},
	"finale": {
		"short_key": "TAG_SHORT_FINALE",
		"card_key": "TAG_CARD_FINALE",
		"name_key": "TAG_FINALE",
		"desc_key": "TAG_DESC_FINALE",
		"param": 1,
		"is_bonus": false
	},
	"overload": {
		"short_key": "TAG_SHORT_OVERLOAD",
		"card_key": "TAG_CARD_OVERLOAD",
		"name_key": "TAG_OVERLOAD",
		"desc_key": "TAG_DESC_OVERLOAD",
		"param": 1,
		"is_bonus": false
	},
	"unlock_mana": {
		"short_key": "TAG_SHORT_UNLOCK_MANA",
		"card_key": "TAG_CARD_UNLOCK_MANA",
		"name_key": "TAG_OVERLOAD",
		"desc_key": "TAG_DESC_UNLOCK_MANA",
		"param": 0,
		"is_bonus": false
	},
	"invest": {
		"short_key": "TAG_SHORT_INVEST",
		"card_key": "TAG_CARD_INVEST",
		"name_key": "TAG_MANATHIRST",
		"desc_key": "TAG_DESC_INVEST",
		"param": 1,
		"is_bonus": false
	},
	"future_mana": {
		"short_key": "TAG_SHORT_INVEST",
		"card_key": "TAG_CARD_INVEST",
		"name_key": "TAG_MANATHIRST",
		"desc_key": "TAG_DESC_INVEST",
		"param": 1,
		"is_bonus": false
	},
	"manathirst": {
		"short_key": "TAG_SHORT_MANATHIRST",
		"card_key": "TAG_CARD_MANATHIRST",
		"name_key": "TAG_MANATHIRST",
		"desc_key": "TAG_DESC_MANATHIRST",
		"param": 4,
		"is_bonus": false
	},
	"infuse": {
		"short_key": "TAG_SHORT_INFUSE",
		"card_key": "TAG_CARD_INFUSE",
		"name_key": "TAG_INFUSE",
		"desc_key": "TAG_DESC_INFUSE",
		"param": 2,
		"is_bonus": false
	},
	"corrupt": {
		"short_key": "TAG_SHORT_CORRUPT",
		"card_key": "TAG_CARD_CORRUPT",
		"name_key": "TAG_CORRUPT",
		"desc_key": "TAG_DESC_CORRUPT",
		"param": 1,
		"is_bonus": false
	},
	"magnetic": {
		"short_key": "TAG_SHORT_ABSORB",
		"card_key": "TAG_CARD_ABSORB",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_ABSORB",
		"param": 1,
		"is_bonus": false
	},
	"absorb": {
		"short_key": "TAG_SHORT_ABSORB",
		"card_key": "TAG_CARD_ABSORB",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_ABSORB",
		"param": 1,
		"is_bonus": false
	},
	"stat_swap": {
		"short_key": "TAG_SHORT_STAT_SWAP",
		"card_key": "TAG_CARD_STAT_SWAP",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_STAT_SWAP",
		"param": 0,
		"is_bonus": false
	},
	"mirror": {
		"short_key": "TAG_SHORT_MIRROR",
		"card_key": "TAG_CARD_MIRROR",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_MIRROR",
		"param": 0,
		"is_bonus": false
	},
	"sacrifice": {
		"short_key": "TAG_SHORT_SACRIFICE",
		"card_key": "TAG_CARD_SACRIFICE",
		"name_key": "TAG_INFUSE",
		"desc_key": "TAG_DESC_SACRIFICE",
		"param": 0,
		"is_bonus": false
	},
	"devour": {
		"short_key": "TAG_SHORT_DEVOUR",
		"card_key": "TAG_CARD_DEVOUR",
		"name_key": "TAG_INFUSE",
		"desc_key": "TAG_DESC_DEVOUR",
		"param": 0,
		"is_bonus": false
	},
	"lucifer_pride": {
		"short_key": "TAG_SHORT_LUCIFER",
		"card_key": "TAG_CARD_LUCIFER",
		"name_key": "TAG_CORRUPT",
		"desc_key": "TAG_DESC_LUCIFER",
		"param": 0,
		"is_bonus": false
	},
	"fire_mage_charge": {
		"short_key": "TAG_SHORT_FIRE_MAGE",
		"card_key": "TAG_CARD_FIRE_MAGE",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_FIRE_MAGE",
		"param": 0,
		"is_bonus": false
	},
	"abyssal_curse": {
		"short_key": "TAG_SHORT_CURSE",
		"card_key": "TAG_CARD_CURSE",
		"name_key": "TAG_CORRUPT",
		"desc_key": "TAG_DESC_CURSE",
		"param": 2,
		"is_bonus": false
	},
	"cast_when_drawn": {
		"short_key": "TAG_SHORT_TRAP",
		"card_key": "TAG_CARD_TRAP",
		"name_key": "TAG_DEATHRATTLE_DRAW",
		"desc_key": "TAG_DESC_TRAP",
		"param": 0,
		"is_bonus": false
	}
}


static func get_trait_info(trait_id: String) -> Dictionary:
	var normalized: String = _normalize_id(trait_id)
	if TRAITS.has(normalized):
		return TRAITS[normalized]
	var base_prefix: String = _extract_prefix(normalized)
	if TRAITS.has(base_prefix):
		return TRAITS[base_prefix]
	for key in TRAITS.keys():
		var key_str: String = str(key)
		if key_str == base_prefix or key_str.begins_with(base_prefix + "_"):
			return TRAITS[key_str]
	return {}


static func is_bonus_trait(trait_id: String) -> bool:
	var info: Dictionary = get_trait_info(trait_id)
	return bool(info.get("is_bonus", false))


static func get_short_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("short_key", ""))


static func get_card_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("card_key", ""))


static func get_name_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("name_key", ""))


static func get_desc_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("desc_key", ""))


static func get_trait_param(trait_id: String) -> int:
	if trait_id.contains(":"):
		var colon_val: String = trait_id.get_slice(":", 1)
		if colon_val.is_valid_int():
			return int(colon_val)
	var parts: PackedStringArray = trait_id.split("_")
	if parts.size() >= 2 and parts[parts.size() - 1].is_valid_int():
		return int(parts[parts.size() - 1])
	var info: Dictionary = get_trait_info(trait_id)
	return int(info.get("param", 0))


static func has_family(tags: Array[String], family_prefix: String) -> bool:
	for t in tags:
		var norm: String = _normalize_id(t)
		if norm == family_prefix or norm.begins_with(family_prefix + "_"):
			return true
	return false


static func get_family_param(tags: Array[String], family_prefix: String) -> int:
	for t in tags:
		var norm: String = _normalize_id(t)
		if norm == family_prefix or norm.begins_with(family_prefix + "_"):
			return get_trait_param(t)
	return 0


static func collect_def_tags(def: CardDefinition) -> Array[String]:
	var result: Array[String] = []
	if def == null:
		return result
	for raw in def.tags:
		var t: String = str(raw).strip_edges()
		if t != "" and not result.has(t):
			result.append(t)
	return result


static func collect_unit_tags(inst: CardInstance) -> Array[String]:
	var raw_list: Array[String] = []
	if inst == null:
		return raw_list

	if inst.creature_def != null:
		for raw in inst.creature_def.tags:
			var t: String = str(raw).strip_edges()
			if t != "" and not raw_list.has(t):
				raw_list.append(t)

	for prop_name in ["active_tags", "absorbed_tags"]:
		var extra: Variant = inst.get(prop_name)
		if extra is Array:
			for raw in (extra as Array):
				var t: String = str(raw).strip_edges()
				if t != "" and not raw_list.has(t):
					raw_list.append(t)

	if inst.has_divine_shield and not raw_list.has("divine_shield"):
		raw_list.append("divine_shield")
	if inst.has_taunt() and not raw_list.has("taunt"):
		raw_list.append("taunt")
	if inst.has_lifesteal() and not raw_list.has("lifesteal"):
		raw_list.append("lifesteal")
	if inst.has_stealth and not raw_list.has("stealth"):
		raw_list.append("stealth")
	if inst.has_reborn and not inst.reborn_used and not has_family(raw_list, "reborn") and not has_family(raw_list, "phoenix_rebirth"):
		raw_list.append("reborn")

	var dormant_left: int = int(inst.get("dormant_turns_left"))
	if dormant_left > 0 and not has_family(raw_list, "dormant"):
		raw_list.append("dormant_%d" % dormant_left)

	var bonus_tags: Array[String] = []
	var special_tags: Array[String] = []
	for t in raw_list:
		if t == "divine_shield" and not inst.has_divine_shield:
			continue
		if t == "stealth" and not inst.has_stealth:
			continue
		var base_t: String = _extract_prefix(_normalize_id(t))
		if (base_t == "reborn" or base_t == "phoenix_rebirth") and (not inst.has_reborn or inst.reborn_used):
			continue
		if is_bonus_trait(t):
			if not bonus_tags.has(t):
				bonus_tags.append(t)
		else:
			if not special_tags.has(t):
				special_tags.append(t)

	var result: Array[String] = []
	result.append_array(bonus_tags)
	result.append_array(special_tags)
	return result


static func format_short_badges(tags: Array[String], inst: CardInstance = null) -> Array[String]:
	var result: Array[String] = []
	for t in tags:
		var sk: String = get_short_key(t)
		var txt: String = _translate_with_param(sk, t, inst)
		if txt == "":
			txt = _translate_with_param(get_name_key(t), t, inst)
		if txt != "" and not result.has(txt):
			result.append(txt)
	return result


static func format_card_trait_lines(inst: CardInstance) -> Array[String]:
	var result: Array[String] = []
	if inst == null:
		return result
	var tags: Array[String] = collect_unit_tags(inst)
	for t in tags:
		var txt: String = ""
		if is_bonus_trait(t):
			txt = _translate_with_param(get_name_key(t), t, inst)
		else:
			txt = _translate_with_param(get_card_key(t), t, inst)
			if txt == "":
				txt = _translate_with_param(get_name_key(t), t, inst)
		if txt != "" and not result.has(txt):
			result.append(txt)
	return result


static func format_tooltip_lines(tags: Array[String], inst: CardInstance = null) -> Array[String]:
	var result: Array[String] = []
	for t in tags:
		var txt: String = ""
		if is_bonus_trait(t):
			txt = _translate_with_param(get_name_key(t), t, inst)
		else:
			txt = _translate_with_param(get_desc_key(t), t, inst)
			if txt == "":
				txt = _translate_with_param(get_card_key(t), t, inst)
			if txt == "":
				txt = _translate_with_param(get_name_key(t), t, inst)
		if txt != "" and not result.has(txt):
			result.append(txt)
	return result


static func format_full_descriptions(tags: Array[String], inst: CardInstance = null) -> Array[String]:
	var result: Array[String] = []
	for t in tags:
		var dk: String = get_desc_key(t)
		var txt: String = _translate_with_param(dk, t, inst)
		if txt == "":
			txt = _translate_with_param(get_card_key(t), t, inst)
		if txt == "":
			txt = _translate_with_param(get_name_key(t), t, inst)
		if txt != "" and not result.has(txt):
			result.append(txt)
	return result


static func _translate_with_param(key: String, trait_id: String, inst: CardInstance) -> String:
	if key == "":
		return ""
	var translated: String = TranslationServer.translate(key)
	if translated == "" or translated == key:
		return ""
	if translated.contains("%s"):
		var param_val: int = get_trait_param(trait_id)
		var param_str: String = str(param_val)
		var base: String = _extract_prefix(_normalize_id(trait_id))
		if inst != null and base == "infuse" and param_val > 0:
			var prog: int = int(inst.get("infuse_progress"))
			param_str = "%d/%d" % [prog, param_val]
		elif inst != null and base == "dormant":
			var rem: int = int(inst.get("dormant_turns_left"))
			if rem > 0:
				param_str = str(rem)
		return translated % param_str
	return translated


static func _normalize_id(trait_id: String) -> String:
	if trait_id.contains(":"):
		return trait_id.get_slice(":", 0).strip_edges()
	return trait_id.strip_edges()


static func _extract_prefix(trait_id: String) -> String:
	var idx: int = trait_id.rfind("_")
	if idx > 0 and trait_id.substr(idx + 1).is_valid_int():
		return trait_id.substr(0, idx)
	return trait_id
