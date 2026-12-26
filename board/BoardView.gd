class_name BoardView
extends Control

signal end_turn_pressed

const SLOT_SCENE: PackedScene = preload("res://board/board_slot.tscn")
const CARD_SCENE: PackedScene = preload("res://board/card_widget.tscn")
const HAND_CARD_WIDTH: float = 190.0
const TABLE_CAPTURE_PAD_X: float = 34.0
const TABLE_CAPTURE_PAD_Y: float = 18.0
const HERO_BADGE_SIZE: Vector2 = Vector2(78.0, 42.0)

var sys: ActionSystem
var visual_queue: VisualQueue = null
var display_state: BattleState = null
var selected_hand_index: int = -1
var selected_player_slot: int = -1
var selected_spell_caster_slot: int = -1
var last_inspected_card: CardInstance = null
var victory_reward: Dictionary = {}
var _ui_built: bool = false

var top_hud_label: Label
var hint_label: Label
var hand_count_label: Label
var enemy_hero_btn: Button
var return_hub_btn: Button
var end_btn: Button
var context_spell_btn: Button
var log_last_label: Label
var log_toggle_btn: Button
var log_drawer: BattleLogDrawer
var lanes_vbox: VBoxContainer
var enemy_lane: HBoxContainer
var player_lane: HBoxContainer
var enemy_right_spacer: Control
var player_right_spacer: Control
var enemy_row: HBoxContainer
var player_row: HBoxContainer
var hand_row: HBoxContainer
var inspect_popup: CardInspectPopup

var table_bg_tex: TextureRect
var table_planks_layer: Control
var _enemy_hero_style_normal: StyleBoxFlat
var _enemy_hero_style_hover: StyleBoxFlat
var _enemy_hero_style_target: StyleBoxFlat

var altar_square: AltarPanel

var enemy_env_indicator: PanelContainer
var _enemy_env_style: StyleBoxFlat
var _enemy_env_label: Label
var player_env_indicator: PanelContainer
var _player_env_style: StyleBoxFlat
var _player_env_label: Label

var enemy_slots: Array[BoardSlot] = []
var player_slots: Array[BoardSlot] = []
var hand_widgets: Array[CardWidget] = []


func setup_view(p_sys: ActionSystem) -> void:
	sys = p_sys
	display_state = null
	victory_reward.clear()
	_clear_selection()
	_build_ui()
	if return_hub_btn != null:
		return_hub_btn.visible = false
	if log_drawer != null:
		log_drawer.reset()
	refresh_all()


func set_victory_reward(reward: Dictionary) -> void:
	victory_reward = reward.duplicate(true)


func set_table_texture(tex: Texture2D) -> void:
	if table_bg_tex == null:
		return
	table_bg_tex.texture = tex
	table_bg_tex.visible = tex != null
	if table_planks_layer != null:
		table_planks_layer.visible = tex == null


func get_table_capture_rect() -> Rect2:
	if enemy_lane == null or player_lane == null:
		var fallback_sz: Vector2 = size if size.x > 1.0 and size.y > 1.0 else Vector2(1920.0, 1080.0)
		return Rect2(Vector2.ZERO, fallback_sz)

	var combined: Rect2 = Rect2(enemy_lane.global_position - global_position, enemy_lane.size)
	var player_local_pos: Vector2 = player_lane.global_position - global_position
	var player_peek_bottom: float = player_local_pos.y + player_lane.size.y * 0.34
	combined = combined.merge(Rect2(player_local_pos, Vector2(player_lane.size.x, player_lane.size.y * 0.34)))

	if enemy_hero_btn != null:
		combined = combined.merge(Rect2(enemy_hero_btn.global_position - global_position, enemy_hero_btn.size))
	if enemy_env_indicator != null:
		combined = combined.merge(Rect2(enemy_env_indicator.global_position - global_position, enemy_env_indicator.size))
	if player_env_indicator != null:
		var p_ind_pos: Vector2 = player_env_indicator.global_position - global_position
		combined = combined.merge(Rect2(p_ind_pos, Vector2(player_env_indicator.size.x, 1.0)))
	if enemy_right_spacer != null:
		combined = combined.merge(Rect2(enemy_right_spacer.global_position - global_position, enemy_right_spacer.size))
	if player_right_spacer != null:
		var p_sp_pos: Vector2 = player_right_spacer.global_position - global_position
		combined = combined.merge(Rect2(p_sp_pos, Vector2(player_right_spacer.size.x, 1.0)))

	if player_peek_bottom > combined.position.y + 10.0:
		combined.size.y = minf(combined.size.y, player_peek_bottom - combined.position.y)

	var padded := combined.grow_individual(
		TABLE_CAPTURE_PAD_X,
		TABLE_CAPTURE_PAD_Y,
		TABLE_CAPTURE_PAD_X,
		0.0
	)
	var max_w: float = size.x if size.x > 1.0 else 1920.0
	var max_h: float = size.y if size.y > 1.0 else 1080.0
	return padded.intersection(Rect2(0.0, 0.0, max_w, max_h))


