class_name BattleScreen
extends Control

@onready var board_view: BoardView = $BoardView
@onready var boss_view: BossView = $BossView

var sys: ActionSystem
var visual_queue: VisualQueue
var current_boss: BossDefinition
var triggered_events: Dictionary = {}
var battle_result_processed: bool = false
var pending_timelines: Array[String] = []
var is_timeline_playing: bool = false


func _ready() -> void:
	boss_view.visible = false
	visual_queue = VisualQueue.new()
	visual_queue.board_view = board_view
	visual_queue.boss_view = boss_view
	add_child(visual_queue)

	EventBus.toggle_boss_view_requested.connect(_on_toggle_boss_view)
	EventBus.battle_event_triggered.connect(_on_battle_event)
	board_view.end_turn_pressed.connect(_on_player_end_turn)
	_start_campaign_battle()


func _start_campaign_battle() -> void:
	GameData.ensure_loaded()
	current_boss = GameDirector.get_current_boss()
	var config := BattleConfig.new()
	var player_deck: Array[CardDefinition] = SaveManager.build_player_deck()
	var enemy_deck: Array[CardDefinition] = GameData.build_boss_deck(current_boss)
	if enemy_deck.is_empty():
		enemy_deck = SaveManager.build_player_deck()

	var boss_hp: int = current_boss.max_hp if current_boss != null else 30
	var state := BattleState.new()
	state.setup(config, player_deck, enemy_deck, boss_hp)
	state.enemy_max_hp = boss_hp

	state.player_prepared_env = GameData.get_environment(SaveManager.equipped_env_id)
	if current_boss != null and current_boss.prepared_env_id != "":
		state.enemy_prepared_env = GameData.get_environment(current_boss.prepared_env_id)

	if current_boss != null and current_boss.start_env_id != "":
		var boss_start_env: ZoneEffect = GameData.get_environment(current_boss.start_env_id)
		if boss_start_env != null:
			boss_start_env.owner_is_player = false
			boss_start_env.remaining_turns = boss_start_env.duration_turns
			state.player_half_env = boss_start_env.clone_runtime()
			state.enemy_half_env = boss_start_env.clone_runtime()

	sys = ActionSystem.new(state, GameData.spells)
	for i in range(config.start_hand_size - 1):
		sys.draw_card(true)
		sys.draw_card(false)

	var pre_state: BattleState = state.clone()
	sys.start_turn(true)
	board_view.visual_queue = visual_queue
	board_view.setup_view(sys)
	boss_view.refresh_stats(state)
	await visual_queue.play_commands(sys.pop_commands(), pre_state, state)
	_check_battle_completion()


func _on_player_end_turn() -> void:
	if sys.state.game_over or Dialogic.current_timeline != null or visual_queue.is_playing:
		return

	var pre_state: BattleState = sys.state.clone()
	sys.end_turn(true)
	sys.start_turn(false)
	EnemyAI.execute_turn(sys)

	if not sys.state.game_over:
		sys.end_turn(false)
		sys.start_turn(true)

	var cmds: Array[VisualCommand] = sys.pop_commands()
	await visual_queue.play_commands(cmds, pre_state, sys.state)
	_check_battle_completion()
	if not sys.state.game_over:
		var low_hp_threshold: int = ceili(float(sys.state.enemy_max_hp) * 0.5)
		if sys.state.enemy_hp <= low_hp_threshold:
			EventBus.battle_event_triggered.emit("boss_low_hp")
		if sys.state.has_player_active_env():
			EventBus.battle_event_triggered.emit("player_env_activated")


func _check_battle_completion() -> void:
	if not sys.state.game_over or battle_result_processed:
		return
	battle_result_processed = true

	if sys.state.player_won:
		var reward: Dictionary = GameDirector.claim_boss_victory(current_boss)
		board_view.set_victory_reward(reward)
		if current_boss != null and current_boss.post_victory_dtl != "" and ResourceLoader.exists(current_boss.post_victory_dtl):
			_enqueue_timeline(current_boss.post_victory_dtl)
	board_view.refresh_all()


func _on_toggle_boss_view(show_boss: bool) -> void:
	boss_view.visible = show_boss
	board_view.visible = not show_boss
	if show_boss:
		boss_view.refresh_stats(sys.state)


func _on_battle_event(event_id: String) -> void:
	if triggered_events.has(event_id):
		return
	var timeline_path: String = current_boss.get_event_timeline(event_id) if current_boss != null else "res://vn/boss_phase2.dtl"
	if timeline_path == "" or not ResourceLoader.exists(timeline_path):
		return
	triggered_events[event_id] = true
	_enqueue_timeline(timeline_path)


func _enqueue_timeline(timeline_path: String) -> void:
	pending_timelines.append(timeline_path)
	if not is_timeline_playing and Dialogic.current_timeline == null:
		_play_next_timeline()


func _play_next_timeline() -> void:
	if pending_timelines.is_empty():
		is_timeline_playing = false
		_on_toggle_boss_view(false)
		return

	is_timeline_playing = true
	var next_path: String = pending_timelines.pop_front()
	if visual_queue != null and visual_queue.is_playing:
		await visual_queue.queue_finished
	_on_toggle_boss_view(true)
	Dialogic.start(next_path)
	Dialogic.timeline_ended.connect(_on_timeline_finished, CONNECT_ONE_SHOT)


func _on_timeline_finished() -> void:
	if not pending_timelines.is_empty():
		_play_next_timeline()
	else:
		is_timeline_playing = false
		_on_toggle_boss_view(false)
