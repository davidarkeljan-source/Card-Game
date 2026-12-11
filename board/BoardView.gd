class_name BoardView
extends Control

signal end_turn_pressed

const SLOT_SCENE: PackedScene = preload("res://board/board_slot.tscn")
const CARD_SCENE: PackedScene = preload("res://board/card_widget.tscn")
const MAX_LOG_ENTRIES: int = 35

var sys: ActionSystem
var visual_queue: VisualQueue
var display_state: BattleState = null

var selected_hand_index: int = -1
var selected_player_slot: int = -1
var selected_spell_caster_slot: int = -1
var victory_reward_claimed: bool = false
var victory_reward_data: Dictionary = {}
var last_inspected_card: CardInstance = null
var log_entries: Array[String] = []
var is_log_drawer_open: bool = false
var _ui_built: bool = false

var top_hud_label: Label
var hint_label: Label
var hand_count_label: Label
var altar_label: Label
var deck_pile_label: Label
var log_last_label: Label
var log_history_label: Label
var log_toggle_btn: Button
var log_drawer_panel: PanelContainer
var altar_activate_btn: Button
var enemy_hero_btn: Button
var return_hub_btn: Button
var context_spell_btn: Button
var inspect_btn: Button
var inspect_popup: CardInspectPopup
var enemy_row: HBoxContainer
var player_row: HBoxContainer
var hand_row: HBoxContainer

var _hero_target_style: StyleBoxFlat
var enemy_slots: Array[BoardSlot] = []
var player_slots: Array[BoardSlot] = []
var hand_widgets: Array[CardWidget] = []


func setup_view(p_sys: ActionSystem) -> void:
	sys = p_sys
	if not _ui_built:
		_ui_built = true
		_build_ui()
		if not EventBus.battle_log_message.is_connected(append_log):
			EventBus.battle_log_message.connect(append_log)
	refresh_all()


func _notification(what: int) -> void:
	if sys == null or not _ui_built:
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		var drag_data: Variant = get_viewport().gui_get_drag_data()
		if drag_data is Dictionary:
			_apply_drag_target_highlights(drag_data as Dictionary)
	elif what == NOTIFICATION_DRAG_END:
		_update_target_highlights()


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

	_hero_target_style = StyleBoxFlat.new()
	_hero_target_style.bg_color = Color(0.12, 0.28, 0.33, 0.98)
	_hero_target_style.border_color = Color(0.32, 0.88, 1.0, 1.0)
	_hero_target_style.set_border_width_all(3)
	_hero_target_style.set_corner_radius_all(6)

	enemy_hero_btn = Button.new()
	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % sys.state.enemy_hp
	enemy_hero_btn.custom_minimum_size = Vector2(185, 42)
	enemy_hero_btn.pressed.connect(_on_enemy_hero_clicked)
	enemy_hero_btn.set_drag_forwarding(Callable(), _can_drop_on_enemy_hero, _drop_on_enemy_hero)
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
	altar_panel.custom_minimum_size = Vector2(204, 0)
	altar_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	mid_hbox.add_child(altar_panel)

	var altar_vbox := VBoxContainer.new()
	altar_vbox.add_theme_constant_override("separation", 6)
	altar_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	altar_panel.add_child(altar_vbox)

	altar_label = Label.new()
	altar_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	altar_label.custom_minimum_size = Vector2(188, 0)
	altar_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	altar_label.add_theme_font_size_override("font_size", 13)
	altar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	altar_vbox.add_child(altar_label)

	altar_activate_btn = Button.new()
	altar_activate_btn.text = tr("UI_BATTLE_ALTAR_ACTIVATE")
	altar_activate_btn.custom_minimum_size = Vector2(188, 36)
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
	piles_panel.custom_minimum_size = Vector2(148, 0)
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
	deck_pile_label.custom_minimum_size = Vector2(134, 0)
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

	for i in range(sys.state.config.hand_limit):
		var widget: CardWidget = _create_hand_widget()
		hand_row.add_child(widget)
		hand_widgets.append(widget)

	log_drawer_panel = PanelContainer.new()
	log_drawer_panel.visible = false
	log_drawer_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	log_drawer_panel.offset_left = -460.0
	log_drawer_panel.offset_top = -365.0
	log_drawer_panel.offset_right = -16.0
	log_drawer_panel.offset_bottom = -250.0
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