func get_unit_at_local_point(local_pt: Vector2) -> CardInstance:
	for s in enemy_slots:
		if s != null and s.unit != null:
			var r := Rect2(s.global_position - global_position, s.size)
			if r.has_point(local_pt):
				return s.unit
	for s in player_slots:
		if s != null and s.unit != null:
			var r := Rect2(s.global_position - global_position, s.size)
			if r.has_point(local_pt):
				return s.unit
	return null


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_build_table_surface()

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vbox.offset_left = 14.0
	root_vbox.offset_right = -14.0
	root_vbox.offset_top = 8.0
	root_vbox.offset_bottom = -8.0
	root_vbox.add_theme_constant_override("separation", 8)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	# 1. Верхняя полоса (без старой кнопки ХП босса — ХП перенесено на стол)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	top_hud_label = Label.new()
	top_hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hud_label.add_theme_font_size_override("font_size", 20)
	top_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_hud_label)

	return_hub_btn = Button.new()
	return_hub_btn.text = tr("UI_BATTLE_RETURN_HUB")
	return_hub_btn.custom_minimum_size = Vector2(210.0, 48.0)
	return_hub_btn.add_theme_font_size_override("font_size", 18)
	return_hub_btn.visible = false
	return_hub_btn.pressed.connect(func() -> void:
		if not _is_interaction_blocked():
			GameDirector.go_to_hub()
	)
	top_bar.add_child(return_hub_btn)

	var boss_view_btn := Button.new()
	boss_view_btn.text = tr("UI_BATTLE_BOSS_VIEW")
	boss_view_btn.custom_minimum_size = Vector2(180.0, 48.0)
	boss_view_btn.add_theme_font_size_override("font_size", 18)
	boss_view_btn.pressed.connect(func() -> void:
		if not _is_interaction_blocked():
			EventBus.toggle_boss_view_requested.emit(true)
	)
	top_bar.add_child(boss_view_btn)

	end_btn = Button.new()
	end_btn.text = tr("UI_BATTLE_END_TURN")
	end_btn.custom_minimum_size = Vector2(180.0, 48.0)
	end_btn.add_theme_font_size_override("font_size", 18)
	end_btn.pressed.connect(func() -> void:
		if _is_interaction_blocked():
			return
		_clear_selection()
		end_turn_pressed.emit()
	)
	top_bar.add_child(end_btn)

	# 2. Расширенный стол: индикатор ХП босса сверху + ряды с индикаторами окружения
	lanes_vbox = VBoxContainer.new()
	lanes_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lanes_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lanes_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lanes_vbox.add_theme_constant_override("separation", 10)
	lanes_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(lanes_vbox)

	var boss_hp_wrap := HBoxContainer.new()
	boss_hp_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	boss_hp_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	lanes_vbox.add_child(boss_hp_wrap)

	_build_enemy_hero_badge()
	boss_hp_wrap.add_child(enemy_hero_btn)

	enemy_lane = HBoxContainer.new()
	enemy_lane.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_lane.add_theme_constant_override("separation", 12)
	enemy_lane.mouse_filter = Control.MOUSE_FILTER_PASS
	lanes_vbox.add_child(enemy_lane)

	var e_ind: Dictionary = AltarPanel.create_env_indicator()
	enemy_env_indicator = e_ind["panel"] as PanelContainer
	_enemy_env_style = e_ind["style"] as StyleBoxFlat
	_enemy_env_label = e_ind["label"] as Label
	enemy_lane.add_child(enemy_env_indicator)

	enemy_row = HBoxContainer.new()
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.add_theme_constant_override("separation", 10)
	enemy_row.mouse_filter = Control.MOUSE_FILTER_PASS
	enemy_lane.add_child(enemy_row)

	enemy_right_spacer = Control.new()
	enemy_right_spacer.custom_minimum_size = Vector2(42.0, 0.0)
	enemy_right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_lane.add_child(enemy_right_spacer)

	player_lane = HBoxContainer.new()
	player_lane.alignment = BoxContainer.ALIGNMENT_CENTER
	player_lane.add_theme_constant_override("separation", 12)
	player_lane.mouse_filter = Control.MOUSE_FILTER_PASS
	lanes_vbox.add_child(player_lane)

	var p_ind: Dictionary = AltarPanel.create_env_indicator()
	player_env_indicator = p_ind["panel"] as PanelContainer
	_player_env_style = p_ind["style"] as StyleBoxFlat
	_player_env_label = p_ind["label"] as Label
	player_lane.add_child(player_env_indicator)

	player_row = HBoxContainer.new()
	player_row.alignment = BoxContainer.ALIGNMENT_CENTER
	player_row.add_theme_constant_override("separation", 10)
	player_row.mouse_filter = Control.MOUSE_FILTER_PASS
	player_lane.add_child(player_row)

	player_right_spacer = Control.new()
	player_right_spacer.custom_minimum_size = Vector2(42.0, 0.0)
	player_right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_lane.add_child(player_right_spacer)

	for i in range(sys.state.config.board_slots_per_side):
		var e_slot: BoardSlot = SLOT_SCENE.instantiate()
		e_slot.slot_index = i
		e_slot.is_player_side = false
		e_slot.spell_drop_validator = can_spell_drop_on_slot
		e_slot.slot_clicked.connect(_on_slot_clicked)
		e_slot.slot_double_clicked.connect(_on_slot_double_clicked)
		_connect_optional_drag_signals(e_slot)
		enemy_row.add_child(e_slot)
		enemy_slots.append(e_slot)

		var p_slot: BoardSlot = SLOT_SCENE.instantiate()
		p_slot.slot_index = i
		p_slot.is_player_side = true
		p_slot.spell_drop_validator = can_spell_drop_on_slot
		p_slot.slot_clicked.connect(_on_slot_clicked)
		p_slot.slot_double_clicked.connect(_on_slot_double_clicked)
		p_slot.spell_button_clicked.connect(_on_slot_spell_clicked)
		_connect_optional_drag_signals(p_slot)
		player_row.add_child(p_slot)
		player_slots.append(p_slot)

	# 3. Компактная нижняя полоса над рукой
	var bottom_bar := HBoxContainer.new()
	bottom_bar.custom_minimum_size = Vector2(0.0, 44.0)
	bottom_bar.add_theme_constant_override("separation", 12)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(bottom_bar)

	hand_count_label = Label.new()
	hand_count_label.custom_minimum_size = Vector2(130.0, 0.0)
	hand_count_label.add_theme_font_size_override("font_size", 17)
	hand_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(hand_count_label)

	hint_label = Label.new()
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.clip_text = true
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(hint_label)

	log_drawer = BattleLogDrawer.new()
	log_last_label = log_drawer.create_last_label()
	bottom_bar.add_child(log_last_label)

	context_spell_btn = Button.new()
	context_spell_btn.custom_minimum_size = Vector2(280.0, 44.0)
	context_spell_btn.add_theme_font_size_override("font_size", 16)
	context_spell_btn.visible = false
	context_spell_btn.pressed.connect(_on_context_spell_pressed)
	bottom_bar.add_child(context_spell_btn)

	log_toggle_btn = log_drawer.create_toggle_button()
	bottom_bar.add_child(log_toggle_btn)

	# 4. Увеличенная зона руки (слева оставлено место под квадрат Алтаря)
	var bottom_area := HBoxContainer.new()
	bottom_area.custom_minimum_size = Vector2(0.0, 292.0)
	bottom_area.add_theme_constant_override("separation", 10)
	bottom_area.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(bottom_area)

	var altar_spacer := Control.new()
	altar_spacer.custom_minimum_size = Vector2(AltarPanel.SQUARE_SIZE + AltarPanel.MARGIN, 0.0)
	altar_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_area.add_child(altar_spacer)

	hand_row = HBoxContainer.new()
	hand_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_row.custom_minimum_size = Vector2(0.0, 292.0)
	hand_row.add_theme_constant_override("separation", 8)
	hand_row.mouse_filter = Control.MOUSE_FILTER_PASS
	bottom_area.add_child(hand_row)

	for i in range(sys.state.config.hand_limit):
		hand_widgets.append(_create_hand_widget())

	# 5. Квадрат Алтаря окружения в нижнем левом углу
	altar_square = AltarPanel.new()
	altar_square.activate_requested.connect(_on_altar_activate_requested)
	add_child(altar_square)

	# 6. Выдвижная история боя над нижней панелью
	add_child(log_drawer)

	inspect_popup = CardInspectPopup.new()
	add_child(inspect_popup)


