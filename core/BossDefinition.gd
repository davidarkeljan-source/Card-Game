class_name BossDefinition
extends Resource

@export var id: String = ""
@export var name_key: String = ""
@export var desc_key: String = ""
@export var max_hp: int = 30
@export var start_env_id: String = ""
@export var prepared_env_id: String = ""
@export var reward_gold: int = 50
@export var reward_env_id: String = ""
@export var deck_entries: Array[Dictionary] = []
@export var events: Dictionary = {}
@export var post_victory_dtl: String = ""
@export var scene_config_path: String = ""


func get_event_timeline(event_id: String) -> String:
	return str(events.get(event_id, ""))
