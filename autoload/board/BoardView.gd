class_name BoardView
extends Control

signal end_turn_pressed

const SLOT_SCENE: PackedScene = preload("res://board/board_slot.tscn")
const CARD_SCENE: PackedScene = preload("res://board/card_widget.tscn")
const MAX_LOG_ENTRIES: int = 35

var sys: ActionSystem
var display_state: BattleState = null
var visual_queue: VisualQueue = null
var selected_hand_index: int = -1
var selected_player_slot: int = -1
var selected_spell_caster_slot: int = -1
var last_inspected_card: CardInstance = null
var victory_reward_claimed: bool = false
var log_history: Array[String] = []
var is_log_expanded: bool = false

var top_hud_label: Label
var log_label: Label
var log_toggle_btn: Button
var log_drawer_panel: PanelContainer
var log_history_vbox: VBoxContainer
var hint_label: Label
var hand_count_label: Label
var altar_label: Label
var altar_activate_btn: Button
var enemy_deck_label: Label
var enemy_discard_label: Label
var player_deck_label: Label
var player_discard_label: Label
var enemy_hero_btn: Button
var return_hub_btn: Button
var context_spell_btn: Button
var inspect_btn: Button
var enemy_row: HBoxContainer
var player_row: HBoxContainer
var hand_row: HBoxContainer
var inspect_popup: CardInspectPopup

var enemy_slots: Array[BoardSlot] = []
var player_slots: Array[BoardSlot] = []


