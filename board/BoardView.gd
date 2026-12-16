class_name BoardView
extends Control

signal end_turn_pressed

const SLOT_SCENE: PackedScene = preload("res://board/board_slot.tscn")
const CARD_SCENE: PackedScene = preload("res://board/card_widget.tscn")

var sys: ActionSystem
var visual_queue: VisualQueue = null
var display_state: BattleState = null

var selected_hand_index: int = -1
var selected_player_slot: int = -1
var selected_spell_caster_slot: int = -1
var victory_reward_claimed: bool = false
var _last_victory_gold: int = 0
var _last_victory_env_id: String = ""

var top_hud_label: Label
var hint_label: Label
var hand_count_label: Label
var altar_label: Label
var altar_activate_btn: Button
var enemy_hero_btn: Button
var return_hub_btn: Button
var ctx_spell_btn: Button
var ctx_cancel_btn: Button
var inspect_btn: Button
var log_toggle_btn: Button
var log_panel: PanelContainer
var log_text_label: RichTextLabel
var _deck_info_label: Label
var _inspect_popup: CardInspectPopup

var enemy_row: HBoxContainer
var player_row: HBoxContainer
var hand_row: HBoxContainer

var enemy_slots: Array[BoardSlot] = []
var player_slots: Array[BoardSlot] = []
var hand_widgets: Array[CardWidget] = []
var _log_lines: Array[String] = []
var _log_expanded: bool = false


func setup_view(p_sys: ActionSystem) -> void:
	sys = p_sys
	if not EventBus.battle_log_message.is_connected(_on_battle_log_message):
		EventBus.battle_log_message.connect(_on_battle_log_message)
	_build_ui()
	refresh_all()


func set_victory_reward(reward: Dictionary) -> void:
	victory_reward_claimed = true
	_last_victory_gold = int(reward.get("gold", 0))
	_last_victory_env_id = str(reward.get("env_id", ""))


