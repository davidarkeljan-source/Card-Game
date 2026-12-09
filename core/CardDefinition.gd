class_name CardDefinition
extends Resource

enum School {
	NONE,
	DESTRUCTION, ## Разрушение
	WRATH,       ## Гнев
	LUST,        ## Похоть
	GREED,       ## Жадность
	GLUTTONY     ## Обжорство
}

@export var id: String = ""
@export var name_key: String = ""
@export var desc_key: String = ""
@export var school: School = School.NONE
@export var mana_cost: int = 1
@export var attack: int = 1
@export var health: int = 1
@export var unlock_cost: int = 50
@export var tags: Array[String] = []
@export var default_spell_id: String = ""
@export var alt_spell_ids: Array[String] = []
@export var ability_ids: Array[String] = []
@export var bound_spell_level: int = 1
