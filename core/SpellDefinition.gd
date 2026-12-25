class_name SpellDefinition
extends Resource

enum TargetType {
	NONE,
	ENEMY_UNIT,
	ALLY_UNIT,
	ANY_UNIT,
	ENEMY_HERO,
	ALL_ENEMIES
}

enum EffectType {
	DAMAGE,
	HEAL_LIFESTEAL,
	DRAW_CARDS,
	STUN_CONTROL,
	BUFF_STATS
}

@export var id: String = ""
@export var name_key: String = ""
@export var desc_key: String = ""
@export var school: CardDefinition.School = CardDefinition.School.NONE
@export var mana_cost: int = 1
@export var cooldown_turns: int = 2
@export var target_type: TargetType = TargetType.ENEMY_UNIT
@export var effect_type: EffectType = EffectType.DAMAGE
@export var base_power: int = 2
@export var escalation_multiplier: float = 1.5
@export var max_escalation_turns: int = 3
@export var spell_level: int = 1

func compute_power(turns_since_usable: int, p_spell_level: int = -1) -> int:
	var resolved_level: int = spell_level if p_spell_level < 0 else p_spell_level
	var effective_turns: int = clampi(turns_since_usable, 0, max_escalation_turns)
	var level_bonus: int = maxi(0, resolved_level - 1)
	var step_ratio: float = maxf(0.0, escalation_multiplier - 1.0)
	var linear_bonus: int = roundi(float(base_power) * step_ratio * float(effective_turns))
	return base_power + level_bonus + linear_bonus