func _build_ui() -> void:
	for child in get_children():
		child.queue_free()
	enemy_slots.clear()
	player_slots.clear()
	hand_widgets.clear()

	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.13, 0.13, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.offset_left = 8.0
	root_vbox.offset_right = -8.0
	root_vbox.offset_top = 6.0
	root_vbox.offset_bottom = -6.0
	root_vbox.add_theme_constant_override("separation", 6)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	# Верхняя панель HUD
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	top_hud_label = Label.new()
	top_hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hud_label.clip_text = true
	top_hud_label.add_theme_font_size_override("font_size", 13)
	top_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_hud_label)

	return_hub_btn = Button.new()
	return_hub_btn.text = tr("UI_BATTLE_RETURN_HUB")
	return_hub_btn.custom_minimum_size = Vector2(156, 38)
	return_hub_btn.visible = false
	return_hub_btn.pressed.connect(func() -> void:
		if not _is_input_blocked():
			GameDirector.go_to_hub()
	)
	top_bar.add_child(return_hub_btn)

	enemy_hero_btn = Button.new()
	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % 30
	enemy_hero_btn.custom_minimum_size = Vector2(174, 38)
	enemy_hero_btn.pressed.connect(_on_enemy_hero_clicked)
	top_bar.add_child(enemy_hero_btn)

	var boss_view_btn := Button.new()
	boss_view_btn.text = tr("UI_BATTLE_BOSS_VIEW")
	boss_view_btn.custom_minimum_size = Vector2(124, 38)
	boss_view_btn.pressed.connect(func() -> void:
		if not _is_input_blocked():
			EventBus.toggle_boss_view_requested.emit(true)
	)
	top_bar.add_child(boss_view_btn)

	var end_btn := Button.new()
	end_btn.text = tr("UI_BATTLE_END_TURN")
	end_btn.custom_minimum_size = Vector2(122, 38)
	end_btn.pressed.connect(func() -> void:
		if _is_input_blocked():
			return
		_clear_selection()
		end_turn_pressed.emit()
	)
	top_bar.add_child(end_btn)

	# Центральная зона: Алтарь (174) + 7x2 слотов (912) + Правая панель (158) = 1256 px <= 1264 px
	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.add_theme_constant_override("separation", 6)
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(mid_hbox)

	# Левая колонка: Алтарь окружения
	var altar_panel := PanelContainer.new()
	altar_panel.custom_minimum_size = Vector2(174, 0)
	altar_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(altar_panel)

	var altar_vbox := VBoxContainer.new()
	altar_vbox.add_theme_constant_override("separation", 6)
	altar_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	altar_panel.add_child(altar_vbox)

	altar_label = Label.new()
	altar_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	altar_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	altar_label.add_theme_font_size_override("font_size", 11)
	altar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	altar_vbox.add_child(altar_label)

	altar_activate_btn = Button.new()
	altar_activate_btn.text = tr("UI_BATTLE_ALTAR_ACTIVATE")
	altar_activate_btn.custom_minimum_size = Vector2(0, 38)
	altar_activate_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	altar_activate_btn.add_theme_font_size_override("font_size", 11)
	altar_activate_btn.pressed.connect(_on_activate_altar_pressed)
	altar_vbox.add_child(altar_activate_btn)

	# Центр: 7 слотов врага + 7 слотов игрока
	var lanes_vbox := VBoxContainer.new()
	lanes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lanes_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lanes_vbox.add_theme_constant_override("separation", 8)
	lanes_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(lanes_vbox)

	enemy_row = HBoxContainer.new()
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.add_theme_constant_override("separation", 5)
	enemy_row.mouse_filter = Control.MOUSE_FILTER_PASS
	lanes_vbox.add_child(enemy_row)

	player_row = HBoxContainer.new()
	player_row.alignment = BoxContainer.ALIGNMENT_CENTER
	player_row.add_theme_constant_override("separation", 5)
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

	# Правая колонка: Колода / Сброс, История и Осмотр
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(158, 0)
	right_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 6)
	right_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	right_panel.add_child(right_vbox)

	_deck_info_label = Label.new()
	_deck_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deck_info_label.clip_text = false
	_deck_info_label.add_theme_font_size_override("font_size", 11)
	_deck_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_vbox.add_child(_deck_info_label)

	var right_spacer := Control.new()
	right_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_vbox.add_child(right_spacer)

	log_toggle_btn = Button.new()
	log_toggle_btn.text = tr("UI_BATTLE_LOG_EXPAND")
	log_toggle_btn.custom_minimum_size = Vector2(0, 34)
	log_toggle_btn.add_theme_font_size_override("font_size", 11)
	log_toggle_btn.pressed.connect(func() -> void:
		_log_expanded = not _log_expanded
		log_panel.visible = _log_expanded
		log_toggle_btn.text = tr("UI_BATTLE_LOG_COLLAPSE" if _log_expanded else "UI_BATTLE_LOG_EXPAND")
	)
	right_vbox.add_child(log_toggle_btn)

	inspect_btn = Button.new()
	inspect_btn.text = tr("UI_SHOP_INSPECT")
	inspect_btn.custom_minimum_size = Vector2(0, 34)
	inspect_btn.add_theme_font_size_override("font_size", 11)
	inspect_btn.pressed.connect(_on_inspect_pressed)
	right_vbox.add_child(inspect_btn)

	# Заголовок руки и подсказки
	var hand_header := HBoxContainer.new()
	hand_header.add_theme_constant_override("separation", 8)
	hand_header.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(hand_header)

	hand_count_label = Label.new()
	hand_count_label.custom_minimum_size = Vector2(110, 0)
	hand_count_label.add_theme_font_size_override("font_size", 12)
	hand_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_header.add_child(hand_count_label)

	hint_label = Label.new()
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.clip_text = true
	hint_label.add_theme_font_size_override("font_size", 12)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_header.add_child(hint_label)

	ctx_spell_btn = Button.new()
	ctx_spell_btn.custom_minimum_size = Vector2(210, 30)
	ctx_spell_btn.visible = false
	ctx_spell_btn.add_theme_font_size_override("font_size", 11)
	ctx_spell_btn.pressed.connect(func() -> void:
		if selected_player_slot != -1 and selected_player_slot < player_slots.size():
			_on_slot_spell_clicked(player_slots[selected_player_slot])
	)
	hand_header.add_child(ctx_spell_btn)

	ctx_cancel_btn = Button.new()
	ctx_cancel_btn.text = tr("UI_CTX_CANCEL_TARGET")
	ctx_cancel_btn.custom_minimum_size = Vector2(160, 30)
	ctx_cancel_btn.visible = false
	ctx_cancel_btn.add_theme_font_size_override("font_size", 11)
	ctx_cancel_btn.pressed.connect(func() -> void:
		_clear_selection()
		refresh_all()
	)
	hand_header.add_child(ctx_cancel_btn)

	# Ряд карт в руке (пул виджетов)
	hand_row = HBoxContainer.new()
	hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_row.custom_minimum_size = Vector2(0, 206)
	hand_row.add_theme_constant_override("separation", 5)
	hand_row.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(hand_row)

	for i in range(sys.state.config.hand_limit):
		var widget: CardWidget = CARD_SCENE.instantiate()
		widget.visible = false
		widget.card_clicked.connect(_on_hand_card_clicked)
		hand_row.add_child(widget)
		hand_widgets.append(widget)

	# Всплывающая панель истории боя
	log_panel = PanelContainer.new()
	log_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	log_panel.offset_left = -460.0
	log_panel.offset_right = -172.0
	log_panel.offset_top = -170.0
	log_panel.offset_bottom = 110.0
	log_panel.visible = false
	log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(log_panel)

	log_text_label = RichTextLabel.new()
	log_text_label.scroll_following = true
	log_text_label.add_theme_font_size_override("normal_font_size", 12)
	log_text_label.text = tr("UI_BATTLE_LOG_EMPTY")
	log_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_text_label)

	# Модальное окно осмотра карты
	_inspect_popup = CardInspectPopup.new()
	add_child(_inspect_popup)


