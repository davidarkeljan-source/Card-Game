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

## Явные знаковые дельты состояния (убирают пересчёт и угадывание в VisualQueue / VisualStateApplier)
var has_explicit_deltas: bool = false
var atk_delta: int = 0
var hp_delta: int = 0
var max_hp_delta: int = 0
var armor_delta: int = 0
var mana_delta: int = 0
var max_mana_delta: int = 0
var locked_mana_delta: int = 0
var bonus_mana_delta: int = 0

## Опциональные снимки статуса юнита (-1 — оставить без изменений)
var cooldown_override: int = -1
var stun_turns_override: int = -1
var actions_left_override: int = -1
var dormant_turns_override: int = -1

## Опциональные снимки состояния окружения (-1 — оставить без изменений)
var env_remaining_override: int = -1
var env_progress_override: int = -1
var env_replace_mode_override: int = -1

## Список затронутых instance_id для AoE-эффектов и целевых триггеров (adj_buff, death_buff, ENV_TICKED, overkill и др.)
var affected_ids: Array[int] = []

## Фактически привязанное заклинание для CARD_DRAWN / CREATURE_SUMMONED
var spell_id: String = ""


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


func mark_explicit() -> VisualCommand:
	has_explicit_deltas = true
	return self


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


func with_mana_deltas(p_mana_delta: int, p_max_mana_delta: int = 0, p_locked_mana_delta: int = 0, p_bonus_mana_delta: int = 0) -> VisualCommand:
	has_explicit_deltas = true
	mana_delta = p_mana_delta
	max_mana_delta = p_max_mana_delta
	locked_mana_delta = p_locked_mana_delta
	bonus_mana_delta = p_bonus_mana_delta
	return self


func with_status_overrides(p_cooldown: int = -1, p_stun_turns: int = -1, p_actions_left: int = -1, p_dormant_turns: int = -1) -> VisualCommand:
	has_explicit_deltas = true
	cooldown_override = p_cooldown
	stun_turns_override = p_stun_turns
	actions_left_override = p_actions_left
	dormant_turns_override = p_dormant_turns
	return self


func with_env_snapshot(p_remaining_turns: int = -1, p_progress: int = -1, p_replace_mode: int = -1) -> VisualCommand:
	has_explicit_deltas = true
	env_remaining_override = p_remaining_turns
	env_progress_override = p_progress
	env_replace_mode_override = p_replace_mode
	return self


func with_affected_ids(p_ids: Array[int]) -> VisualCommand:
	has_explicit_deltas = true
	affected_ids.clear()
	affected_ids.append_array(p_ids)
	return self


func with_spell_snapshot(p_spell_id: String) -> VisualCommand:
	has_explicit_deltas = true
	spell_id = p_spell_id
	return self


func has_unit_stat_delta() -> bool:
	return atk_delta != 0 or hp_delta != 0 or max_hp_delta != 0


func has_any_mana_delta() -> bool:
	return mana_delta != 0 or max_mana_delta != 0 or locked_mana_delta != 0 or bonus_mana_delta != 0


func has_status_override() -> bool:
	return cooldown_override >= 0 or stun_turns_override >= 0 or actions_left_override >= 0 or dormant_turns_override >= 0


func has_env_override() -> bool:
	return env_remaining_override >= 0 or env_progress_override >= 0 or env_replace_mode_override >= 0
