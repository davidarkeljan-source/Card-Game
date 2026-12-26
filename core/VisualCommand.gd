class_name VisualCommand
extends RefCounted

enum Type {
	TURN_STARTED,
	MANA_CHANGED,
	MANA_LOCKED_CHANGED,
	CARD_DRAWN,
	CARD_BURNED,
	CARD_CORRUPTED,
	CARD_INFUSED,
	CURSE_ADDED,
	TRAP_TRIGGERED,
	DECK_RESHUFFLED,
	CREATURE_SUMMONED,
	SPELL_GRANTED,
	SPELL_UNLOCKED,
	SPELL_CAST,
	SPELL_FIZZLED,
	ATTACK_EXECUTED,
	DAMAGE_DEALT,
	SHIELD_BROKEN,
	STEALTH_BROKEN,
	HEAL_APPLIED,
	UNIT_DIED,
	UNIT_REBORN,
	DEATHRATTLE_TRIGGERED,
	ABILITY_TRIGGERED,
	ENV_PROGRESS,
	ENV_ACTIVATED,
	ENV_TICKED,
	ENV_EXPIRED,
	ENV_HALF_CLEANSED,
	GAME_OVER
}

var type: Type
var source_id: int = -1
var target_id: int = -1
var slot_index: int = -1
var value: int = 0
var is_player: bool = true
var tag: String = ""

## Явные знаковые дельты состояния (убирают пересчёт и угадывание в VisualQueue)
var has_explicit_deltas: bool = false
var atk_delta: int = 0
var hp_delta: int = 0
var max_hp_delta: int = 0
var armor_delta: int = 0
var mana_delta: int = 0
var max_mana_delta: int = 0
var locked_mana_delta: int = 0

## Опциональные снимки статуса юнита (-1 — оставить без изменений)
var cooldown_override: int = -1
var stun_turns_override: int = -1
var actions_left_override: int = -1

## Список затронутых instance_id для AoE-эффектов (adj_buff, death_buff, ENV_TICKED)
var affected_ids: Array[int] = []

## Фактически привязанное заклинание для CREATURE_SUMMONED
var spell_id: String = ""
var spell_level: int = -1


static func make(p_type: Type, p_is_player: bool = true, p_source: int = -1, p_target: int = -1, p_slot: int = -1, p_val: int = 0, p_tag: String = "") -> VisualCommand:
	var cmd := VisualCommand.new()
	cmd.type = p_type
	cmd.is_player = p_is_player
	cmd.source_id = p_source
	cmd.target_id = p_target
	cmd.slot_index = p_slot
	cmd.value = p_val
	cmd.tag = p_tag
	return cmd


func with_unit_deltas(p_atk_delta: int, p_hp_delta: int, p_max_hp_delta: int = 0) -> VisualCommand:
	has_explicit_deltas = true
	atk_delta = p_atk_delta
	hp_delta = p_hp_delta
	max_hp_delta = p_max_hp_delta
	return self


func with_hero_deltas(p_hp_delta: int, p_armor_delta: int = 0) -> VisualCommand:
	has_explicit_deltas = true
	hp_delta = p_hp_delta
	armor_delta = p_armor_delta
	return self


func with_mana_deltas(p_mana_delta: int, p_max_mana_delta: int = 0, p_locked_mana_delta: int = 0) -> VisualCommand:
	has_explicit_deltas = true
	mana_delta = p_mana_delta
	max_mana_delta = p_max_mana_delta
	locked_mana_delta = p_locked_mana_delta
	return self


func with_status_overrides(p_cooldown: int = -1, p_stun_turns: int = -1, p_actions_left: int = -1) -> VisualCommand:
	has_explicit_deltas = true
	cooldown_override = p_cooldown
	stun_turns_override = p_stun_turns
	actions_left_override = p_actions_left
	return self


func with_affected_ids(p_ids: Array[int]) -> VisualCommand:
	has_explicit_deltas = true
	affected_ids.clear()
	affected_ids.append_array(p_ids)
	return self


func with_spell_snapshot(p_spell_id: String, p_spell_level: int = 1) -> VisualCommand:
	spell_id = p_spell_id
	spell_level = maxi(1, p_spell_level)
	return self


func has_unit_stat_delta() -> bool:
	return atk_delta != 0 or hp_delta != 0 or max_hp_delta != 0


func has_any_mana_delta() -> bool:
	return mana_delta != 0 or max_mana_delta != 0 or locked_mana_delta != 0


func has_status_override() -> bool:
	return cooldown_override >= 0 or stun_turns_override >= 0 or actions_left_override >= 0