func setup_view(p_sys: ActionSystem) -> void:
	sys = p_sys
	if not EventBus.battle_log_message.is_connected(_on_battle_log_message):
		EventBus.battle_log_message.connect(_on_battle_log_message)
	_build_ui()
	refresh_all()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.13, 0.15, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 5)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	# Верхняя панель HUD и навигации
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	top_hud_label = Label.new()
	top_hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hud_label.clip_text = true
	top_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_hud_label)

	return_hub_btn = Button.new()
	return_hub_btn.text = tr("UI_BATTLE_RETURN_HUB")
	return_hub_btn.custom_minimum_size = Vector2(150, 42)
	return_hub_btn.visible = false
	return_hub_btn.pressed.connect(func() -> void:
		if not _is_input_locked():
			GameDirector.go_to_hub()
	)
	top_bar.add_child(return_hub_btn)

	enemy_hero_btn = Button.new()
	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % sys.state.enemy_hp
	enemy_hero_btn.custom_minimum_size = Vector2(175, 42)
	enemy_hero_btn.pressed.connect(_on_enemy_hero_clicked)
	enemy_hero_btn.set_drag_forwarding(Callable(), _can_drop_on_boss_btn, _drop_on_boss_btn)
	top_bar.add_child(enemy_hero_btn)

	var boss_view_btn := Button.new()
	boss_view_btn.text = tr("UI_BATTLE_BOSS_VIEW")
	boss_view_btn.custom_minimum_size = Vector2(138, 42)
	boss_view_btn.pressed.connect(func() -> void:
		if not _is_input_locked():
			EventBus.toggle_boss_view_requested.emit(true)
	)
	top_bar.add_child(boss_view_btn)

	var end_btn := Button.new()
	end_btn.text = tr("UI_BATTLE_END_TURN")
	end_btn.custom_minimum_size = Vector2(138, 42)
	end_btn.pressed.connect(func() -> void:
		if _is_input_locked():
			return
		_clear_selection()
		end_turn_pressed.emit()
	)
	top_bar.add_child(end_btn)

	# Строка текущего события + кнопка разворачивания истории боя
	var log_bar := HBoxContainer.new()
	log_bar.add_theme_constant_override("separation", 8)
	log_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(log_bar)

	log_label = Label.new()
	log_label.text = tr("UI_BATTLE_LOG_EMPTY")
	log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_label.clip_text = true
	log_label.modulate = Color(0.78, 0.90, 1.0, 1.0)
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_bar.add_child(log_label)

	log_toggle_btn = Button.new()
	log_toggle_btn.text = tr("UI_BATTLE_LOG_EXPAND")
	log_toggle_btn.custom_minimum_size = Vector2(118, 28)
	log_toggle_btn.pressed.connect(_on_toggle_log_history)
	log_bar.add_child(log_toggle_btn)

	# Центральная арена: слева компактный Алтарь, по центру 7+7 ячеек, справа колода/сброс
	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.add_theme_constant_override("separation", 8)
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(mid_hbox)

	var altar_panel := PanelContainer.new()
	altar_panel.custom_minimum_size = Vector2(156, 0)
	altar_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(altar_panel)

	var altar_vbox := VBoxContainer.new()
	altar_vbox.add_theme_constant_override("separation", 6)
	altar_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	altar_panel.add_child(altar_vbox)

	altar_label = Label.new()
	altar_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	altar_label.custom_minimum_size = Vector2(142, 0)
	altar_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	altar_label.add_theme_font_size_override("font_size", 12)
	altar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	altar_vbox.add_child(altar_label)

	altar_activate_btn = Button.new()
	altar_activate_btn.text = tr("UI_BATTLE_ALTAR_ACTIVATE")
	altar_activate_btn.custom_minimum_size = Vector2(0, 40)
	altar_activate_btn.clip_text = true
	altar_activate_btn.add_theme_font_size_override("font_size", 12)
	altar_activate_btn.pressed.connect(_on_activate_altar_pressed)
	altar_vbox.add_child(altar_activate_btn)

	var lanes_vbox := VBoxContainer.new()
	lanes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lanes_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lanes_vbox.add_theme_constant_override("separation", 8)
	lanes_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(lanes_vbox)

	enemy_row = HBoxContainer.new()
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.add_theme_constant_override("separation", 6)
	enemy_row.mouse_filter = Control.MOUSE_FILTER_PASS
	lanes_vbox.add_child(enemy_row)

	player_row = HBoxContainer.new()
	player_row.alignment = BoxContainer.ALIGNMENT_CENTER
	player_row.add_theme_constant_override("separation", 6)
	player_row.mouse_filter = Control.MOUSE_FILTER_PASS
	lanes_vbox.add_child(player_row)

	for i in range(sys.state.config.board_slots_per_side):
		var e_slot: BoardSlot = SLOT_SCENE.instantiate()
		e_slot.slot_index = i
		e_slot.is_player_side = false
		e_slot.slot_clicked.connect(_on_slot_clicked)
		e_slot.unit_attack_dropped.connect(_on_unit_attack_dropped)
		e_slot.unit_spell_dropped.connect(_on_unit_spell_dropped)
		enemy_row.add_child(e_slot)
		enemy_slots.append(e_slot)

		var p_slot: BoardSlot = SLOT_SCENE.instantiate()
		p_slot.slot_index = i
		p_slot.is_player_side = true
		p_slot.slot_clicked.connect(_on_slot_clicked)
		p_slot.spell_button_clicked.connect(_on_slot_spell_clicked)
		p_slot.hand_card_dropped.connect(_on_hand_card_dropped)
		p_slot.unit_spell_dropped.connect(_on_unit_spell_dropped)
		player_row.add_child(p_slot)
		player_slots.append(p_slot)

	# Правая колонка: зоны колод и сбросов врага и игрока
	var piles_panel := PanelContainer.new()
	piles_panel.custom_minimum_size = Vector2(126, 0)
	piles_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hbox.add_child(piles_panel)

	var piles_vbox := VBoxContainer.new()
	piles_vbox.add_theme_constant_override("separation", 6)
	piles_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_panel.add_child(piles_vbox)

	enemy_deck_label = Label.new()
	enemy_deck_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_deck_label.add_theme_font_size_override("font_size", 12)
	enemy_deck_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_vbox.add_child(enemy_deck_label)

	enemy_discard_label = Label.new()
	enemy_discard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemy_discard_label.add_theme_font_size_override("font_size", 12)
	enemy_discard_label.modulate = Color(0.80, 0.82, 0.88, 0.9)
	enemy_discard_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_vbox.add_child(enemy_discard_label)

	var piles_spacer := Control.new()
	piles_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	piles_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_vbox.add_child(piles_spacer)

	player_deck_label = Label.new()
	player_deck_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_deck_label.add_theme_font_size_override("font_size", 12)
	player_deck_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_vbox.add_child(player_deck_label)

	player_discard_label = Label.new()
	player_discard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player_discard_label.add_theme_font_size_override("font_size", 12)
	player_discard_label.modulate = Color(0.80, 0.82, 0.88, 0.9)
	player_discard_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_vbox.add_child(player_discard_label)

	# Нижняя панель: счётчик руки, подсказка, контекстная кнопка умения и Осмотр
	var hand_header := HBoxContainer.new()
	hand_header.add_theme_constant_override("separation", 8)
	hand_header.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(hand_header)

	hand_count_label = Label.new()
	hand_count_label.custom_minimum_size = Vector2(120, 0)
	hand_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_header.add_child(hand_count_label)

	hint_label = Label.new()
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.clip_text = true
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_header.add_child(hint_label)

	context_spell_btn = Button.new()
	context_spell_btn.custom_minimum_size = Vector2(240, 42)
	context_spell_btn.visible = false
	context_spell_btn.pressed.connect(_on_context_spell_pressed)
	hand_header.add_child(context_spell_btn)

	inspect_btn = Button.new()
	inspect_btn.text = tr("UI_SHOP_INSPECT")
	inspect_btn.custom_minimum_size = Vector2(115, 42)
	inspect_btn.disabled = true
	inspect_btn.pressed.connect(func() -> void:
		if not _is_input_locked() and last_inspected_card != null:
			inspect_popup.show_card_instance(last_inspected_card)
	)
	hand_header.add_child(inspect_btn)

	hand_row = HBoxContainer.new()
	hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_row.custom_minimum_size = Vector2(0, 184)
	hand_row.add_theme_constant_override("separation", 6)
	hand_row.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(hand_row)

	# Сворачиваемое окно истории событий боя
	log_drawer_panel = PanelContainer.new()
	log_drawer_panel.visible = false
	log_drawer_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	log_drawer_panel.offset_left = -430
	log_drawer_panel.offset_top = 80
	log_drawer_panel.offset_right = -12
	log_drawer_panel.offset_bottom = 360
	log_drawer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(log_drawer_panel)

	var log_scroll := ScrollContainer.new()
	log_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	log_drawer_panel.add_child(log_scroll)

	log_history_vbox = VBoxContainer.new()
	log_history_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_history_vbox.add_theme_constant_override("separation", 4)
	log_history_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_scroll.add_child(log_history_vbox)

	inspect_popup = CardInspectPopup.new()
	add_child(inspect_popup)