func _create_hand_widget() -> CardWidget:
	var widget: CardWidget = CARD_SCENE.instantiate()
	widget.visible = false
	widget.card_clicked.connect(_on_hand_card_clicked)
	return widget


func _refresh_hand_widgets(st: BattleState) -> void:
	while hand_widgets.size() < st.player_hand.size():
		var extra_widget: CardWidget = _create_hand_widget()
		hand_row.add_child(extra_widget)
		hand_widgets.append(extra_widget)

	for i in range(hand_widgets.size()):
		var widget: CardWidget = hand_widgets[i]
		if i < st.player_hand.size():
			var is_sel: bool = (i == selected_hand_index)
			widget.visible = true
			widget.setup_card(i, st.player_hand[i])
			widget.set_selected(is_sel)
			widget.z_index = 1 if is_sel else 0
		else:
			widget.visible = false
			widget.card = null
			widget.set_selected(false)
			widget.z_index = 0


func _connect_optional_drag_signals(slot: BoardSlot) -> void:
	if slot.has_signal("hand_card_dropped"):
		slot.hand_card_dropped.connect(_on_hand_card_dropped)
	if slot.has_signal("unit_attack_dropped"):
		slot.unit_attack_dropped.connect(_on_unit_attack_dropped)
	if slot.has_signal("unit_spell_dropped"):
		slot.unit_spell_dropped.connect(_on_unit_spell_dropped.bind(slot.is_player_side))


func set_victory_reward(reward: Dictionary) -> void:
	victory_reward_data = reward.duplicate()
	victory_reward_claimed = true


func append_log(text: String) -> void:
	if text == "" or log_last_label == null:
		return
	log_last_label.text = text
	log_entries.append(text)
	if log_entries.size() > MAX_LOG_ENTRIES:
		log_entries.pop_front()
	if log_history_label != null:
		log_history_label.text = "\n".join(log_entries)


func _on_toggle_log_drawer() -> void:
	is_log_drawer_open = not is_log_drawer_open
	if log_drawer_panel != null:
		log_drawer_panel.visible = is_log_drawer_open
	if log_toggle_btn != null:
		log_toggle_btn.text = tr("UI_LOG_HISTORY_HIDE" if is_log_drawer_open else "UI_LOG_HISTORY_SHOW")


func _get_active_state() -> BattleState:
	return display_state if display_state != null else sys.state


func refresh_all() -> void:
	if sys == null or not _ui_built:
		return
	var st: BattleState = _get_active_state()

	top_hud_label.text = tr("UI_BATTLE_HUD") % [
		st.turn_number, st.player_hp, st.player_mana, st.player_max_mana, st.player_deck.size()
	]
	enemy_hero_btn.text = tr("UI_BATTLE_TARGET_BOSS") % st.enemy_hp
	hand_count_label.text = tr("UI_BATTLE_HAND") % [st.player_hand.size(), st.config.hand_limit]
	deck_pile_label.text = tr("UI_BATTLE_PILES") % [
		st.player_deck.size(), st.player_discard.size(),
		st.enemy_deck.size(), st.enemy_discard.size()
	]

	_refresh_altar_ui(st)

	if selected_player_slot >= 0 and (selected_player_slot >= st.player_board.size() or st.player_board[selected_player_slot] == null):
		selected_player_slot = -1
	if selected_spell_caster_slot >= 0 and (selected_spell_caster_slot >= st.player_board.size() or st.player_board[selected_spell_caster_slot] == null):
		selected_spell_caster_slot = -1
	if selected_hand_index >= st.player_hand.size():
		selected_hand_index = -1

	for i in range(player_slots.size()):
		player_slots[i].set_unit(st.player_board[i], st.player_mana)
		enemy_slots[i].set_unit(st.enemy_board[i], st.enemy_mana)

	if selected_player_slot != -1:
		player_slots[selected_player_slot].set_highlighted(true)
	if selected_spell_caster_slot != -1:
		player_slots[selected_spell_caster_slot].set_highlighted(true)

	_update_target_highlights()
	_refresh_context_spell_button(st)
	inspect_btn.disabled = last_inspected_card == null
	_refresh_hand_widgets(st)

	if st.game_over:
		return_hub_btn.visible = true
		if st.player_won:
			if not victory_reward_claimed:
				victory_reward_claimed = true
				SaveManager.gold += 50
				SaveManager.save_game()
			if not victory_reward_data.is_empty():
				var gold_earned: int = int(victory_reward_data.get("gold", 0))
				var env_id: String = str(victory_reward_data.get("unlocked_env_id", ""))
				var env_part: String = ""
				if env_id != "":
					var env_def: ZoneEffect = GameData.get_environment(env_id)
					var env_name: String = tr(env_def.name_key) if env_def != null else env_id
					env_part = tr("UI_WIN_ENV_UNLOCKED") % env_name
				hint_label.text = tr("UI_WIN_REWARD_HINT") % [gold_earned, env_part]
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


