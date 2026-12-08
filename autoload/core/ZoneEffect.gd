class_name ZoneEffect
extends Resource

enum ConditionType {
	DAMAGE_TO_ENEMY_UNITS,
	ENEMY_KILLS,
	SPELLS_CAST,
	TURNS_PASSED
}

enum ReplaceMode {
	FULL_REPLACE,  ## Ломает и заменяет карту окружения на всём столе
	OWN_HALF_ONLY  ## Заменяет карту только на своей половине стола (задел на будущее)
}

@export var id: String = ""
@export var name_key: String = ""
@export var desc_key: String = ""
@export var condition_type: ConditionType = ConditionType.DAMAGE_TO_ENEMY_UNITS
@export var replace_mode: ReplaceMode = ReplaceMode.FULL_REPLACE
@export var target_count: int = 10
@export var duration_turns: int = 3
@export var effect_id: String = ""
@export var power: int = 1

var current_progress: int = 0
var remaining_turns: int = 0
var owner_is_player: bool = true

func is_ready_to_activate() -> bool:
	return current_progress >= target_count

func register_progress(amount: int = 1) -> void:
	if amount <= 0:
		return
	current_progress = mini(current_progress + amount, target_count)

func clone_runtime() -> ZoneEffect:
	var copy := ZoneEffect.new()
	copy.id = id
	copy.name_key = name_key
	copy.desc_key = desc_key
	copy.condition_type = condition_type
	copy.replace_mode = replace_mode
	copy.target_count = target_count
	copy.duration_turns = duration_turns
	copy.effect_id = effect_id
	copy.power = power
	copy.current_progress = current_progress
	copy.remaining_turns = remaining_turns
	copy.owner_is_player = owner_is_player
	return copy