func refresh_all() -> void:
	var st: BattleState = display_state if display_state != null else sys.state
	top_hud_label.text = tr("UI_BATTLE_HUD") % [
		st.turn_number, st.player_hp, st.player_mana, st.player_max_mana, st.player_deck.size()
	]
	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % st.enemy_hp
	hand_count_label.text = tr("UI_BATTLE_HAND") % [st.player_hand.size(), st.config.hand_limit]

	enemy_deck_label.text = tr("UI_PILE_ENEMY_DECK") % st.enemy_deck.size()
	enemy_discard_label.text = tr("UI_PILE_ENEMY_DISCARD") % st.enemy_discard.size()
	player_deck_label.text = tr("UI_PILE_PLAYER_DECK") % st.player_deck.size()
	player_discard_label.text = tr("UI_PILE_PLAYER_DISCARD") % st.player_discard.size()

	var env_lines: Array[String] = [tr("UI_BATTLE_ALTAR_TITLE")]
	if st.player_prepared_env != null:
		env_lines.append(tr("UI_ALTAR_CARD") % tr(st.player_prepared_env.name_key))
		env_lines.append(tr("UI_ALTAR_COMPACT_CHARGE") % [st.player_prepared_env.current_progress, st.player_prepared_env.target_count])
		if st.player_prepared_env.is_ready_to_activate():
			env_lines.append(tr("UI_ALTAR_COMPACT_READY"))
		elif not st.can_accumulate_env_progress():
			env_lines.append(tr("UI_ALTAR_WAITING"))
		altar_activate_btn.disabled = not st.player_prepared_env.is_ready_to_activate()
	else:
		altar_activate_btn.disabled = true

	var p_env_str: String = (tr("UI_ALTAR_HALF_FMT") % [tr(st.player_half_env.name_key), st.player_half_env.remaining_turns]) if st.player_half_env != null else tr("UI_ALTAR_EMPTY")
	var e_env_str: String = (tr("UI_ALTAR_HALF_FMT") % [tr(st.enemy_half_env.name_key), st.enemy_half_env.remaining_turns]) if st.enemy_half_env != null else tr("UI_ALTAR_EMPTY")
	var active_env: ZoneEffect = st.enemy_half_env if st.enemy_half_env != null else st.player_half_env
	if active_env != null:
		env_lines.append(tr("UI_ALTAR_ACTIVE") % [tr(active_env.name_key), p_env_str, e_env_str])
	else:
		env_lines.append(tr("UI_ALTAR_NONE"))
	altar_label.text = "\n".join(env_lines)

	for i in range(player_slots.size()):
		player_slots[i].set_unit(st.player_board[i], st.player_mana)
		player_slots[i].set_highlighted(false)
		player_slots[i].set_drop_target_highlight(false)
		enemy_slots[i].set_unit(st.enemy_board[i], st.enemy_mana)
		enemy_slots[i].set_highlighted(false)
		enemy_slots[i].set_drop_target_highlight(false)

	if selected_hand_index != -1:
		for p_slot in player_slots:
			if p_slot.unit == null:
				p_slot.set_drop_target_highlight(true)

	if selected_player_slot != -1 and selected_player_slot < player_slots.size():
		player_slots[selected_player_slot].set_highlighted(true)

	if selected_spell_caster_slot != -1 and selected_spell_caster_slot < player_slots.size():
		player_slots[selected_spell_caster_slot].set_highlighted(true)
		for p_slot in player_slots:
			if p_slot.unit != null and _can_spell_target_slot(p_slot):
				p_slot.set_drop_target_highlight(true)
		for e_slot in enemy_slots:
			if e_slot.unit != null and _can_spell_target_slot(e_slot):
				e_slot.set_drop_target_highlight(true)

	_refresh_context_spell_button(st)

	for child in hand_row.get_children():
		child.queue_free()

	for i in range(st.player_hand.size()):
		var c: CardInstance = st.player_hand[i]
		var widget: CardWidget = CARD_SCENE.instantiate()
		hand_row.add_child(widget)
		widget.setup_card(i, c)
		widget.set_selected(i == selected_hand_index)
		widget.card_clicked.connect(_on_hand_card_clicked)

	inspect_btn.disabled = (last_inspected_card == null)

	if st.game_over:
		return_hub_btn.visible = true
		if st.player_won:
			if GameDirector.last_battle_reward.is_empty() and not victory_reward_claimed:
				victory_reward_claimed = true
				var boss_def: BossDefinition = GameDirector.get_current_boss()
				if boss_def != null:
					GameDirector.claim_boss_victory(boss_def)
				else:
					SaveManager.gold += 50
					SaveManager.save_game()
			if not GameDirector.last_battle_reward.is_empty():
				var gold_won: int = int(GameDirector.last_battle_reward.get("gold", 0))
				var env_unlocked: String = str(GameDirector.last_battle_reward.get("env_id", ""))
				var env_suffix: String = ""
				if env_unlocked != "":
					var z_obj: ZoneEffect = GameData.get_environment(env_unlocked)
					var env_name: String = tr(z_obj.name_key) if z_obj != null else env_unlocked
					env_suffix = tr("UI_WIN_ENV_UNLOCKED") % env_name
				hint_label.text = tr("UI_WIN_REWARD_HINT") % [gold_won, env_suffix]
			else:
				hint_label.text = tr("UI_WIN_REWARD_HINT") % [50, ""]
		else:
			hint_label.text = tr("UI_LOSE_HINT")
	elif selected_hand_index != -1:
		hint_label.text = tr("UI_HINT_HAND")
	elif selected_spell_caster_slot != -1:
		hint_label.text = tr("UI_HINT_SPELL")
	elif selected_player_slot != -1:
		hint_label.text = tr("UI_HINT_ATTACK")
	else:
		hint_label.text = tr("UI_HINT_IDLE")