func _build_table_surface() -> void:
	var base_bg := ColorRect.new()
	base_bg.color = Color(0.14, 0.10, 0.08, 1.0)
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base_bg)

	# Процедурные деревянные доски столешницы (видны сквозь пустые слоты до загрузки PNG стола)
	table_planks_layer = VBoxContainer.new()
	table_planks_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	table_planks_layer.add_theme_constant_override("separation", 3)
	table_planks_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table_planks_layer)

	var plank_colors: Array[Color] = [
		Color(0.17, 0.12, 0.09, 1.0),
		Color(0.20, 0.14, 0.10, 1.0),
		Color(0.18, 0.13, 0.09, 1.0),
		Color(0.21, 0.15, 0.11, 1.0),
		Color(0.19, 0.13, 0.10, 1.0),
		Color(0.16, 0.11, 0.08, 1.0)
	]
	for col in plank_colors:
		var plank := ColorRect.new()
		plank.color = col
		plank.size_flags_vertical = Control.SIZE_EXPAND_FILL
		plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		table_planks_layer.add_child(plank)

	table_bg_tex = TextureRect.new()
	table_bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	table_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table_bg_tex.visible = false
	table_bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(table_bg_tex)


func _build_enemy_hero_badge() -> void:
	enemy_hero_btn = Button.new()
	enemy_hero_btn.name = "BossHPBadge"
	enemy_hero_btn.custom_minimum_size = HERO_BADGE_SIZE
	enemy_hero_btn.text = str(sys.state.enemy_hp)
	enemy_hero_btn.tooltip_text = tr("UI_BATTLE_TARGET_BOSS") % sys.state.enemy_hp
	enemy_hero_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	enemy_hero_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	enemy_hero_btn.focus_mode = Control.FOCUS_NONE
	enemy_hero_btn.add_theme_font_size_override("font_size", 24)
	enemy_hero_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	enemy_hero_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90, 1.0))
	enemy_hero_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.90, 0.72, 1.0))
	enemy_hero_btn.add_theme_color_override("font_outline_color", Color(0.14, 0.04, 0.04, 0.95))
	enemy_hero_btn.add_theme_constant_override("outline_size", 3)

	_enemy_hero_style_normal = StyleBoxFlat.new()
	_enemy_hero_style_normal.bg_color = Color(0.81, 0.12, 0.16, 0.98)
	_enemy_hero_style_normal.border_color = Color(0.91, 0.68, 0.24, 1.0)
	_enemy_hero_style_normal.set_border_width_all(3)
	_enemy_hero_style_normal.set_corner_radius_all(10)
	_enemy_hero_style_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	_enemy_hero_style_normal.shadow_size = 5
	_enemy_hero_style_normal.shadow_offset = Vector2(0.0, 2.0)

	_enemy_hero_style_hover = _enemy_hero_style_normal.duplicate() as StyleBoxFlat
	_enemy_hero_style_hover.bg_color = Color(0.91, 0.18, 0.21, 1.0)
	_enemy_hero_style_hover.border_color = Color(1.0, 0.84, 0.36, 1.0)

	_enemy_hero_style_target = _enemy_hero_style_normal.duplicate() as StyleBoxFlat
	_enemy_hero_style_target.bg_color = Color(0.88, 0.14, 0.18, 1.0)
	_enemy_hero_style_target.border_color = Color(1.0, 0.92, 0.38, 1.0)
	_enemy_hero_style_target.set_border_width_all(4)

	enemy_hero_btn.add_theme_stylebox_override("normal", _enemy_hero_style_normal)
	enemy_hero_btn.add_theme_stylebox_override("hover", _enemy_hero_style_hover)
	enemy_hero_btn.add_theme_stylebox_override("pressed", _enemy_hero_style_hover)
	enemy_hero_btn.pressed.connect(_on_enemy_hero_clicked)