func _refresh_altar_ui(st: BattleState) -> void:
	var lines: Array[String] = [tr("UI_BATTLE_ALTAR_TITLE")]
	if st.player_prepared_env != null:
		var prep_name: String = tr(st.player_prepared_env.name_key)
		lines.append(tr("UI_ALTAR_CARD") % prep_name)
		var charge_key: String = "UI_ALTAR_CHARGE_DMG" if st.player_prepared_env.condition_type == ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS else "UI_ALTAR_CHARGE"
		lines.append(tr(charge_key) % [st.player_prepared_env.current_progress, st.player_prepared_env.target_count])
		if not st.can_accumulate_env_progress() and not st.player_prepared_env.is_ready_to_activate():
			lines.append(tr("UI_ALTAR_WAITING"))
		altar_activate_btn.disabled = _is_interaction_blocked() or st.game_over or not st.is_player_turn or not st.player_prepared_env.is_ready_to_activate()
	else:
		altar_activate_btn.disabled = true

	var active_env: ZoneEffect = st.player_half_env if st.player_half_env != null else st.enemy_half_env
	if active_env != null:
		var p_half_str: String = (tr("UI_ALTAR_HALF_FMT") % [tr(st.player_half_env.name_key), st.player_half_env.remaining_turns]) if st.player_half_env != null else tr("UI_ALTAR_EMPTY")
		var e_half_str: String = (tr("UI_ALTAR_HALF_FMT") % [tr(st.enemy_half_env.name_key), st.enemy_half_env.remaining_turns]) if st.enemy_half_env != null else tr("UI_ALTAR_EMPTY")
		lines.append(tr("UI_ALTAR_ACTIVE") % [tr(active_env.name_key), p_half_str, e_half_str])
	else:
		lines.append(tr("UI_ALTAR_NONE"))

	altar_label.text = "\n".join(lines)


func _refresh_context_spell_button(st: BattleState) -> void:
	if context_spell_btn == null:
		return
	if selected_spell_caster_slot != -1:
		context_spell_btn.visible = true
		context_spell_btn.disabled = false
		context_spell_btn.text = tr("UI_CONTEXT_SPELL_CANCEL")
		return

	if selected_player_slot != -1 and selected_player_slot < st.player_board.size():
		var sel_u: CardInstance = st.player_board[selected_player_slot]
		if sel_u != null and sel_u.bound_spell != null:
			var sp_name: String = tr(sel_u.bound_spell.name_key)
			var pwr: int = sel_u.get_bound_spell_power()
			context_spell_btn.visible = true
			context_spell_btn.text = tr("UI_CONTEXT_SPELL_CAST") % [sp_name, sel_u.bound_spell.mana_cost, pwr]
			context_spell_btn.disabled = _is_interaction_blocked() or st.game_over or not st.is_player_turn or not sel_u.can_cast_bound_spell(st.player_mana)
			return

	context_spell_btn.visible = false


func _clear_all_target_highlights() -> void:
	for s in player_slots:
		if s != null:
			s.set_drop_target_highlight(false)
	for s in enemy_slots:
		if s != null:
			s.set_drop_target_highlight(false)
	_set_enemy_hero_highlighted(false)