func _refresh_context_spell_button(st: BattleState) -> void:
	if st.game_over or not st.is_player_turn:
		context_spell_btn.visible = false
		return

	if selected_spell_caster_slot != -1:
		context_spell_btn.visible = true
		context_spell_btn.disabled = false
		context_spell_btn.text = tr("UI_CTX_CANCEL_TARGET")
		return

	if selected_player_slot != -1 and selected_player_slot < st.player_board.size():
		var unit: CardInstance = st.player_board[selected_player_slot]
		if unit != null and unit.bound_spell != null:
			context_spell_btn.visible = true
			var sp_name: String = tr(unit.bound_spell.name_key)
			if unit.spell_cooldown_left > 0:
				context_spell_btn.text = tr("UI_CTX_SPELL_CD") % [sp_name, unit.spell_cooldown_left]
				context_spell_btn.disabled = true
			else:
				var pwr: int = unit.get_bound_spell_power()
				context_spell_btn.text = tr("UI_CTX_CAST_SPELL") % [sp_name, unit.bound_spell.mana_cost, pwr]
				context_spell_btn.disabled = not unit.can_cast_bound_spell(st.player_mana)
			return

	context_spell_btn.visible = false


func _on_context_spell_pressed() -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if selected_spell_caster_slot != -1:
		selected_spell_caster_slot = -1
		refresh_all()
		return
	if selected_player_slot != -1 and selected_player_slot < player_slots.size():
		_on_slot_spell_clicked(player_slots[selected_player_slot])


