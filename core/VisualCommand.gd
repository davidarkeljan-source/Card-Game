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