func _set_enemy_hero_highlighted(active: bool) -> void:
	if enemy_hero_btn == null:
		return
	if active and _hero_target_style != null:
		enemy_hero_btn.add_theme_stylebox_override("normal", _hero_target_style)
		enemy_hero_btn.add_theme_stylebox_override("hover", _hero_target_style)
		enemy_hero_btn.self_modulate = Color(0.75, 1.0, 1.0, 1.0)
	else:
		enemy_hero_btn.remove_theme_stylebox_override("normal")
		enemy_hero_btn.remove_theme_stylebox_override("hover")
		enemy_hero_btn.self_modulate = Color(1.0, 1.0, 1.0, 1.0)


func _update_target_highlights() -> void:
	_clear_all_target_highlights()
	if sys == null:
		return
	var st: BattleState = _get_active_state()
	if st.game_over or not st.is_player_turn or _is_interaction_blocked():
		return

	if selected_hand_index != -1:
		_highlight_hand_card_targets(st, selected_hand_index)
	elif selected_spell_caster_slot != -1:
		_highlight_spell_targets(st, selected_spell_caster_slot)
	elif selected_player_slot != -1:
		_highlight_attack_targets(st, selected_player_slot)


func _apply_drag_target_highlights(drag_data: Dictionary) -> void:
	_clear_all_target_highlights()
	if sys == null:
		return
	var st: BattleState = _get_active_state()
	if st.game_over or not st.is_player_turn or _is_interaction_blocked():
		return

	var drag_type: String = str(drag_data.get("type", ""))
	if drag_type == "hand_card":
		_highlight_hand_card_targets(st, int(drag_data.get("hand_index", -1)))
	elif drag_type == "board_attack":
		_highlight_attack_targets(st, int(drag_data.get("slot_index", -1)))
	elif drag_type == "unit_spell":
		_highlight_spell_targets(st, int(drag_data.get("caster_slot", -1)))


func _highlight_hand_card_targets(st: BattleState, hand_idx: int) -> void:
	if hand_idx < 0 or hand_idx >= st.player_hand.size():
		return
	var card: CardInstance = st.player_hand[hand_idx]
	if card == null or card.current_mana_cost > st.player_mana:
		return
	for i in range(player_slots.size()):
		if i < st.player_board.size() and st.player_board[i] == null:
			player_slots[i].set_drop_target_highlight(true)


func _highlight_attack_targets(st: BattleState, attacker_slot: int) -> void:
	if attacker_slot < 0 or attacker_slot >= st.player_board.size():
		return
	var attacker: CardInstance = st.player_board[attacker_slot]
	if attacker == null or attacker.actions_left <= 0 or attacker.is_stunned or attacker.current_attack <= 0:
		return

	var enemy_has_taunt: bool = false
	for u in st.enemy_board:
		if u != null and u.has_taunt():
			enemy_has_taunt = true
			break
	var ignores_taunt: bool = attacker.creature_def != null and attacker.creature_def.tags.has("flying")

	for i in range(enemy_slots.size()):
		var defender: CardInstance = st.enemy_board[i] if i < st.enemy_board.size() else null
		if defender != null and (not enemy_has_taunt or defender.has_taunt() or ignores_taunt):
			enemy_slots[i].set_drop_target_highlight(true)

	if not enemy_has_taunt or ignores_taunt:
		_set_enemy_hero_highlighted(true)


