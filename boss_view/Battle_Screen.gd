class_name BattleScreen
extends Control

signal _camera_transition_finished

const PAN_DURATION: float = 0.42

@onready var board_view: BoardView = $BoardView
@onready var boss_view: BossView = $BossView

var board_vp_container: SubViewportContainer
var board_vp: SubViewport
var sys: ActionSystem
var visual_queue: VisualQueue
var current_boss: BossDefinition
var triggered_events: Dictionary = {}
var battle_result_processed: bool = false
var pending_timelines: Array[String] = []
var is_timeline_playing: bool = false
var is_boss_view_active: bool = false
var _camera_tween: Tween = null
var _camera_gen: int = 0
var _is_exiting: bool = false


func _ready() -> void:
	clip_contents = true
	_wrap_board_in_subviewport()

	visual_queue = VisualQueue.new()
	visual_queue.board_view = board_view
	visual_queue.boss_view = boss_view
	add_child(visual_queue)

	visual_queue.queue_finished.connect(_on_visual_queue_finished)
	EventBus.toggle_boss_view_requested.connect(_on_toggle_boss_view)
	EventBus.battle_event_triggered.connect(_on_battle_event)
	board_view.end_turn_pressed.connect(_on_player_end_turn)

	_apply_camera_layout(false)
	_start_campaign_battle()


func _exit_tree() -> void:
	disable_subviewport_input()
	AssetCache.clear_battle_cache()

func _sync_board_vp_update_mode() -> void:
	if board_vp == null or not is_instance_valid(board_vp):
		return
	if _is_exiting:
		board_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var can_pause_vp: bool = (
		is_boss_view_active
		and is_timeline_playing
		and _camera_tween == null
		and (visual_queue == null or not visual_queue.is_playing)
	)
	board_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if can_pause_vp else SubViewport.UPDATE_ALWAYS


func _cancel_camera_tween() -> void:
	_camera_gen += 1
	var had_tween: bool = _camera_tween != null
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	_camera_tween = null
	if had_tween:
		_camera_transition_finished.emit()


func _on_camera_tween_done(my_gen: int, show_boss: bool) -> void:
	if my_gen != _camera_gen:
		return
	_camera_tween = null
	if not _is_exiting and is_inside_tree():
		if show_boss:
			if is_boss_view_active:
				boss_view.set_hud_visible(true)
		else:
			if not is_boss_view_active:
				boss_view.visible = false
				if board_vp_container != null:
					board_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
				if board_vp != null:
					board_vp.gui_disable_input = false
		_sync_board_vp_update_mode()
	_camera_transition_finished.emit()


func disable_subviewport_input() -> void:
	_is_exiting = true
	_cancel_camera_tween()
	if board_vp_container != null and is_instance_valid(board_vp_container):
		board_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board_vp_container.set_process_input(false)
		board_vp_container.set_process_unhandled_input(false)
		board_vp_container.set_process_unhandled_key_input(false)
	if board_vp != null and is_instance_valid(board_vp):
		board_vp.gui_disable_input = true
		board_vp.set_process_input(false)
		board_vp.set_process_unhandled_input(false)
		board_vp.set_process_unhandled_key_input(false)
		if board_vp.is_inside_tree():
			board_vp.gui_release_focus()
	_sync_board_vp_update_mode()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready() and not _is_exiting:
		_apply_camera_layout(is_boss_view_active)


func _wrap_board_in_subviewport() -> void:
	board_vp_container = SubViewportContainer.new()
	board_vp_container.name = "BoardViewportContainer"
	board_vp_container.stretch = true
	board_vp_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	board_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(board_vp_container)
	move_child(board_vp_container, 0)

	board_vp = SubViewport.new()
	board_vp.name = "BoardSubViewport"
	board_vp.transparent_bg = false
	board_vp.handle_input_locally = false
	board_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	board_vp_container.add_child(board_vp)

	remove_child(board_view)
	board_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	board_vp.add_child(board_view)

	boss_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	boss_view.set_board_source(board_view, board_vp.get_texture())