func refresh_all() -> void:
	if sys == null or sys.state == null:
		return
	var st: BattleState = display_state if display_state != null else sys.state

	var locked_mana: int = int(st.get("player_locked_mana")) if "player_locked_mana" in st else 0
	if locked_mana > 0:
		top_hud_label.text = "%s (-%d)" % [
			tr("UI_BATTLE_HUD") % [st.turn_number, st.player_hp, st.player_mana, st.player_max_mana, st.player_deck.size()],
			locked_mana
		]
	else:
		top_hud_label.text = tr("UI_BATTLE_HUD") % [
			st.turn_number, st.player_hp, st.player_mana, st.player_max_mana, st.player_deck.size()
		]

	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % st.enemy_hp
	hand_count_label.text = tr("UI_BATTLE_HAND") % [st.player_hand.size(), st.config.hand_limit]

	var player_pile_fmt: String = tr("UI_PILE_PLAYER_PAIR")
	var player_pile_str: String = (player_pile_fmt % [st.player_deck.size(), st.player_discard.size()]) if player_pile_fmt.count("%") == 2 else ("%s: %d | %d" % [tr("UI_PILE_PLAYER_DECK"), st.player_deck.size(), st.player_discard.size()])
	var boss_pile_fmt: String = tr("UI_PILE_BOSS_PAIR")
	var boss_pile_str: String = (boss_pile_fmt % [st.enemy_deck.size(), st.enemy_discard.size()]) if boss_pile_fmt.count("%") == 2 else ("%s: %d | %d" % [tr("UI_PILE_ENEMY_DECK"), st.enemy_deck.size(), st.enemy_discard.size()])
	_deck_info_label.text = "%s\n%s" % [player_pile_str, boss_pile_str]

	_refresh_altar(st)

	for i in range(player_slots.size()):
		player_slots[i].set_unit(st.player_board[i], st.player_mana)
		enemy_slots[i].set_unit(st.enemy_board[i], st.enemy_mana)

	if selected_player_slot != -1 and selected_player_slot < player_slots.size():
		player_slots[selected_player_slot].set_highlighted(true)
	if selected_spell_caster_slot != -1 and selected_spell_caster_slot < player_slots.size():
		player_slots[selected_spell_caster_slot].set_highlighted(true)

	_refresh_hand_widgets(st)
	_refresh_context_controls(st)


func _refresh_altar(st: BattleState) -> void:
	var lines: Array[String] = [tr("UI_BATTLE_ALTAR_TITLE")]
	if st.player_prepared_env != null:
		lines.append(tr(st.player_prepared_env.name_key))
		if st.player_prepared_env.is_ready_to_activate():
			lines.append(tr("UI_ALTAR_COMPACT_READY"))
		else:
			lines.append(tr("UI_ALTAR_COMPACT_CHARGE") % [
				st.player_prepared_env.current_progress,
				st.player_prepared_env.target_count
			])
		var can_activate: bool = st.player_prepared_env.is_ready_to_activate()
		if st.has_method("can_activate_prepared_environment"):
			can_activate = st.can_activate_prepared_environment(true)
		altar_activate_btn.disabled = not can_activate
	else:
		altar_activate_btn.disabled = true

	var active_env_ref: ZoneEffect = st.player_half_env if st.player_half_env != null else st.enemy_half_env
	if active_env_ref != null:
		lines.append("%s (%d)" % [tr(active_env_ref.name_key), active_env_ref.remaining_turns])
	else:
		lines.append(tr("UI_NONE"))

	altar_label.text = "\n".join(lines)


