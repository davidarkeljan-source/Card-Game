class_name BattleState
extends RefCounted

var config: BattleConfig
var next_instance_id: int = 1
var turn_number: int = 0
var is_player_turn: bool = true
var game_over: bool = false
var player_won: bool = false

var player_hp: int = 30
var enemy_hp: int = 30
var enemy_max_hp: int = 30
var player_mana: int = 1
var player_max_mana: int = 1
var enemy_mana: int = 1
var enemy_max_mana: int = 1

var player_deck: Array[CardDefinition] = []
var player_discard: Array[CardDefinition] = []
var player_hand: Array[CardInstance] = []

var enemy_deck: Array[CardDefinition] = []
var enemy_discard: Array[CardDefinition] = []
var enemy_hand: Array[CardInstance] = []

var player_board: Array[CardInstance] = []
var enemy_board: Array[CardInstance] = []

var player_prepared_env: ZoneEffect = null
var enemy_prepared_env: ZoneEffect = null
var player_half_env: ZoneEffect = null
var enemy_half_env: ZoneEffect = null

func setup(p_config: BattleConfig, p_player_deck: Array[CardDefinition], p_enemy_deck: Array[CardDefinition], p_enemy_hp: int = 30) -> void:
	config = p_config
	player_hp = config.player_start_hp
	enemy_hp = p_enemy_hp
	enemy_max_hp = p_enemy_hp
	player_mana = 0
	player_max_mana = 0
	enemy_mana = 0
	enemy_max_mana = 0
	player_deck = p_player_deck.duplicate()
	enemy_deck = p_enemy_deck.duplicate()
	player_deck.shuffle()
	enemy_deck.shuffle()
	player_board.clear()
	enemy_board.clear()
	for i in range(config.board_slots_per_side):
		player_board.append(null)
		enemy_board.append(null)

func allocate_id() -> int:
	var id: int = next_instance_id
	next_instance_id += 1
	return id

func find_unit_by_id(id: int) -> CardInstance:
	for unit in player_board:
		if unit != null and unit.instance_id == id:
			return unit
	for unit in enemy_board:
		if unit != null and unit.instance_id == id:
			return unit
	return null

func is_unit_on_player_board(id: int) -> bool:
	for unit in player_board:
		if unit != null and unit.instance_id == id:
			return true
	return false

func can_accumulate_env_progress() -> bool:
	return player_half_env == null or enemy_half_env == null

func has_player_active_env() -> bool:
	if player_half_env != null and player_half_env.owner_is_player:
		return true
	if enemy_half_env != null and enemy_half_env.owner_is_player:
		return true
	return false

func clone() -> BattleState:
	var copy := BattleState.new()
	copy.config = config
	copy.next_instance_id = next_instance_id
	copy.turn_number = turn_number
	copy.is_player_turn = is_player_turn
	copy.game_over = game_over
	copy.player_won = player_won
	copy.player_hp = player_hp
	copy.enemy_hp = enemy_hp
	copy.enemy_max_hp = enemy_max_hp
	copy.player_mana = player_mana
	copy.player_max_mana = player_max_mana
	copy.enemy_mana = enemy_mana
	copy.enemy_max_mana = enemy_max_mana
	copy.player_deck = player_deck.duplicate()
	copy.player_discard = player_discard.duplicate()
	copy.enemy_deck = enemy_deck.duplicate()
	copy.enemy_discard = enemy_discard.duplicate()
	for c in player_hand:
		copy.player_hand.append(c.clone())
	for c in enemy_hand:
		copy.enemy_hand.append(c.clone())
	for u in player_board:
		copy.player_board.append(u.clone() if u != null else null)
	for u in enemy_board:
		copy.enemy_board.append(u.clone() if u != null else null)
	if player_prepared_env != null:
		copy.player_prepared_env = player_prepared_env.clone_runtime()
	if enemy_prepared_env != null:
		copy.enemy_prepared_env = enemy_prepared_env.clone_runtime()
	if player_half_env != null:
		copy.player_half_env = player_half_env.clone_runtime()
	if enemy_half_env != null:
		copy.enemy_half_env = enemy_half_env.clone_runtime()
	return copy
