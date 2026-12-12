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


func has_tag(tag_name: String) -> bool:
	return tags.has(tag_name) or TraitRegistry.has_family(tags, tag_name)


func get_family_param(family_prefix: String) -> int:
	return TraitRegistry.get_family_param(tags, family_prefix)
