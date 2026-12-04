class_name BattleConfig
extends Resource

@export_group("Стол и герои")
@export_range(5, 6) var board_slots_per_side: int = 7
@export var start_mana: int = 1
@export var max_mana_cap: int = 10
@export var player_start_hp: int = 30

@export_group("Рука и колода")
@export var start_hand_size: int = 4
@export var hand_limit: int = 8