func _refresh_enemy_hero_style(st: BattleState) -> void:
	if enemy_hero_btn == null:
		return
	var is_targetable: bool = false
	if not st.game_over and st.is_player_turn:
		if selected_player_slot != -1 and selected_player_slot < st.player_board.size():
			var atk: CardInstance = st.player_board[selected_player_slot]
			if atk != null and atk.actions_left > 0 and not atk.is_stunned and not atk.is_dormant() and atk.current_attack > 0:
				var rush_blocks_hero: bool = atk.turns_on_board == 0 and atk.has_rush() and not atk.has_charge()
				var opp_has_taunt: bool = false
				for eu in st.enemy_board:
					if eu != null and eu.has_taunt():
						opp_has_taunt = true
						break
				is_targetable = (not rush_blocks_hero) and (not opp_has_taunt)
		elif selected_spell_caster_slot != -1 and selected_spell_caster_slot < st.player_board.size():
			var caster: CardInstance = st.player_board[selected_spell_caster_slot]
			if caster != null and caster.bound_spell != null:
				var tt: SpellDefinition.TargetType = caster.bound_spell.target_type
				if tt == SpellDefinition.TargetType.ENEMY_HERO or tt == SpellDefinition.TargetType.ENEMY_UNIT:
					is_targetable = sys._is_valid_spell_target(true, caster.bound_spell, -1)
	enemy_hero_btn.add_theme_stylebox_override("normal", _enemy_hero_style_target if is_targetable else _enemy_hero_style_normal)