func _highlight_spell_targets(st: BattleState, caster_slot: int) -> void:
	if caster_slot < 0 or caster_slot >= st.player_board.size():
		return
	var caster: CardInstance = st.player_board[caster_slot]
	if caster == null or not caster.can_cast_bound_spell(st.player_mana):
		return

	var sp: SpellDefinition = caster.bound_spell
	match sp.target_type:
		SpellDefinition.TargetType.ENEMY_HERO:
			_set_enemy_hero_highlighted(true)
		SpellDefinition.TargetType.ENEMY_UNIT:
			for i in range(enemy_slots.size()):
				if i < st.enemy_board.size() and st.enemy_board[i] != null:
					enemy_slots[i].set_drop_target_highlight(true)
			if sp.effect_type != SpellDefinition.EffectType.STUN_CONTROL:
				_set_enemy_hero_highlighted(true)
		SpellDefinition.TargetType.ALLY_UNIT:
			for i in range(player_slots.size()):
				if i < st.player_board.size() and st.player_board[i] != null:
					player_slots[i].set_drop_target_highlight(true)
		SpellDefinition.TargetType.ANY_UNIT:
			for i in range(player_slots.size()):
				if i < st.player_board.size() and st.player_board[i] != null:
					player_slots[i].set_drop_target_highlight(true)
			for i in range(enemy_slots.size()):
				if i < st.enemy_board.size() and st.enemy_board[i] != null:
					enemy_slots[i].set_drop_target_highlight(true)
		SpellDefinition.TargetType.ALL_ENEMIES, SpellDefinition.TargetType.NONE:
			for i in range(enemy_slots.size()):
				if i < st.enemy_board.size() and st.enemy_board[i] != null:
					enemy_slots[i].set_drop_target_highlight(true)
			_set_enemy_hero_highlighted(true)


func _can_target_enemy_hero_with_attack(attacker_slot: int) -> bool:
	var st: BattleState = _get_active_state()
	if attacker_slot < 0 or attacker_slot >= st.player_board.size():
		return false
	var attacker: CardInstance = st.player_board[attacker_slot]
	if attacker == null or attacker.actions_left <= 0 or attacker.is_stunned or attacker.current_attack <= 0:
		return false
	var ignores_taunt: bool = attacker.creature_def != null and attacker.creature_def.tags.has("flying")
	if ignores_taunt:
		return true
	for u in st.enemy_board:
		if u != null and u.has_taunt():
			return false
	return true


func _can_target_enemy_hero_with_spell(caster_slot: int) -> bool:
	var st: BattleState = _get_active_state()
	if caster_slot < 0 or caster_slot >= st.player_board.size():
		return false
	var caster: CardInstance = st.player_board[caster_slot]
	if caster == null or not caster.can_cast_bound_spell(st.player_mana):
		return false
	var sp: SpellDefinition = caster.bound_spell
	match sp.target_type:
		SpellDefinition.TargetType.ENEMY_HERO, SpellDefinition.TargetType.ALL_ENEMIES, SpellDefinition.TargetType.NONE:
			return true
		SpellDefinition.TargetType.ENEMY_UNIT:
			return sp.effect_type != SpellDefinition.EffectType.STUN_CONTROL
	return false


func _can_drop_on_enemy_hero(_at_position: Vector2, data: Variant) -> bool:
	if _is_interaction_blocked() or sys == null or sys.state.game_over or not sys.state.is_player_turn:
		return false
	if not (data is Dictionary):
		return false
	var d := data as Dictionary
	var drag_type: String = str(d.get("type", ""))
	if drag_type == "board_attack":
		return _can_target_enemy_hero_with_attack(int(d.get("slot_index", -1)))
	if drag_type == "unit_spell":
		return _can_target_enemy_hero_with_spell(int(d.get("caster_slot", -1)))
	return false


