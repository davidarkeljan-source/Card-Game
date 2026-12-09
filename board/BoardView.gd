class_name BoardView
extends Control

signal end_turn_pressed

const SLOT_SCENE: PackedScene = preload("res://board/board_slot.tscn")
const CARD_SCENE: PackedScene = preload("res://board/card_widget.tscn")
const MAX_LOG_ENTRIES: int = 35

var sys: ActionSystem
var visual_queue: VisualQueue = null
var display_state: BattleState = null
var selected_hand_index: int = -1
var selected_player_slot: int = -1
var selected_spell_caster_slot: int = -1
var last_inspected_card: CardInstance = null
var victory_reward: Dictionary = {}
var log_history: Array[String] = []
var is_log_expanded: bool = false

var top_hud_label: Label
var hint_label: Label
var hand_count_label: Label
var altar_label: Label
var altar_activate_btn: Button
var deck_pile_label: Label
var enemy_hero_btn: Button
var return_hub_btn: Button
var context_spell_btn: Button
var inspect_btn: Button
var log_last_label: Label
var log_toggle_btn: Button
var log_drawer_panel: PanelContainer
var log_history_label: Label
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


func set_victory_reward(reward: Dictionary) -> void:
	victory_reward = reward


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.14, 0.13, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 6)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	top_hud_label = Label.new()
	top_hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_hud_label)

	return_hub_btn = Button.new()
	return_hub_btn.text = tr("UI_BATTLE_RETURN_HUB")
	return_hub_btn.custom_minimum_size = Vector2(165, 42)
	return_hub_btn.visible = false
	return_hub_btn.pressed.connect(func() -> void:
		if not _is_interaction_blocked():
			GameDirector.go_to_hub()
	)
	top_bar.add_child(return_hub_btn)

	enemy_hero_btn = Button.new()
	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % sys.state.enemy_hp
	enemy_hero_btn.custom_minimum_size = Vector2(185, 42)
	enemy_hero_btn.pressed.connect(_on_enemy_hero_clicked)
	top_bar.add_child(enemy_hero_btn)

	var boss_view_btn := Button.new()
	boss_view_btn.text = tr("UI_BATTLE_BOSS_VIEW")
	boss_view_btn.custom_minimum_size = Vector2(135, 42)
	boss_view_btn.pressed.connect(func() -> void:
		if not _is_interaction_blocked():
			EventBus.toggle_boss_view_requested.emit(true)
	)
	top_bar.add_child(boss_view_btn)

	var end_btn := Button.new()
	end_btn.text = tr("UI_BATTLE_END_TURN")
	end_btn.custom_minimum_size = Vector2(135, 42)
	end_btn.pressed.connect(func() -> void:
		if _is_interaction_blocked():
			return
		_clear_selection()
		end_turn_pressed.emit()
	)
	top_bar.add_child(end_btn)

	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.add_theme_constant_override("separation", 8)
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(mid_hbox)

	var altar_panel := PanelContainer.new()
	altar_panel.custom_minimum_size = Vector2(178, 0)
	altar_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(altar_panel)

	var altar_vbox := VBoxContainer.new()
	altar_vbox.add_theme_constant_override("separation", 6)
	altar_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	altar_panel.add_child(altar_vbox)

	altar_label = Label.new()
	altar_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	altar_label.custom_minimum_size = Vector2(164, 0)
	altar_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	altar_label.add_theme_font_size_override("font_size", 13)
	altar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	altar_vbox.add_child(altar_label)

	altar_activate_btn = Button.new()
	altar_activate_btn.text = tr("UI_BATTLE_ALTAR_ACTIVATE")
	altar_activate_btn.custom_minimum_size = Vector2(0, 38)
	altar_activate_btn.clip_text = true
	altar_activate_btn.pressed.connect(_on_activate_altar_pressed)
	altar_vbox.add_child(altar_activate_btn)

	var lanes_vbox := VBoxContainer.new()
	lanes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lanes_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lanes_vbox.add_theme_constant_override("separation", 10)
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
		_connect_optional_drag_signals(e_slot)
		enemy_row.add_child(e_slot)
		enemy_slots.append(e_slot)

		var p_slot: BoardSlot = SLOT_SCENE.instantiate()
		p_slot.slot_index = i
		p_slot.is_player_side = true
		p_slot.slot_clicked.connect(_on_slot_clicked)
		p_slot.spell_button_clicked.connect(_on_slot_spell_clicked)
		_connect_optional_drag_signals(p_slot)
		player_row.add_child(p_slot)
		player_slots.append(p_slot)

	var piles_panel := PanelContainer.new()
	piles_panel.custom_minimum_size = Vector2(126, 0)
	piles_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(piles_panel)

	var piles_vbox := VBoxContainer.new()
	piles_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	piles_vbox.add_theme_constant_override("separation", 8)
	piles_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	piles_panel.add_child(piles_vbox)

	deck_pile_label = Label.new()
	deck_pile_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deck_pile_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_pile_label.custom_minimum_size = Vector2(114, 0)
	deck_pile_label.add_theme_font_size_override("font_size", 13)
	deck_pile_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_vbox.add_child(deck_pile_label)

	var log_bar := HBoxContainer.new()
	log_bar.add_theme_constant_override("separation", 8)
	log_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(log_bar)

	log_last_label = Label.new()
	log_last_label.text = tr("UI_LOG_EMPTY")
	log_last_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_last_label.clip_text = true
	log_last_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_bar.add_child(log_last_label)

	log_toggle_btn = Button.new()
	log_toggle_btn.text = tr("UI_LOG_HISTORY_SHOW")
	log_toggle_btn.custom_minimum_size = Vector2(120, 32)
	log_toggle_btn.pressed.connect(_on_toggle_log_drawer)
	log_bar.add_child(log_toggle_btn)

	var hand_header := HBoxContainer.new()
	hand_header.add_theme_constant_override("separation", 8)
	hand_header.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(hand_header)

	hand_count_label = Label.new()
	hand_count_label.custom_minimum_size = Vector2(125, 0)
	hand_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_header.add_child(hand_count_label)

	hint_label = Label.new()
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.clip_text = true
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_header.add_child(hint_label)

	context_spell_btn = Button.new()
	context_spell_btn.custom_minimum_size = Vector2(230, 42)
	context_spell_btn.visible = false
	context_spell_btn.pressed.connect(_on_context_spell_pressed)
	hand_header.add_child(context_spell_btn)

	inspect_btn = Button.new()
	inspect_btn.text = tr("UI_SHOP_INSPECT")
	inspect_btn.custom_minimum_size = Vector2(115, 42)
	inspect_btn.disabled = true
	inspect_btn.pressed.connect(func() -> void:
		if not _is_interaction_blocked() and last_inspected_card != null:
			inspect_popup.show_card_instance(last_inspected_card)
	)
	hand_header.add_child(inspect_btn)

	hand_row = HBoxContainer.new()
	hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_row.custom_minimum_size = Vector2(0, 180)
	hand_row.add_theme_constant_override("separation", 5)
	hand_row.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(hand_row)

	log_drawer_panel = PanelContainer.new()
	log_drawer_panel.visible = false
	log_drawer_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	log_drawer_panel.offset_left = -460.0
	log_drawer_panel.offset_top = -340.0
	log_drawer_panel.offset_right = -16.0
	log_drawer_panel.offset_bottom = -235.0
	log_drawer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(log_drawer_panel)

	var scroll := ScrollContainer.new()
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	log_drawer_panel.add_child(scroll)

	log_history_label = Label.new()
	log_history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_history_label.custom_minimum_size = Vector2(415, 0)
	log_history_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(log_history_label)

	inspect_popup = CardInspectPopup.new()
	add_child(inspect_popup)