func _on_battle_log_message(text: String) -> void:
	if log_label != null:
		log_label.text = text
	log_history.append(text)
	if log_history.size() > MAX_LOG_ENTRIES:
		log_history.remove_at(0)
	_rebuild_log_history_ui()


func _rebuild_log_history_ui() -> void:
	if log_history_vbox == null:
		return
	for child in log_history_vbox.get_children():
		child.queue_free()
	for entry in log_history:
		var lbl := Label.new()
		lbl.text = "• " + entry
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		log_history_vbox.add_child(lbl)


func _on_toggle_log_history() -> void:
	is_log_expanded = not is_log_expanded
	log_drawer_panel.visible = is_log_expanded
	log_toggle_btn.text = tr("UI_BATTLE_LOG_COLLAPSE" if is_log_expanded else "UI_BATTLE_LOG_EXPAND")


func _is_input_locked() -> bool:
	if Dialogic.current_timeline != null:
		return true
	if visual_queue != null and visual_queue.is_playing:
		return true
	return false


func _on_player_action_done(pre_state: BattleState) -> void:
	if visual_queue != null:
		await visual_queue.play_commands(sys.pop_commands(), pre_state, sys.state)
	else:
		BossMoodEvaluator.evaluate(sys.state)
		refresh_all()

	if not sys.state.game_over:
		var hp_ratio: float = float(sys.state.enemy_hp) / float(maxi(1, sys.state.enemy_max_hp))
		if hp_ratio <= 0.5:
			EventBus.battle_event_triggered.emit("boss_low_hp")
		elif sys.state.has_player_active_env():
			EventBus.battle_event_triggered.emit("player_env_activated")


func _on_hand_card_clicked(widget: CardWidget) -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var idx: int = widget.hand_index
	selected_hand_index = -1 if selected_hand_index == idx else idx
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	last_inspected_card = widget.card if selected_hand_index != -1 else null
	refresh_all()


func _on_slot_spell_clicked(slot: BoardSlot) -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if not slot.is_player_side or slot.unit == null:
		return
	last_inspected_card = slot.unit
	if not slot.unit.can_cast_bound_spell(sys.state.player_mana):
		refresh_all()
		return

	var tt: SpellDefinition.TargetType = slot.unit.bound_spell.target_type
	if tt == SpellDefinition.TargetType.NONE or tt == SpellDefinition.TargetType.ALL_ENEMIES:
		var pre_state: BattleState = sys.state.clone()
		if sys.cast_unit_spell(true, slot.slot_index, -1):
			_clear_selection()
			_on_player_action_done(pre_state)
		return

	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1 if selected_spell_caster_slot == slot.slot_index else slot.slot_index
	refresh_all()


func _can_spell_target_slot(slot: BoardSlot) -> bool:
	var caster: CardInstance = sys.state.player_board[selected_spell_caster_slot]
	if caster == null or caster.bound_spell == null:
		return false
	match caster.bound_spell.target_type:
		SpellDefinition.TargetType.ENEMY_UNIT:
			return not slot.is_player_side
		SpellDefinition.TargetType.ALLY_UNIT:
			return slot.is_player_side
		SpellDefinition.TargetType.ANY_UNIT:
			return true
		_:
			return false


