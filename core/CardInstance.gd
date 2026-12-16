class_name CardInstance
extends RefCounted

var instance_id: int = 0
var owner_is_player: bool = true
var creature_def: CardDefinition = null

var bound_spell: SpellDefinition = null
var spell_cooldown_left: int = 0

var current_mana_cost: int = 0
var current_attack: int = 0
var current_health: int = 0
var max_health: int = 0

var turns_on_board: int = 0
var actions_left: int = 0
var stun_turns_left: int = 0

var active_tags: Array[String] = []
var has_divine_shield: bool = false
var has_stealth: bool = false
var has_reborn: bool = false
var reborn_used: bool = false
var dormant_turns_left: int = 0
var frenzy_triggered: bool = false
var infuse_progress: int = 0
var is_infused: bool = false
var is_corrupted: bool = false
var fire_mage_charging: bool = false
var fire_mage_spent: bool = false
var is_curse: bool = false
var is_trap: bool = false

var _tags_initialized: bool = false

var is_stunned: bool:
	get:
		return stun_turns_left > 0
	set(value):
		stun_turns_left = 1 if value else 0


static func create_creature(p_instance_id: int, def: CardDefinition, p_owner_is_player: bool, p_spell: SpellDefinition = null) -> CardInstance:
	var inst := CardInstance.new()
	inst.instance_id = p_instance_id
	inst.owner_is_player = p_owner_is_player
	inst.creature_def = def
	inst.bound_spell = p_spell.duplicate() if p_spell != null else null
	inst.spell_cooldown_left = 0
	if def == null:
		push_error("CardInstance.create_creature: передан def == null (проверь ID существ в data/bosses.json и savegame.json)")
		return inst
	if inst.bound_spell != null and def.bound_spell_level > 1:
		inst.bound_spell.spell_level = maxi(inst.bound_spell.spell_level, def.bound_spell_level)
	inst.current_mana_cost = def.mana_cost
	inst.current_attack = def.attack
	inst.current_health = def.health
	inst.max_health = def.health
	inst.active_tags = def.tags.duplicate()
	for a in def.ability_ids:
		var ability_token: String = str(a)
		if ability_token != "" and not inst.active_tags.has(ability_token):
			inst.active_tags.append(ability_token)
	inst._tags_initialized = true
	inst.has_divine_shield = inst.has_tag("divine_shield")
	inst.has_stealth = inst.has_tag("stealth")
	inst.has_reborn = inst.has_tag("reborn") or inst.has_tag("phoenix_rebirth")
	inst.dormant_turns_left = TraitRegistry.get_family_param(inst.active_tags, "dormant")
	inst.fire_mage_charging = inst.has_tag("fire_mage_charge")
	inst.is_curse = inst.has_tag("abyssal_curse_token")
	inst.is_trap = inst.has_tag("cast_when_drawn_token")
	return inst


func get_definition_id() -> String:
	return creature_def.id if creature_def != null else ""


func has_tag(tag_name: String) -> bool:
	if tag_name == "":
		return false
	if active_tags.has(tag_name) or TraitRegistry.has_family(active_tags, tag_name):
		return true
	if not _tags_initialized and active_tags.is_empty() and creature_def != null:
		return creature_def.has_tag(tag_name)
	return false


func get_tag_value(tag_name: String, default_val: int = 1) -> int:
	if tag_name == "":
		return 0
	var search_tags: Array[String] = active_tags
	if not _tags_initialized and active_tags.is_empty() and creature_def != null:
		search_tags = creature_def.tags.duplicate()
		for a in creature_def.ability_ids:
			var tok: String = str(a)
			if not search_tags.has(tok):
				search_tags.append(tok)
	for raw_t in search_tags:
		var token: String = str(raw_t)
		if token == tag_name:
			var reg_param: int = TraitRegistry.get_trait_param(token)
			return reg_param if reg_param > 0 else default_val
		if token.begins_with(tag_name + ":") or token.begins_with(tag_name + "_"):
			var suffix: String = token.substr(tag_name.length() + 1)
			if suffix.is_valid_int():
				return int(suffix)
			return default_val
	return 0


func grant_tag(tag_name: String) -> bool:
	if tag_name == "":
		return false
	_tags_initialized = true
	var clean_token: String = tag_name.strip_edges()
	var base_name: String = clean_token.split(":")[0]
	var prefix: String = TraitRegistry._extract_prefix(base_name)
	if has_tag(clean_token) or has_tag(prefix):
		return false
	active_tags.append(clean_token)
	if prefix == "divine_shield":
		has_divine_shield = true
	elif prefix == "stealth":
		has_stealth = true
	elif prefix == "reborn" or prefix == "phoenix_rebirth":
		has_reborn = true
		reborn_used = false
	elif prefix == "fire_mage_charge":
		fire_mage_charging = true
		fire_mage_spent = false
	elif prefix == "rush" or prefix == "rush_attack" or prefix == "charge":
		if turns_on_board == 0 and actions_left <= 0:
			actions_left = get_max_actions_per_turn()
	return true


func add_tag(tag_name: String) -> void:
	grant_tag(tag_name)