func _connect_optional_drag_signals(slot: BoardSlot) -> void:
	if slot.has_signal("hand_card_dropped"):
		slot.connect("hand_card_dropped", _on_hand_card_dropped)
	if slot.has_signal("unit_attack_dropped"):
		slot.connect("unit_attack_dropped", _on_unit_attack_dropped)
	if slot.has_signal("unit_spell_dropped"):
		slot.connect("unit_spell_dropped", _on_unit_spell_dropped)


func refresh_all() -> void:
	if sys == null or sys.state == null:
		return
	var st: BattleState = display_state if display_state != null else sys.state

	top_hud_label.text = tr("UI_BATTLE_HUD") % [
		st.turn_number, st.player_hp, st.player_mana, st.player_max_mana, st.player_deck.size()
	]
	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % st.enemy_hp
	hand_count_label.text = tr("UI_BATTLE_HAND") % [st.player_hand.size(), st.config.hand_limit]

	if deck_pile_label != null:
		deck_pile_label.text = tr("UI_BATTLE_PILES") % [
			st.player_deck.size(),
			st.player_discard.size(),
			st.enemy_deck.size(),
			st.enemy_discard.size()
		]

	var env_lines: Array[String] = [tr("UI_BATTLE_ALTAR_TITLE")]
	if st.player_prepared_env != null:
		env_lines.append(tr("UI_ALTAR_CARD") % tr(st.player_prepared_env.name_key))
		env_lines.append(tr("UI_ALTAR_CHARGE_DMG") % [st.player_prepared_env.current_progress, st.player_prepared_env.target_count])
		if not st.can_accumulate_env_progress() and not st.player_prepared_env.is_ready_to_activate():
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
		enemy_slots[i].set_unit(st.enemy_board[i], st.enemy_mana)
	if selected_player_slot >= 0 and selected_player_slot < player_slots.size():
		player_slots[selected_player_slot].set_highlighted(true)
	if selected_spell_caster_slot >= 0 and selected_spell_caster_slot < player_slots.size():
		player_slots[selected_spell_caster_slot].set_highlighted(true)

	for child in hand_row.get_children():
		child.queue_free()

	for i in range(st.player_hand.size()):
		var c: CardInstance = st.player_hand[i]
		var widget: CardWidget = CARD_SCENE.instantiate()
		hand_row.add_child(widget)
		widget.setup_card(i, c)
		widget.set_selected(i == selected_hand_index)
		widget.card_clicked.connect(_on_hand_card_clicked)

	_refresh_context_spell_button(st)
	inspect_btn.disabled = (last_inspected_card == null)

	if st.game_over:
		return_hub_btn.visible = true
		if st.player_won:
			if not victory_reward.is_empty():
				var gold_earned: int = int(victory_reward.get("gold", 0))
				var unlocked_env: String = str(victory_reward.get("env_id", ""))
				var env_suffix: String = ""
				if unlocked_env != "":
					var z: ZoneEffect = GameData.get_environment(unlocked_env)
					var env_name: String = tr(z.name_key) if z != null else tr(unlocked_env)
					env_suffix = tr("UI_WIN_ENV_UNLOCKED") % env_name
				hint_label.text = tr("UI_WIN_REWARD_HINT") % [gold_earned, env_suffix]
			else:
				hint_label.text = tr("UI_WIN_HINT")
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
	if context_spell_btn == null:
		return
	if selected_spell_caster_slot != -1:
		context_spell_btn.visible = true
		context_spell_btn.disabled = false
		context_spell_btn.text = tr("UI_CONTEXT_SPELL_CANCEL")
		return

	if selected_player_slot != -1 and selected_player_slot < st.player_board.size():
		var u: CardInstance = st.player_board[selected_player_slot]
		if u != null and u.bound_spell != null:
			context_spell_btn.visible = true
			context_spell_btn.text = tr("UI_CONTEXT_SPELL_CAST") % [
				tr(u.bound_spell.name_key),
				u.bound_spell.mana_cost,
				u.get_bound_spell_power()
			]
			context_spell_btn.disabled = not u.can_cast_bound_spell(st.player_mana)
			return

	context_spell_btn.visible = false