func _on_slot_clicked(slot: BoardSlot) -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return

	if selected_hand_index != -1:
		if slot.is_player_side and slot.unit == null:
			var pre_summon: BattleState = sys.state.clone()
			if sys.play_creature(true, selected_hand_index, slot.slot_index):
				_clear_selection()
				_on_player_action_done(pre_summon)
		return

	if selected_spell_caster_slot != -1:
		if slot.unit != null and _can_spell_target_slot(slot):
			var pre_spell: BattleState = sys.state.clone()
			if sys.cast_unit_spell(true, selected_spell_caster_slot, slot.unit.instance_id):
				_clear_selection()
				_on_player_action_done(pre_spell)
		return

	if slot.is_player_side and slot.unit != null:
		selected_hand_index = -1
		selected_spell_caster_slot = -1
		selected_player_slot = -1 if selected_player_slot == slot.slot_index else slot.slot_index
		last_inspected_card = slot.unit
		refresh_all()
		return

	if not slot.is_player_side and selected_player_slot != -1 and slot.unit != null:
		var pre_atk: BattleState = sys.state.clone()
		if sys.attack(true, selected_player_slot, slot.slot_index):
			_clear_selection()
			_on_player_action_done(pre_atk)
		return

	if not slot.is_player_side and slot.unit != null:
		last_inspected_card = slot.unit
		refresh_all()


func _on_hand_card_dropped(hand_index: int, target_slot_index: int) -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre_summon: BattleState = sys.state.clone()
	if sys.play_creature(true, hand_index, target_slot_index):
		_clear_selection()
		_on_player_action_done(pre_summon)


func _on_unit_attack_dropped(attacker_slot_index: int, target_slot_index: int) -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre_atk: BattleState = sys.state.clone()
	if sys.attack(true, attacker_slot_index, target_slot_index):
		_clear_selection()
		_on_player_action_done(pre_atk)


func _on_unit_spell_dropped(caster_slot_index: int, target_slot_index: int) -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var target_unit: CardInstance = null
	if target_slot_index >= 0 and target_slot_index < enemy_slots.size():
		if enemy_slots[target_slot_index].unit != null:
			target_unit = enemy_slots[target_slot_index].unit
	if target_unit == null and target_slot_index >= 0 and target_slot_index < player_slots.size():
		target_unit = player_slots[target_slot_index].unit
	if target_unit == null:
		return
	var pre_spell: BattleState = sys.state.clone()
	if sys.cast_unit_spell(true, caster_slot_index, target_unit.instance_id):
		_clear_selection()
		_on_player_action_done(pre_spell)


func _can_drop_on_boss_btn(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d := data as Dictionary
	var drag_type: String = str(d.get("type", ""))
	if drag_type == "board_attack":
		return true
	if drag_type == "unit_spell":
		return int(d.get("target_type", -1)) == SpellDefinition.TargetType.ENEMY_HERO
	return false


func _drop_on_boss_btn(_at_position: Vector2, data: Variant) -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if not (data is Dictionary):
		return
	var d := data as Dictionary
	var drag_type: String = str(d.get("type", ""))
	if drag_type == "board_attack":
		var atk_slot: int = int(d.get("slot_index", -1))
		var pre_atk: BattleState = sys.state.clone()
		if sys.attack(true, atk_slot, -1):
			_clear_selection()
			_on_player_action_done(pre_atk)
	elif drag_type == "unit_spell":
		var caster_slot: int = int(d.get("caster_slot", -1))
		var pre_spell: BattleState = sys.state.clone()
		if sys.cast_unit_spell(true, caster_slot, -1):
			_clear_selection()
			_on_player_action_done(pre_spell)


func _on_enemy_hero_clicked() -> void:
	if _is_input_locked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if selected_spell_caster_slot != -1:
		var caster: CardInstance = sys.state.player_board[selected_spell_caster_slot]
		if caster != null and caster.bound_spell != null and caster.bound_spell.target_type == SpellDefinition.TargetType.ENEMY_HERO:
			var pre_spell: BattleState = sys.state.clone()
			if sys.cast_unit_spell(true, selected_spell_caster_slot, -1):
				_clear_selection()
				_on_player_action_done(pre_spell)
		return
	if selected_player_slot != -1:
		var pre_atk: BattleState = sys.state.clone()
		if sys.attack(true, selected_player_slot, -1):
			_clear_selection()
			_on_player_action_done(pre_atk)


func _on_activate_altar_pressed() -> void:
	if _is_input_locked():
		return
	var pre_env: BattleState = sys.state.clone()
	if sys.activate_prepared_environment(true):
		_on_player_action_done(pre_env)


func _clear_selection() -> void:
	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	last_inspected_card = null