func _create_hand_widget() -> CardWidget:
	var widget: CardWidget = CARD_SCENE.instantiate()
	widget.visible = false
	widget.card_clicked.connect(_on_hand_card_clicked)
	widget.card_double_clicked.connect(_on_hand_card_double_clicked)
	hand_row.add_child(widget)
	return widget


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
	if end_btn != null:
		end_btn.disabled = st.game_over or not st.is_player_turn
	enemy_hero_btn.text = str(st.enemy_hp)
	enemy_hero_btn.tooltip_text = tr("UI_BATTLE_TARGET_BOSS") % st.enemy_hp
	_refresh_enemy_hero_style(st)
	hand_count_label.text = tr("UI_BATTLE_HAND") % [st.player_hand.size(), st.config.hand_limit]

	if altar_square != null:
		altar_square.refresh(st)
	AltarPanel.update_env_indicator(st.enemy_half_env, _enemy_env_style, _enemy_env_label, enemy_env_indicator)
	AltarPanel.update_env_indicator(st.player_half_env, _player_env_style, _player_env_label, player_env_indicator)

	for i in range(player_slots.size()):
		player_slots[i].set_unit(st.player_board[i], st.player_mana)
		enemy_slots[i].set_unit(st.enemy_board[i], st.enemy_mana)

	_refresh_drop_target_highlights(st)

	if selected_player_slot >= 0 and selected_player_slot < player_slots.size():
		player_slots[selected_player_slot].set_highlighted(true)
	if selected_spell_caster_slot >= 0 and selected_spell_caster_slot < player_slots.size():
		player_slots[selected_spell_caster_slot].set_highlighted(true)

	_refresh_hand_widgets(st)
	_refresh_context_spell_button(st)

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