func _is_interaction_blocked() -> bool:
	if Dialogic.current_timeline != null:
		return true
	if visual_queue != null and visual_queue.is_playing:
		return true
	return false


func _run_player_action(action_fn: Callable) -> void:
	var pre_state: BattleState = sys.state.clone()
	var ok: bool = bool(action_fn.call())
	if not ok:
		return
	_clear_selection()
	var cmds: Array[VisualCommand] = sys.pop_commands()
	if visual_queue != null:
		await visual_queue.play_commands(cmds, pre_state, sys.state)
	_on_player_action_done()


func _on_player_action_done() -> void:
	BossMoodEvaluator.evaluate(sys.state)
	refresh_all()
	if not sys.state.game_over:
		var low_hp_threshold: int = ceili(float(sys.state.enemy_max_hp) * 0.5)
		if sys.state.enemy_hp <= low_hp_threshold:
			EventBus.battle_event_triggered.emit("boss_low_hp")
		var player_env_active: bool = (
			(sys.state.player_half_env != null and sys.state.player_half_env.owner_is_player)
			or (sys.state.enemy_half_env != null and sys.state.enemy_half_env.owner_is_player)
		)
		if player_env_active:
			EventBus.battle_event_triggered.emit("player_env_activated")


func _on_hand_card_clicked(widget: CardWidget) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var idx: int = widget.hand_index
	selected_hand_index = -1 if selected_hand_index == idx else idx
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	last_inspected_card = widget.card if selected_hand_index != -1 else null
	refresh_all()


