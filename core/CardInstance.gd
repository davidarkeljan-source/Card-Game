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
var has_divine_shield: bool = false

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
	inst.current_mana_cost = def.mana_cost
	inst.current_attack = def.attack
	inst.current_health = def.health
	inst.max_health = def.health
	inst.has_divine_shield = def.tags.has("divine_shield")
	return inst


func get_definition_id() -> String:
	return creature_def.id if creature_def != null else ""


func has_taunt() -> bool:
	return creature_def != null and creature_def.tags.has("taunt")


func has_lifesteal() -> bool:
	return creature_def != null and creature_def.tags.has("lifesteal")


func has_deathrattle() -> bool:
	return creature_def != null and creature_def.tags.has("deathrattle_draw")


func take_damage(amount: int) -> int:
	if amount <= 0:
		return 0
	if has_divine_shield:
		has_divine_shield = false
		return 0
	current_health -= amount
	return amount


func can_cast_bound_spell(available_mana: int) -> bool:
	if bound_spell == null or is_stunned:
		return false
	return spell_cooldown_left <= 0 and bound_spell.mana_cost <= available_mana


func get_bound_spell_power() -> int:
	if bound_spell == null:
		return 0
	var effective_turns: int = clampi(turns_on_board, 0, bound_spell.max_escalation_turns)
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
	copy.has_divine_shield = has_divine_shield
	return copy