func _refresh_drop_target_highlights(st: BattleState) -> void:
	if st.game_over or not st.is_player_turn:
		return

	if selected_hand_index != -1 and selected_hand_index < st.player_hand.size():
		var hand_card: CardInstance = st.player_hand[selected_hand_index]
		if hand_card == null or hand_card.current_mana_cost > st.player_mana:
			return
		var can_fuse: bool = hand_card.has_magnetic()
		for p_slot in player_slots:
			if p_slot.unit == null or (can_fuse and not p_slot.unit.is_dormant()):
				p_slot.set_valid_drop_target(true)
		return

	if selected_spell_caster_slot != -1:
		for p_slot in player_slots:
			if can_spell_drop_on_slot(selected_spell_caster_slot, p_slot):
				p_slot.set_valid_drop_target(true)
		for e_slot in enemy_slots:
			if can_spell_drop_on_slot(selected_spell_caster_slot, e_slot):
				e_slot.set_valid_drop_target(true)
		return

	if selected_player_slot != -1 and selected_player_slot < st.player_board.size():
		var atk: CardInstance = st.player_board[selected_player_slot]
		if atk == null or atk.actions_left <= 0 or atk.is_stunned or atk.is_dormant() or atk.current_attack <= 0:
			return
		var opp_has_taunt: bool = false
		for eu in st.enemy_board:
			if eu != null and eu.has_taunt():
				opp_has_taunt = true
				break
		for e_slot in enemy_slots:
			if e_slot.unit == null or e_slot.unit.is_dormant() or e_slot.unit.has_stealth:
				continue
			if not opp_has_taunt or e_slot.unit.has_taunt():
				e_slot.set_valid_drop_target(true)


func _refresh_hand_widgets(st: BattleState) -> void:
	var hand_count: int = st.player_hand.size()
	while hand_widgets.size() < hand_count:
		hand_widgets.append(_create_hand_widget())

	if hand_count > 1:
		var viewport_w: float = get_viewport_rect().size.x
		if viewport_w <= 0.0:
			viewport_w = 1920.0
		var avail_w: float = maxf(900.0, viewport_w - (AltarPanel.SQUARE_SIZE + AltarPanel.MARGIN + 36.0))
		var ideal_sep: float = 8.0
		var needed_w: float = HAND_CARD_WIDTH * float(hand_count) + ideal_sep * float(hand_count - 1)
		if needed_w > avail_w:
			var fit_sep: int = floori((avail_w - HAND_CARD_WIDTH * float(hand_count)) / float(hand_count - 1))
			hand_row.add_theme_constant_override("separation", maxi(-36, fit_sep))
		else:
			hand_row.add_theme_constant_override("separation", int(ideal_sep))

	for i in range(hand_widgets.size()):
		var w: CardWidget = hand_widgets[i]
		if i < hand_count:
			w.visible = true
			w.setup_card(i, st.player_hand[i])
			var is_sel: bool = (i == selected_hand_index)
			w.set_selected(is_sel)
			w.z_index = 2 if is_sel else 0
		else:
			w.visible = false
			w.set_selected(false)
			w.z_index = 0

	call_deferred("_apply_hand_fan", hand_count)