func _on_context_spell_pressed() -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if selected_spell_caster_slot != -1:
		selected_spell_caster_slot = -1
		refresh_all()
		return
	if selected_player_slot != -1 and selected_player_slot < player_slots.size():
		_on_slot_spell_clicked(player_slots[selected_player_slot])


func _on_slot_spell_clicked(slot: BoardSlot) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if not slot.is_player_side or slot.unit == null:
		return
	last_inspected_card = slot.unit
	if not slot.unit.can_cast_bound_spell(sys.state.player_mana):
		refresh_all()
		return

	var tt: SpellDefinition.TargetType = slot.unit.bound_spell.target_type
	if tt == SpellDefinition.TargetType.NONE or tt == SpellDefinition.TargetType.ALL_ENEMIES:
		await _run_player_action(func() -> bool:
			return sys.cast_unit_spell(true, slot.slot_index, -1)
		)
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
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return

	if selected_hand_index != -1:
		if slot.is_player_side and slot.unit == null:
			var hand_idx: int = selected_hand_index
			await _run_player_action(func() -> bool:
				return sys.play_creature(true, hand_idx, slot.slot_index)
			)
		return

	if selected_spell_caster_slot != -1:
		if slot.unit != null and _can_spell_target_slot(slot):
			var caster_idx: int = selected_spell_caster_slot
			var target_uid: int = slot.unit.instance_id
			await _run_player_action(func() -> bool:
				return sys.cast_unit_spell(true, caster_idx, target_uid)
			)
		return

	if slot.is_player_side and slot.unit != null:
		selected_hand_index = -1
		selected_spell_caster_slot = -1
		selected_player_slot = -1 if selected_player_slot == slot.slot_index else slot.slot_index
		last_inspected_card = slot.unit
		refresh_all()
		return

	if not slot.is_player_side and selected_player_slot != -1 and slot.unit != null:
		var atk_idx: int = selected_player_slot
		await _run_player_action(func() -> bool:
			return sys.attack(true, atk_idx, slot.slot_index)
		)
		return

	if not slot.is_player_side and slot.unit != null:
		last_inspected_card = slot.unit
		refresh_all()


func _on_enemy_hero_clicked() -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if selected_spell_caster_slot != -1:
		var caster: CardInstance = sys.state.player_board[selected_spell_caster_slot]
		if caster != null and caster.bound_spell != null and caster.bound_spell.target_type == SpellDefinition.TargetType.ENEMY_HERO:
			var caster_idx: int = selected_spell_caster_slot
			await _run_player_action(func() -> bool:
				return sys.cast_unit_spell(true, caster_idx, -1)
			)
		return
	if selected_player_slot != -1:
		var atk_idx: int = selected_player_slot
		await _run_player_action(func() -> bool:
			return sys.attack(true, atk_idx, -1)
		)


func _on_hand_card_dropped(hand_idx: int, target_slot: BoardSlot) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if target_slot != null and target_slot.is_player_side and target_slot.unit == null:
		await _run_player_action(func() -> bool:
			return sys.play_creature(true, hand_idx, target_slot.slot_index)
		)


func _on_unit_attack_dropped(attacker_slot: int, target_slot: BoardSlot) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if target_slot != null and not target_slot.is_player_side and target_slot.unit != null:
		await _run_player_action(func() -> bool:
			return sys.attack(true, attacker_slot, target_slot.slot_index)
		)


func _on_unit_spell_dropped(caster_slot: int, target_slot: BoardSlot) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if target_slot != null and target_slot.unit != null:
		var target_uid: int = target_slot.unit.instance_id
		await _run_player_action(func() -> bool:
			return sys.cast_unit_spell(true, caster_slot, target_uid)
		)


func _on_activate_altar_pressed() -> void:
	if _is_interaction_blocked():
		return
	await _run_player_action(func() -> bool:
		return sys.activate_prepared_environment(true)
	)


func _on_battle_log_message(text: String) -> void:
	if text == "":
		return
	log_history.append(text)
	if log_history.size() > MAX_LOG_ENTRIES:
		log_history.pop_front()
	if log_last_label != null:
		log_last_label.text = text
	if log_history_label != null:
		log_history_label.text = "\n".join(log_history)


func _on_toggle_log_drawer() -> void:
	is_log_expanded = not is_log_expanded
	if log_drawer_panel != null:
		log_drawer_panel.visible = is_log_expanded
	if log_toggle_btn != null:
		log_toggle_btn.text = tr("UI_LOG_HISTORY_HIDE" if is_log_expanded else "UI_LOG_HISTORY_SHOW")


func _clear_selection() -> void:
	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	last_inspected_card = null