func _refresh_hand_widgets(st: BattleState) -> void:
	var count: int = st.player_hand.size()
	for i in range(hand_widgets.size()):
		var w: CardWidget = hand_widgets[i]
		if i < count:
			w.visible = true
			w.setup_card(i, st.player_hand[i])
			var is_sel: bool = (i == selected_hand_index)
			w.set_selected(is_sel)
			w.z_index = 1 if is_sel else 0
		else:
			w.visible = false
			w.set_selected(false)
			w.z_index = 0


func _refresh_context_controls(st: BattleState) -> void:
	ctx_spell_btn.visible = false
	ctx_cancel_btn.visible = (selected_hand_index != -1 or selected_player_slot != -1 or selected_spell_caster_slot != -1)

	if selected_player_slot != -1 and selected_player_slot < st.player_board.size():
		var u: CardInstance = st.player_board[selected_player_slot]
		if u != null and u.bound_spell != null:
			ctx_spell_btn.visible = true
			var sp_name: String = tr(u.bound_spell.name_key)
			if u.spell_cooldown_left > 0:
				ctx_spell_btn.text = tr("UI_CTX_SPELL_CD") % [sp_name, u.spell_cooldown_left]
				ctx_spell_btn.disabled = true
			else:
				ctx_spell_btn.text = tr("UI_CTX_CAST_SPELL") % [sp_name, u.bound_spell.mana_cost, u.get_bound_spell_power()]
				ctx_spell_btn.disabled = not u.can_cast_bound_spell(st.player_mana)

	if st.game_over:
		return_hub_btn.visible = true
		if st.player_won:
			var win_env: ZoneEffect = GameData.get_environment(_last_victory_env_id) if _last_victory_env_id != "" else null
			if win_env != null:
				hint_label.text = tr("UI_BATTLE_WIN_ENV") % [_last_victory_gold, tr(win_env.name_key)]
			else:
				hint_label.text = tr("UI_BATTLE_WIN_GOLD") % _last_victory_gold
		else:
			hint_label.text = tr("UI_BATTLE_LOSE")
	elif selected_hand_index != -1:
		hint_label.text = tr("UI_HINT_HAND_SELECTED")
	elif selected_spell_caster_slot != -1:
		hint_label.text = tr("UI_HINT_SPELL_SELECTED")
	elif selected_player_slot != -1:
		hint_label.text = tr("UI_HINT_UNIT_SELECTED")
	else:
		hint_label.text = tr("UI_HINT_DEFAULT")


func _is_input_blocked() -> bool:
	if Dialogic.current_timeline != null:
		return true
	if visual_queue != null and visual_queue.is_playing:
		return true
	return false


func _execute_and_play(pre_state: BattleState) -> void:
	BossMoodEvaluator.evaluate(sys.state)
	var cmds: Array[VisualCommand] = sys.pop_commands()
	if visual_queue != null:
		await visual_queue.play_commands(cmds, pre_state, sys.state)
	else:
		refresh_all()

	if not sys.state.game_over:
		var low_hp_threshold: int = ceili(float(sys.state.enemy_max_hp) * 0.5)
		if sys.state.enemy_hp <= low_hp_threshold:
			EventBus.battle_event_triggered.emit("boss_low_hp")
		var player_env_on: bool = (sys.state.player_half_env != null and sys.state.player_half_env.owner_is_player) or (sys.state.enemy_half_env != null and sys.state.enemy_half_env.owner_is_player)
		if player_env_on:
			EventBus.battle_event_triggered.emit("player_env_activated")


func _on_hand_card_clicked(widget: CardWidget) -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var idx: int = widget.hand_index
	selected_hand_index = -1 if selected_hand_index == idx else idx
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	refresh_all()


func _on_slot_spell_clicked(slot: BoardSlot) -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if not slot.is_player_side or slot.unit == null or slot.unit.bound_spell == null:
		return
	if not slot.unit.can_cast_bound_spell(sys.state.player_mana):
		return

	if slot.unit.bound_spell.target_type == SpellDefinition.TargetType.NONE or slot.unit.bound_spell.effect_type == SpellDefinition.EffectType.DRAW_CARDS:
		var pre: BattleState = sys.state.clone()
		if sys.cast_unit_spell(true, slot.slot_index, -1):
			_clear_selection()
			await _execute_and_play(pre)
		return

	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1 if selected_spell_caster_slot == slot.slot_index else slot.slot_index
	refresh_all()


