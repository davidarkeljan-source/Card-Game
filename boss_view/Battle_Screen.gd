class_name BattleScreen
extends Control

const BOARD_PEEK_RATIO: float = 0.17
const PAN_DURATION: float = 0.48

@onready var board_view: BoardView = $BoardView
@onready var boss_view: BossView = $BossView

var sys: ActionSystem
var visual_queue: VisualQueue
var current_boss: BossDefinition
var triggered_events: Dictionary = {}
var battle_result_processed: bool = false
var pending_timelines: Array[String] = []
var is_timeline_playing: bool = false
var is_boss_view_active: bool = false
var board_edge_btn: Button
var _camera_tween: Tween = null


func _ready() -> void:
	clip_contents = true
	board_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	boss_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if board_view.get_index() < boss_view.get_index():
		move_child(board_view, boss_view.get_index())
	_build_board_edge_overlay()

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


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_camera_layout(is_boss_view_active)


func _build_board_edge_overlay() -> void:
	board_edge_btn = Button.new()
	var hint_txt: String = tr("UI_BOSS_BOARD_EDGE_HINT")
	if hint_txt == "UI_BOSS_BOARD_EDGE_HINT":
		hint_txt = tr("UI_BOSS_BACK")
	board_edge_btn.text = hint_txt
	board_edge_btn.add_theme_font_size_override("font_size", 15)
	board_edge_btn.visible = false
	board_edge_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	board_edge_btn.modulate = Color(1.0, 1.0, 1.0, 0.92)
	board_edge_btn.pressed.connect(func() -> void:
		if Dialogic.current_timeline == null and not is_timeline_playing:
			EventBus.toggle_boss_view_requested.emit(false)
	)
	add_child(board_edge_btn)


func _get_peek_height() -> float:
	var h: float = size.y if size.y > 0.0 else 720.0
	return clampf(h * BOARD_PEEK_RATIO, 96.0, 140.0)


func _get_travel_y() -> float:
	var h: float = size.y if size.y > 0.0 else 720.0
	return maxf(240.0, h - _get_peek_height())


func _apply_camera_layout(show_boss: bool) -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()

	var w: float = size.x if size.x > 0.0 else 1280.0
	var h: float = size.y if size.y > 0.0 else 720.0
	var travel_y: float = _get_travel_y()
	var peek_h: float = _get_peek_height()

	board_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	boss_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	board_view.size = Vector2(w, h)
	boss_view.size = Vector2(w, h)
	boss_view.update_scene_layout()

	if show_boss:
		boss_view.visible = true
		boss_view.set_hud_visible(true)
		boss_view.position = Vector2(0.0, 0.0)
		board_view.position = Vector2(0.0, travel_y)
		board_edge_btn.position = Vector2(0.0, travel_y)
		board_edge_btn.size = Vector2(w, peek_h)
		board_edge_btn.visible = (Dialogic.current_timeline == null and not is_timeline_playing)
	else:
		boss_view.position = Vector2(0.0, -travel_y)
		boss_view.set_hud_visible(false)
		boss_view.visible = false
		board_view.position = Vector2(0.0, 0.0)
		board_edge_btn.visible = false


func _pan_camera_to_boss(show_boss: bool) -> void:
	if is_boss_view_active == show_boss and boss_view.visible == show_boss:
		boss_view.set_hud_visible(show_boss)
		board_edge_btn.visible = show_boss and (Dialogic.current_timeline == null and not is_timeline_playing)
		return

	is_boss_view_active = show_boss
	var w: float = size.x if size.x > 0.0 else 1280.0
	var h: float = size.y if size.y > 0.0 else 720.0
	var travel_y: float = _get_travel_y()
	var peek_h: float = _get_peek_height()

	board_view.size = Vector2(w, h)
	boss_view.size = Vector2(w, h)
	boss_view.update_scene_layout()

	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()

	if show_boss:
		boss_view.refresh_stats(sys.state)
		if not boss_view.visible:
			boss_view.position = Vector2(0.0, -travel_y)
			boss_view.visible = true
		boss_view.set_hud_visible(true)
		board_edge_btn.position = Vector2(0.0, travel_y)
		board_edge_btn.size = Vector2(w, peek_h)
		board_edge_btn.visible = false

		_camera_tween = create_tween().set_parallel(true)
		_camera_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_camera_tween.tween_property(boss_view, "position:y", 0.0, PAN_DURATION)
		_camera_tween.tween_property(board_view, "position:y", travel_y, PAN_DURATION)
		await _camera_tween.finished
		board_edge_btn.visible = (Dialogic.current_timeline == null and not is_timeline_playing)
	else:
		board_edge_btn.visible = false
		boss_view.set_hud_visible(false)
		_camera_tween = create_tween().set_parallel(true)
		_camera_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_camera_tween.tween_property(boss_view, "position:y", -travel_y, PAN_DURATION)
		_camera_tween.tween_property(board_view, "position:y", 0.0, PAN_DURATION)
		await _camera_tween.finished
		if not is_boss_view_active:
			boss_view.visible = false


func _start_campaign_battle() -> void:
	GameData.ensure_loaded()
	current_boss = GameDirector.get_current_boss()
	boss_view.set_boss(current_boss)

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
	if sys.state.game_over or Dialogic.current_timeline != null or visual_queue.is_playing or is_timeline_playing:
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


func _on_visual_queue_finished() -> void:
	if sys == null or sys.state == null:
		return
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
	if sys == null or sys.state == null or not sys.state.game_over or battle_result_processed:
		return
	battle_result_processed = true

	if sys.state.player_won:
		var reward: Dictionary = GameDirector.claim_boss_victory(current_boss)
		board_view.set_victory_reward(reward)
		if current_boss != null and current_boss.post_victory_dtl != "" and ResourceLoader.exists(current_boss.post_victory_dtl):
			_enqueue_timeline(current_boss.post_victory_dtl)

	board_view.refresh_all()
	if not is_timeline_playing and pending_timelines.is_empty() and is_boss_view_active:
		_pan_camera_to_boss(false)


func _on_toggle_boss_view(show_boss: bool) -> void:
	if Dialogic.current_timeline != null or is_timeline_playing:
		return
	await _pan_camera_to_boss(show_boss)


func _on_battle_event(event_id: String) -> void:
	if triggered_events.has(event_id):
		return
	var timeline_path: String = current_boss.get_event_timeline(event_id) if current_boss != null else ""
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
		boss_view.set_dialogue_mode(false)
		await _pan_camera_to_boss(false)
		return

	is_timeline_playing = true
	var next_path: String = pending_timelines.pop_front()
	if visual_queue != null and visual_queue.is_playing:
		await visual_queue.queue_finished

	boss_view.set_dialogue_mode(true)
	await _pan_camera_to_boss(true)
	Dialogic.start(next_path)
	Dialogic.timeline_ended.connect(_on_timeline_finished, CONNECT_ONE_SHOT)


func _on_timeline_finished() -> void:
	if not pending_timelines.is_empty():
		_play_next_timeline()
	else:
		is_timeline_playing = false
		boss_view.set_dialogue_mode(false)
		await _pan_camera_to_boss(false)