func _apply_hand_fan(visible_count: int) -> void:
	if visible_count <= 0:
		return
	if visible_count == 1:
		hand_widgets[0].set_fan_transform(Vector2.ZERO, 0.0)
		return

	var center: float = float(visible_count - 1) * 0.5
	for i in range(visible_count):
		var t: float = (float(i) - center) / maxf(center, 1.0)
		var rot_rad: float = deg_to_rad(t * 8.0)
		var y_drop: float = absf(t) * absf(t) * 26.0
		hand_widgets[i].set_fan_transform(Vector2(0.0, y_drop), rot_rad)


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


func _on_hand_card_clicked(widget: CardWidget) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	var idx: int = widget.hand_index
	selected_hand_index = -1 if selected_hand_index == idx else idx
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	last_inspected_card = widget.card if selected_hand_index != -1 else null
	refresh_all()


func _on_hand_card_double_clicked(widget: CardWidget) -> void:
	if _is_interaction_blocked() or widget == null or widget.card == null:
		return
	last_inspected_card = widget.card
	inspect_popup.show_card_instance(widget.card)


func _on_slot_double_clicked(slot: BoardSlot) -> void:
	if _is_interaction_blocked() or slot == null or slot.unit == null:
		return
	last_inspected_card = slot.unit
	inspect_popup.show_card_instance(slot.unit)


func _on_altar_activate_requested() -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return
	if sys.state.player_prepared_env != null and sys.state.player_prepared_env.is_ready_to_activate():
		await _run_player_action(func() -> bool:
			return sys.activate_prepared_environment(true)
		)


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


func can_spell_drop_on_slot(caster_slot: int, target_slot: BoardSlot) -> bool:
	if sys == null or sys.state == null or target_slot == null or target_slot.unit == null:
		return false
	if caster_slot < 0 or caster_slot >= sys.state.player_board.size():
		return false
	var caster: CardInstance = sys.state.player_board[caster_slot]
	if caster == null or caster.bound_spell == null:
		return false
	return sys._is_valid_spell_target(true, caster.bound_spell, target_slot.unit.instance_id)


func _can_spell_target_slot(slot: BoardSlot) -> bool:
	return can_spell_drop_on_slot(selected_spell_caster_slot, slot)


func _on_slot_clicked(slot: BoardSlot) -> void:
	if _is_interaction_blocked() or sys.state.game_over or not sys.state.is_player_turn:
		return

	if selected_hand_index != -1:
		var can_play_here: bool = false
		if slot.is_player_side:
			if slot.unit == null:
				can_play_here = true
			elif selected_hand_index < sys.state.player_hand.size():
				var hand_card: CardInstance = sys.state.player_hand[selected_hand_index]
				can_play_here = hand_card != null and hand_card.has_magnetic() and not slot.unit.is_dormant()
		if can_play_here:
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
		if selected_spell_caster_slot < sys.state.player_board.size():
			var caster: CardInstance = sys.state.player_board[selected_spell_caster_slot]
			if caster != null and caster.bound_spell != null:
				var tt: SpellDefinition.TargetType = caster.bound_spell.target_type
				if (tt == SpellDefinition.TargetType.ENEMY_HERO or tt == SpellDefinition.TargetType.ENEMY_UNIT) and sys._is_valid_spell_target(true, caster.bound_spell, -1):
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
	if target_slot != null and target_slot.is_player_side:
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
	if target_slot != null and can_spell_drop_on_slot(caster_slot, target_slot):
		var target_uid: int = target_slot.unit.instance_id
		await _run_player_action(func() -> bool:
			return sys.cast_unit_spell(true, caster_slot, target_uid)
		)


func _clear_selection() -> void:
	selected_hand_index = -1
	selected_player_slot = -1
	selected_spell_caster_slot = -1
	last_inspected_card = null