func _drop_on_enemy_hero(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var d := data as Dictionary
	var drag_type: String = str(d.get("type", ""))
	var pre_state: BattleState = sys.state.clone()
	if drag_type == "board_attack":
		if sys.attack(true, int(d.get("slot_index", -1)), -1):
			_clear_selection()
			_on_player_action_done(pre_state)
	elif drag_type == "unit_spell":
		if sys.cast_unit_spell(true, int(d.get("caster_slot", -1)), -1):
			_clear_selection()
			_on_player_action_done(pre_state)


func _is_interaction_blocked() -> bool:
	return Dialogic.current_timeline != null or (visual_queue != null and visual_queue.is_playing)


func _on_player_action_done(pre_state: BattleState = null) -> void:
	var cmds: Array[VisualCommand] = sys.pop_commands()
	if visual_queue != null and not cmds.is_empty():
		await visual_queue.play_commands(cmds, pre_state, sys.state)
	else:
		BossMoodEvaluator.evaluate(sys.state)
		refresh_all()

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


func _on_hand_card_clicked(widget: CardWidget) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var idx: int = widget.hand_index
	selected_hand_index = -1 if selected_hand_index == idx else idx
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	if selected_hand_index != -1 and widget.card != null:
		last_inspected_card = widget.card
	refresh_all()


func _on_context_spell_pressed() -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if selected_spell_caster_slot != -1:
		_clear_selection()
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
		return

	if slot.unit.bound_spell.effect_type == SpellDefinition.EffectType.DRAW_CARDS:
		var pre_state: BattleState = sys.state.clone()
		if sys.cast_unit_spell(true, slot.slot_index, -1):
			_clear_selection()
			_on_player_action_done(pre_state)
		return

	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1 if selected_spell_caster_slot == slot.slot_index else slot.slot_index
	refresh_all()


func _on_slot_clicked(slot: BoardSlot) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if slot.unit != null:
		last_inspected_card = slot.unit

	if selected_hand_index != -1:
		if slot.is_player_side and slot.unit == null:
			var pre_state: BattleState = sys.state.clone()
			if sys.play_creature(true, selected_hand_index, slot.slot_index):
				_clear_selection()
				_on_player_action_done(pre_state)
			return
		if slot.is_player_side and slot.unit != null:
			selected_hand_index = -1
			selected_spell_caster_slot = -1
			selected_player_slot = slot.slot_index
			refresh_all()
		return

	if selected_spell_caster_slot != -1:
		if slot.unit != null:
			var pre_state_sp: BattleState = sys.state.clone()
			if sys.cast_unit_spell(true, selected_spell_caster_slot, slot.unit.instance_id):
				_clear_selection()
				_on_player_action_done(pre_state_sp)
				return
		if slot.is_player_side and slot.unit != null:
			selected_spell_caster_slot = -1
			selected_player_slot = slot.slot_index
			refresh_all()
		return

	if slot.is_player_side and slot.unit != null:
		selected_hand_index = -1
		selected_spell_caster_slot = -1
		selected_player_slot = -1 if selected_player_slot == slot.slot_index else slot.slot_index
		refresh_all()
		return

	if not slot.is_player_side and selected_player_slot != -1 and slot.unit != null:
		var pre_state_atk: BattleState = sys.state.clone()
		if sys.attack(true, selected_player_slot, slot.slot_index):
			_clear_selection()
			_on_player_action_done(pre_state_atk)


func _on_hand_card_dropped(hand_index: int, target_slot_index: int) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre_state: BattleState = sys.state.clone()
	if sys.play_creature(true, hand_index, target_slot_index):
		_clear_selection()
		_on_player_action_done(pre_state)


func _on_unit_attack_dropped(attacker_slot_index: int, target_slot_index: int) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre_state: BattleState = sys.state.clone()
	if sys.attack(true, attacker_slot_index, target_slot_index):
		_clear_selection()
		_on_player_action_done(pre_state)


func _on_unit_spell_dropped(caster_slot_index: int, target_slot_index: int, target_is_player_side: bool) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var target_board: Array[CardInstance] = sys.state.player_board if target_is_player_side else sys.state.enemy_board
	if target_slot_index < 0 or target_slot_index >= target_board.size():
		return
	var target_unit: CardInstance = target_board[target_slot_index]
	if target_unit == null:
		return
	var pre_state: BattleState = sys.state.clone()
	if sys.cast_unit_spell(true, caster_slot_index, target_unit.instance_id):
		_clear_selection()
		_on_player_action_done(pre_state)


func _on_enemy_hero_clicked() -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if selected_spell_caster_slot != -1:
		var pre_state_sp: BattleState = sys.state.clone()
		if sys.cast_unit_spell(true, selected_spell_caster_slot, -1):
			_clear_selection()
			_on_player_action_done(pre_state_sp)
		return
	if selected_player_slot != -1:
		var pre_state_atk: BattleState = sys.state.clone()
		if sys.attack(true, selected_player_slot, -1):
			_clear_selection()
			_on_player_action_done(pre_state_atk)


func _on_activate_altar_pressed() -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var pre_state: BattleState = sys.state.clone()
	if sys.activate_prepared_environment(true):
		_clear_selection()
		_on_player_action_done(pre_state)


func _clear_selection() -> void:
	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	_clear_all_target_highlights()