func _apply_camera_layout(show_boss: bool) -> void:
	if _is_exiting:
		return
	_cancel_camera_tween()

	var w: float = size.x if size.x > 0.0 else 1920.0
	var h: float = size.y if size.y > 0.0 else 1080.0

	if board_vp_container != null:
		board_vp_container.position = Vector2.ZERO
		board_vp_container.size = Vector2(w, h)
		board_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE if show_boss else Control.MOUSE_FILTER_STOP
	if board_vp != null:
		board_vp.gui_disable_input = show_boss

	boss_view.position = Vector2.ZERO
	boss_view.size = Vector2(w, h)
	boss_view.update_scene_layout()

	if show_boss:
		boss_view.table_morph = 1.0
		boss_view.modulate = Color(1.0, 1.0, 1.0, 1.0)
		boss_view.visible = true
		boss_view.set_hud_visible(true)
		boss_view.sync_table_projection()
	else:
		boss_view.table_morph = 0.0
		boss_view.modulate = Color(1.0, 1.0, 1.0, 0.0)
		boss_view.set_hud_visible(false)
		boss_view.visible = false
	_sync_board_vp_update_mode()


func _pan_camera_to_boss(show_boss: bool) -> void:
	if _is_exiting or not is_inside_tree():
		return
	if is_boss_view_active == show_boss:
		if _camera_tween != null and _camera_tween.is_valid():
			await _camera_transition_finished
			return
		if boss_view.visible == show_boss:
			boss_view.set_hud_visible(show_boss)
			if board_vp_container != null:
				board_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE if show_boss else Control.MOUSE_FILTER_STOP
			if board_vp != null:
				board_vp.gui_disable_input = show_boss
			_sync_board_vp_update_mode()
			return

	_cancel_camera_tween()
	var my_gen: int = _camera_gen
	is_boss_view_active = show_boss
	var w: float = size.x if size.x > 0.0 else 1920.0
	var h: float = size.y if size.y > 0.0 else 1080.0

	if board_vp_container != null:
		board_vp_container.size = Vector2(w, h)
	boss_view.position = Vector2.ZERO
	boss_view.size = Vector2(w, h)
	boss_view.update_scene_layout()

	if show_boss:
		if board_vp_container != null:
			board_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if board_vp != null:
			board_vp.gui_disable_input = true
		boss_view.refresh_stats(sys.state)
		if not boss_view.visible:
			boss_view.modulate.a = 0.0
			boss_view.table_morph = 0.0
			boss_view.visible = true
		boss_view.sync_table_projection()
		boss_view.set_hud_visible(false)

		_camera_tween = create_tween().set_parallel(true)
		_camera_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_camera_tween.tween_property(boss_view, "modulate:a", 1.0, PAN_DURATION)
		_camera_tween.tween_property(boss_view, "table_morph", 1.0, PAN_DURATION)
	else:
		boss_view.set_hud_visible(false)
		_camera_tween = create_tween().set_parallel(true)
		_camera_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_camera_tween.tween_property(boss_view, "modulate:a", 0.0, PAN_DURATION)
		_camera_tween.tween_property(boss_view, "table_morph", 0.0, PAN_DURATION)

	_sync_board_vp_update_mode()
	_camera_tween.finished.connect(_on_camera_tween_done.bind(my_gen, show_boss), CONNECT_ONE_SHOT)
	await _camera_transition_finished
	if my_gen != _camera_gen or _is_exiting or not is_inside_tree():
		return


func _start_campaign_battle() -> void:
	GameData.ensure_loaded()
	current_boss = GameDirector.get_current_boss()

	var loaded_cfg: BattleConfig = load("res://data/default_battle_config.tres") as BattleConfig
	var config: BattleConfig = loaded_cfg if loaded_cfg != null else BattleConfig.new()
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

	boss_view.current_state = state
	boss_view.set_boss(current_boss)

	sys = ActionSystem.new(state, GameData.spells)
	for i in range(config.start_hand_size - 1):
		sys.draw_card(true)
		sys.draw_card(false)

	var pre_state: BattleState = state.clone()
	sys.start_turn(true)
	board_view.visual_queue = visual_queue
	board_view.setup_view(sys)
	if boss_view.current_config != null and boss_view.current_config.table_texture != null:
		board_view.set_table_texture(boss_view.current_config.table_texture)
	boss_view.set_board_source(board_view, board_vp.get_texture())
	boss_view.refresh_stats(state)
	boss_view.call_deferred("sync_table_projection")
	await visual_queue.play_commands(sys.pop_commands(), pre_state, state)
	if _is_exiting or not is_inside_tree():
		return
	_check_battle_completion()

