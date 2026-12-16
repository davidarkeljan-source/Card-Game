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
@export var unlock_cost: int = 0
@export var tags: Array[String] = []
@export var default_spell_id: String = ""
@export var alt_spell_ids: Array[String] = []
@export var ability_ids: Array[String] = []
@export var bound_spell_level: int = 1
@export var art_path: String = ""

func has_tag(tag_name: String) -> bool:
	if tag_name == "":
		return false
	if tags.has(tag_name) or ability_ids.has(tag_name):
		return true
	if TraitRegistry.has_family(tags, tag_name) or TraitRegistry.has_family(ability_ids, tag_name):
		return true
	for raw_tag in tags:
		if raw_tag.begins_with(tag_name + ":"):
			return true
	for raw_ability in ability_ids:
		if raw_ability.begins_with(tag_name + ":"):
			return true
	return false
