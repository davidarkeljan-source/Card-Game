class_name BattleState
extends RefCounted

var config: BattleConfig
var turn_number: int = 0
var player_turns_taken: int = 0
var enemy_turns_taken: int = 0
var is_player_turn: bool = true
var game_over: bool = false
var player_won: bool = false

var player_hp: int = 30
var player_max_hp: int = 30
var player_armor: int = 0
var player_damage_reduction: int = 0
var player_mana: int = 0
var player_max_mana: int = 0
var player_locked_mana: int = 0
var player_next_turn_locked_mana: int = 0

var enemy_hp: int = 30
var enemy_max_hp: int = 30
var enemy_armor: int = 0
var enemy_damage_reduction: int = 0
var enemy_mana: int = 0
var enemy_max_mana: int = 0
var enemy_locked_mana: int = 0
var enemy_next_turn_locked_mana: int = 0

var cards_played_this_turn: int = 0
var spells_cast_this_turn: int = 0

var player_deck: Array[CardDefinition] = []
var player_discard: Array[CardDefinition] = []
var player_hand: Array[CardInstance] = []
var player_board: Array[CardInstance] = []

var enemy_deck: Array[CardDefinition] = []
var enemy_discard: Array[CardDefinition] = []
var enemy_hand: Array[CardInstance] = []
var enemy_board: Array[CardInstance] = []

var player_prepared_env: ZoneEffect = null
var enemy_prepared_env: ZoneEffect = null
var player_half_env: ZoneEffect = null
var enemy_half_env: ZoneEffect = null

var next_instance_id: int = 1
var prop_states: Dictionary = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(p_config: BattleConfig, p_player_deck: Array[CardDefinition], p_enemy_deck: Array[CardDefinition], p_enemy_hp: int = 30, p_seed: int = -1) -> void:
	config = p_config
	turn_number = 0
	player_turns_taken = 0
	enemy_turns_taken = 0
	is_player_turn = true
	game_over = false
	player_won = false

	player_hp = config.player_start_hp
	player_max_hp = config.player_start_hp
	player_armor = 0
	player_damage_reduction = 0
	player_mana = 0
	player_max_mana = 0
	player_locked_mana = 0
	player_next_turn_locked_mana = 0

	enemy_hp = p_enemy_hp
	enemy_max_hp = p_enemy_hp
	enemy_armor = 0
	enemy_damage_reduction = 0
	enemy_mana = 0
	enemy_max_mana = 0
	enemy_locked_mana = 0
	enemy_next_turn_locked_mana = 0

	cards_played_this_turn = 0
	spells_cast_this_turn = 0

	player_deck = p_player_deck.duplicate()
	enemy_deck = p_enemy_deck.duplicate()

	rng = RandomNumberGenerator.new()
	if p_seed >= 0:
		rng.seed = p_seed
	else:
		rng.randomize()

	for i in range(player_deck.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: CardDefinition = player_deck[i]
		player_deck[i] = player_deck[j]
		player_deck[j] = tmp
	for i in range(enemy_deck.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: CardDefinition = enemy_deck[i]
		enemy_deck[i] = enemy_deck[j]
		enemy_deck[j] = tmp

	player_discard.clear()
	enemy_discard.clear()
	player_hand.clear()
	enemy_hand.clear()

	player_board.clear()
	enemy_board.clear()
	for i in range(config.board_slots_per_side):
		player_board.append(null)
		enemy_board.append(null)

	player_prepared_env = null
	enemy_prepared_env = null
	player_half_env = null
	enemy_half_env = null
	next_instance_id = 1
	prop_states.clear()


func allocate_instance_id() -> int:
	var id: int = next_instance_id
	next_instance_id += 1
	return id


func next_id() -> int:
	return allocate_instance_id()


func allocate_id() -> int:
	return allocate_instance_id()


func can_accumulate_env_progress(for_player: bool = true) -> bool:
	var prep: ZoneEffect = player_prepared_env if for_player else enemy_prepared_env
	if prep == null:
		return false
	if player_half_env == null and enemy_half_env == null:
		return true
	if prep.replace_mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY:
		var own_half: ZoneEffect = player_half_env if for_player else enemy_half_env
		return own_half == null
	return player_half_env == null or enemy_half_env == null


func has_player_active_env() -> bool:
	var on_player: bool = player_half_env != null and player_half_env.owner_is_player
	var on_enemy: bool = enemy_half_env != null and enemy_half_env.owner_is_player
	return on_player or on_enemy


func find_unit_by_id(instance_id: int) -> CardInstance:
	for u in player_board:
		if u != null and u.instance_id == instance_id:
			return u
	for u in enemy_board:
		if u != null and u.instance_id == instance_id:
			return u
	for c in player_hand:
		if c != null and c.instance_id == instance_id:
			return c
	for c in enemy_hand:
		if c != null and c.instance_id == instance_id:
			return c
	return null


func clone() -> BattleState:
	var copy := BattleState.new()
	copy.config = config
	copy.turn_number = turn_number
	copy.player_turns_taken = player_turns_taken
	copy.enemy_turns_taken = enemy_turns_taken
	copy.is_player_turn = is_player_turn
	copy.game_over = game_over
	copy.player_won = player_won

	copy.player_hp = player_hp
	copy.player_max_hp = player_max_hp
	copy.player_armor = player_armor
	copy.player_damage_reduction = player_damage_reduction
	copy.player_mana = player_mana
	copy.player_max_mana = player_max_mana
	copy.player_locked_mana = player_locked_mana
	copy.player_next_turn_locked_mana = player_next_turn_locked_mana

	copy.enemy_hp = enemy_hp
	copy.enemy_max_hp = enemy_max_hp
	copy.enemy_armor = enemy_armor
	copy.enemy_damage_reduction = enemy_damage_reduction
	copy.enemy_mana = enemy_mana
	copy.enemy_max_mana = enemy_max_mana
	copy.enemy_locked_mana = enemy_locked_mana
	copy.enemy_next_turn_locked_mana = enemy_next_turn_locked_mana

	copy.cards_played_this_turn = cards_played_this_turn
	copy.spells_cast_this_turn = spells_cast_this_turn

	copy.player_deck = player_deck.duplicate()
	copy.player_discard = player_discard.duplicate()
	copy.enemy_deck = enemy_deck.duplicate()
	copy.enemy_discard = enemy_discard.duplicate()

	for c in player_hand:
		copy.player_hand.append(c.clone() if c != null else null)
	for c in enemy_hand:
		copy.enemy_hand.append(c.clone() if c != null else null)

	for u in player_board:
		copy.player_board.append(u.clone() if u != null else null)
	for u in enemy_board:
		copy.enemy_board.append(u.clone() if u != null else null)

	copy.player_prepared_env = player_prepared_env.clone_runtime() if player_prepared_env != null else null
	copy.enemy_prepared_env = enemy_prepared_env.clone_runtime() if enemy_prepared_env != null else null
	copy.player_half_env = player_half_env.clone_runtime() if player_half_env != null else null
	copy.enemy_half_env = enemy_half_env.clone_runtime() if enemy_half_env != null else null

	copy.next_instance_id = next_instance_id
	copy.prop_states = prop_states.duplicate(true)
	copy.rng = RandomNumberGenerator.new()
	if rng != null:
		copy.rng.seed = rng.seed
		copy.rng.state = rng.state
	else:
		copy.rng.randomize()
	return copy