func _on_player_end_turn() -> void:
	if (
		_is_exiting
		or sys.state.game_over
		or not sys.state.is_player_turn
		or Dialogic.current_timeline != null
		or visual_queue.is_playing
		or is_timeline_playing
	):
		return

	var pre_state: BattleState = sys.state.clone()
	sys.end_turn(true)
	sys.start_turn(false)
	var ai_logs: Array[String] = EnemyAI.execute_turn(sys)
	for entry in ai_logs:
		if entry != "":
			EventBus.battle_log_message.emit("[AI] %s" % entry)

	if not sys.state.game_over:
		sys.end_turn(false)
		sys.start_turn(true)

	var cmds: Array[VisualCommand] = sys.pop_commands()
	await visual_queue.play_commands(cmds, pre_state, sys.state)
	if _is_exiting or not is_inside_tree():
		return
	_check_battle_completion()

func _on_visual_queue_finished() -> void:
	if _is_exiting or not is_inside_tree() or sys == null or sys.state == null:
		return
	_sync_board_vp_update_mode()
	_check_battle_completion()
	if not sys.state.game_over:
		var low_hp_threshold: int = ceili(float(sys.state.enemy_max_hp) * 0.5)
		if sys.state.enemy_hp <= low_hp_threshold:
			EventBus.battle_event_triggered.emit("boss_low_hp")
		if _is_player_env_active(sys.state):
			EventBus.battle_event_triggered.emit("player_env_activated")


func _is_player_env_active(st: BattleState) -> bool:
	if st == null:
		return false
	var on_player_half: bool = st.player_half_env != null and st.player_half_env.owner_is_player
	var on_enemy_half: bool = st.enemy_half_env != null and st.enemy_half_env.owner_is_player
	return on_player_half or on_enemy_half


func _check_battle_completion() -> void:
	if _is_exiting or sys == null or sys.state == null or not sys.state.game_over or battle_result_processed:
		return
	battle_result_processed = true

	if sys.state.player_won:
		var reward: Dictionary = GameDirector.claim_boss_victory(current_boss)
		board_view.set_victory_reward(reward)
		if current_boss != null and current_boss.id != "" and bool(reward.get("first_clear", false)):
			if not SaveManager.unread_lore_char_ids.has(current_boss.id):
				SaveManager.unread_lore_char_ids.append(current_boss.id)
				SaveManager.save_game()
			EventBus.character_lore_updated.emit(current_boss.id)
		if current_boss != null and current_boss.post_victory_dtl != "" and ResourceLoader.exists(current_boss.post_victory_dtl):
			_enqueue_timeline(current_boss.post_victory_dtl)

	board_view.refresh_all()
	if not is_timeline_playing and pending_timelines.is_empty() and is_boss_view_active:
		_pan_camera_to_boss(false)

func _on_toggle_boss_view(show_boss: bool) -> void:
	if _is_exiting or Dialogic.current_timeline != null or is_timeline_playing:
		return
	await _pan_camera_to_boss(show_boss)


func _on_battle_event(event_id: String) -> void:
	if _is_exiting or triggered_events.has(event_id):
		return
	var timeline_path: String = current_boss.get_event_timeline(event_id) if current_boss != null else ""
	if timeline_path == "" or not ResourceLoader.exists(timeline_path):
		return
	triggered_events[event_id] = true
	_enqueue_timeline(timeline_path)


func _enqueue_timeline(timeline_path: String) -> void:
	if _is_exiting:
		return
	pending_timelines.append(timeline_path)
	if not is_timeline_playing and Dialogic.current_timeline == null:
		_play_next_timeline()


func _play_next_timeline() -> void:
	if _is_exiting or not is_inside_tree():
		return
	if pending_timelines.is_empty():
		is_timeline_playing = false
		_sync_board_vp_update_mode()
		boss_view.set_dialogue_mode(false)
		await _pan_camera_to_boss(false)
		return

	is_timeline_playing = true
	var next_path: String = pending_timelines.pop_front()
	if visual_queue != null and visual_queue.is_playing:
		await visual_queue.queue_finished
		if _is_exiting or not is_inside_tree():
			return

	boss_view.set_dialogue_mode(true)
	await _pan_camera_to_boss(true)
	if _is_exiting or not is_inside_tree():
		return
	_sync_board_vp_update_mode()
	Dialogic.start(next_path)
	if not Dialogic.timeline_ended.is_connected(_on_timeline_finished):
		Dialogic.timeline_ended.connect(_on_timeline_finished, CONNECT_ONE_SHOT)


func _on_timeline_finished() -> void:
	if _is_exiting or not is_inside_tree():
		return
	if not pending_timelines.is_empty():
		_play_next_timeline()
	else:
		is_timeline_playing = false
		_sync_board_vp_update_mode()
		boss_view.set_dialogue_mode(false)
		await _pan_camera_to_boss(false)