func _on_slot_clicked(slot: BoardSlot) -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return

	if selected_hand_index != -1:
		if slot.is_player_side:
			var pre: BattleState = sys.state.clone()
			if sys.play_creature(true, selected_hand_index, slot.slot_index):
				_clear_selection()
				await _execute_and_play(pre)
		return

	if selected_spell_caster_slot != -1:
		if slot.unit != null:
			var pre: BattleState = sys.state.clone()
			if sys.cast_unit_spell(true, selected_spell_caster_slot, slot.unit.instance_id):
				_clear_selection()
				await _execute_and_play(pre)
		return

	if slot.is_player_side and slot.unit != null:
		selected_hand_index = -1
		selected_spell_caster_slot = -1
		selected_player_slot = -1 if selected_player_slot == slot.slot_index else slot.slot_index
		refresh_all()
		return

	if not slot.is_player_side and selected_player_slot != -1 and slot.unit != null:
		var pre: BattleState = sys.state.clone()
		if sys.attack(true, selected_player_slot, slot.slot_index):
			_clear_selection()
			await _execute_and_play(pre)


func _on_enemy_hero_clicked() -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if selected_spell_caster_slot != -1:
		var pre: BattleState = sys.state.clone()
		if sys.cast_unit_spell(true, selected_spell_caster_slot, -1):
			_clear_selection()
			await _execute_and_play(pre)
		return
	if selected_player_slot != -1:
		var pre: BattleState = sys.state.clone()
		if sys.attack(true, selected_player_slot, -1):
			_clear_selection()
			await _execute_and_play(pre)


func _on_hand_card_dropped(hand_idx: int, target_slot_idx: int) -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre: BattleState = sys.state.clone()
	if sys.play_creature(true, hand_idx, target_slot_idx):
		_clear_selection()
		await _execute_and_play(pre)


func _on_unit_attack_dropped(attacker_slot_idx: int, target_slot_idx: int) -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre: BattleState = sys.state.clone()
	if sys.attack(true, attacker_slot_idx, target_slot_idx):
		_clear_selection()
		await _execute_and_play(pre)


func _on_unit_spell_dropped(caster_slot_idx: int, target_slot_idx: int) -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var target_unit: CardInstance = null
	if target_slot_idx >= 0 and target_slot_idx < sys.state.enemy_board.size() and sys.state.enemy_board[target_slot_idx] != null:
		target_unit = sys.state.enemy_board[target_slot_idx]
	elif target_slot_idx >= 0 and target_slot_idx < sys.state.player_board.size():
		target_unit = sys.state.player_board[target_slot_idx]
	if target_unit == null:
		return
	var pre: BattleState = sys.state.clone()
	if sys.cast_unit_spell(true, caster_slot_idx, target_unit.instance_id):
		_clear_selection()
		await _execute_and_play(pre)


func _on_activate_altar_pressed() -> void:
	if _is_input_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre: BattleState = sys.state.clone()
	if sys.activate_prepared_environment(true):
		_clear_selection()
		await _execute_and_play(pre)


func _on_inspect_pressed() -> void:
	if sys == null or sys.state == null:
		return
	var target: CardInstance = null
	if selected_hand_index >= 0 and selected_hand_index < sys.state.player_hand.size():
		target = sys.state.player_hand[selected_hand_index]
	elif selected_player_slot >= 0 and selected_player_slot < sys.state.player_board.size():
		target = sys.state.player_board[selected_player_slot]
	elif selected_spell_caster_slot >= 0 and selected_spell_caster_slot < sys.state.player_board.size():
		target = sys.state.player_board[selected_spell_caster_slot]
	else:
		for u in sys.state.enemy_board:
			if u != null:
				target = u
				break
		if target == null and not sys.state.player_hand.is_empty():
			target = sys.state.player_hand[0]
	if target != null:
		_inspect_popup.show_card_instance(target)


func _on_battle_log_message(msg: String) -> void:
	_log_lines.append(msg)
	if _log_lines.size() > 80:
		_log_lines.remove_at(0)
	if log_text_label != null:
		log_text_label.text = "\n".join(_log_lines)


func _clear_selection() -> void:
	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1
