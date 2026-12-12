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
var dormant_turns_left: int = 0
var frenzy_triggered: bool = false
var infuse_progress: int = 0
var is_infused: bool = false
var is_corrupted: bool = false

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
	inst.spell_cooldown_left = 0
	if def == null:
		push_error("CardInstance.create_creature: передан def == null (проверь ID существ в data/bosses.json и savegame.json)")
		return inst
	inst.current_mana_cost = def.mana_cost
	inst.current_attack = def.attack
	inst.current_health = def.health
	inst.max_health = def.health
	inst.active_tags = def.tags.duplicate()
	inst.has_divine_shield = inst.has_tag("divine_shield")
	inst.has_stealth = inst.has_tag("stealth")
	inst.has_reborn = inst.has_tag("reborn")
	inst.dormant_turns_left = TraitRegistry.get_family_param(inst.active_tags, "dormant")
	return inst


func get_definition_id() -> String:
	return creature_def.id if creature_def != null else ""


func has_tag(tag_name: String) -> bool:
	if active_tags.has(tag_name) or TraitRegistry.has_family(active_tags, tag_name):
		return true
	if active_tags.is_empty() and creature_def != null:
		return creature_def.has_tag(tag_name)
	return false


func add_tag(tag_name: String) -> void:
	if tag_name == "" or active_tags.has(tag_name):
		return
	active_tags.append(tag_name)
	if tag_name == "divine_shield":
		has_divine_shield = true
	elif tag_name == "stealth":
		has_stealth = true
	elif tag_name == "reborn":
		has_reborn = true


func merge_tags_from(other_tags: Array[String]) -> void:
	for t in other_tags:
		if t == "magnetic":
			continue
		add_tag(t)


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
	return has_tag("rush")


func has_charge() -> bool:
	return has_tag("charge")


func has_spell_rush() -> bool:
	return has_tag("spell_rush")


func has_windfury() -> bool:
	return has_tag("windfury")


func has_elusive() -> bool:
	return has_tag("elusive")


func has_cleave() -> bool:
	return has_tag("cleave")


func has_deathrattle() -> bool:
	return has_tag("deathrattle_draw")


func has_frenzy() -> bool:
	return has_tag("frenzy")


func has_overheal() -> bool:
	return has_tag("overheal")


func has_overkill() -> bool:
	return has_tag("overkill")


func has_honorable_kill() -> bool:
	return has_tag("honorable_kill")


func has_magnetic() -> bool:
	return has_tag("magnetic")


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
	if bound_spell == null or is_stunned or is_dormant():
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
	copy.dormant_turns_left = dormant_turns_left
	copy.frenzy_triggered = frenzy_triggered
	copy.infuse_progress = infuse_progress
	copy.is_infused = is_infused
	copy.is_corrupted = is_corrupted
	return copy