func remove_tag(tag_name: String) -> void:
	if tag_name == "":
		return
	_tags_initialized = true
	var prefix: String = TraitRegistry._extract_prefix(tag_name.split(":")[0])
	var filtered: Array[String] = []
	for t in active_tags:
		var t_prefix: String = TraitRegistry._extract_prefix(t.split(":")[0])
		if t == tag_name or t_prefix == prefix:
			continue
		filtered.append(t)
	active_tags = filtered
	if prefix == "divine_shield":
		has_divine_shield = false
	elif prefix == "stealth":
		has_stealth = false
	elif prefix == "reborn" or prefix == "phoenix_rebirth":
		has_reborn = false
	elif prefix == "fire_mage_charge":
		fire_mage_charging = false


func merge_tags_from(other_tags: Array[String]) -> void:
	_tags_initialized = true
	for t in other_tags:
		if t == "magnetic" or t == "absorb":
			continue
		grant_tag(t)


func reset_for_rebirth() -> void:
	has_reborn = false
	reborn_used = true
	remove_tag("reborn")
	remove_tag("phoenix_rebirth")
	if creature_def != null:
		current_attack = creature_def.attack
		max_health = creature_def.health
	current_health = 1
	has_divine_shield = has_tag("divine_shield")
	has_stealth = has_tag("stealth")
	dormant_turns_left = 0
	frenzy_triggered = false
	fire_mage_charging = has_tag("fire_mage_charge")
	fire_mage_spent = false
	turns_on_board = 0
	stun_turns_left = 0
	actions_left = get_max_actions_per_turn() if has_charge() else 0


func is_dormant() -> bool:
	return dormant_turns_left > 0


func has_taunt() -> bool:
	return has_tag("taunt") and not has_stealth and not is_dormant()


func has_lifesteal() -> bool:
	return has_tag("lifesteal")


func has_spell_lifesteal() -> bool:
	return has_tag("spell_lifesteal") or has_tag("lifesteal")


func has_poisonous() -> bool:
	return has_tag("poisonous")


func has_spell_poisonous() -> bool:
	return has_tag("spell_poisonous")


func has_rush() -> bool:
	return has_tag("rush") or has_tag("rush_attack")


func has_charge() -> bool:
	return has_tag("charge")


func has_spell_rush() -> bool:
	return has_tag("spell_rush") or has_tag("rush_spell") or has_tag("quickcast")


func has_windfury() -> bool:
	return has_tag("windfury")


func has_elusive() -> bool:
	return has_tag("elusive")


func has_cleave() -> bool:
	return has_tag("cleave")


func has_deathrattle() -> bool:
	return has_tag("deathrattle_draw") or has_tag("death_buff")


func has_frenzy() -> bool:
	return has_tag("frenzy")


func has_overheal() -> bool:
	return has_tag("overheal")


func has_overkill() -> bool:
	return has_tag("overkill")


func has_honorable_kill() -> bool:
	return has_tag("honorable_kill")


func has_magnetic() -> bool:
	return has_tag("magnetic") or has_tag("absorb")


func get_max_actions_per_turn() -> int:
	return 2 if has_windfury() else 1


func take_damage(amount: int) -> int:
	if amount <= 0 or is_dormant():
		return 0
	if has_divine_shield:
		has_divine_shield = false
		return 0
	current_health -= amount
	return amount


func can_cast_bound_spell(available_mana: int) -> bool:
	if bound_spell == null or is_stunned or is_dormant() or fire_mage_spent:
		return false
	if turns_on_board <= 0 and not has_spell_rush():
		return false
	return spell_cooldown_left <= 0 and bound_spell.mana_cost <= available_mana


func get_bound_spell_power() -> int:
	if bound_spell == null:
		return 0
	var usable_from_turn: int = 0 if has_spell_rush() else 1
	var turns_since_usable: int = maxi(0, turns_on_board - usable_from_turn)
	var effective_turns: int = clampi(turns_since_usable, 0, bound_spell.max_escalation_turns)
	var level_bonus: int = maxi(0, bound_spell.spell_level - 1)
	var step_ratio: float = maxf(0.0, bound_spell.escalation_multiplier - 1.0)
	var linear_bonus: int = roundi(float(bound_spell.base_power) * step_ratio * float(effective_turns))
	return bound_spell.base_power + level_bonus + linear_bonus


func clone() -> CardInstance:
	var copy := CardInstance.new()
	copy.instance_id = instance_id
	copy.owner_is_player = owner_is_player
	copy.creature_def = creature_def
	copy.bound_spell = bound_spell.duplicate() if bound_spell != null else null
	copy.spell_cooldown_left = spell_cooldown_left
	copy.current_mana_cost = current_mana_cost
	copy.current_attack = current_attack
	copy.current_health = current_health
	copy.max_health = max_health
	copy.turns_on_board = turns_on_board
	copy.actions_left = actions_left
	copy.stun_turns_left = stun_turns_left
	copy.active_tags = active_tags.duplicate()
	copy.has_divine_shield = has_divine_shield
	copy.has_stealth = has_stealth
	copy.has_reborn = has_reborn
	copy.reborn_used = reborn_used
	copy.dormant_turns_left = dormant_turns_left
	copy.frenzy_triggered = frenzy_triggered
	copy.infuse_progress = infuse_progress
	copy.is_infused = is_infused
	copy.is_corrupted = is_corrupted
	copy.fire_mage_charging = fire_mage_charging
	copy.fire_mage_spent = fire_mage_spent
	copy.is_curse = is_curse
	copy.is_trap = is_trap
	copy._tags_initialized = _tags_initialized
	return copy
