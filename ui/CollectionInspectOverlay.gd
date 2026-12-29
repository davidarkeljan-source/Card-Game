class_name CollectionInspectOverlay
extends ColorRect

signal deck_change_requested(creature_id: String, delta: int)
signal open_spell_requested(spell_id: String)
signal closed()

enum Mode { NONE, CREATURE, SPELL }

var _built: bool = false
var _mode: Mode = Mode.NONE
var _filtered_list: Array = []
var _current_index: int = 0
var _current_creature: CardDefinition = null
var _current_spell: SpellDefinition = null

var _return_creature: CardDefinition = null
var _return_list: Array = []
var _return_index: int = 0

var _prev_btn: Button
var _next_btn: Button
var _preview_panel: PanelContainer
var _preview_mana_label: Label
var _preview_art_rect: TextureRect
var _preview_art_placeholder: ColorRect
var _preview_name_label: Label
var _preview_school_label: Label
var _preview_stats_label: Label
var _info_label: Label
var _deck_row: HBoxContainer
var _deck_minus_btn: Button
var _deck_count_label: Label
var _deck_plus_btn: Button
var _open_spell_btn: Button
var _spell_back_btn: Button
var _index_label: Label
var _close_btn: Button


func _ready() -> void:
	if not _built:
		_build_ui()


func _build_ui() -> void:
	if _built:
		return
	_built = true

	color = Color(0.0, 0.0, 0.0, 0.78)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	z_index = 100

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var frame_row := HBoxContainer.new()
	frame_row.add_theme_constant_override("separation", 16)
	frame_row.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(frame_row)

	_prev_btn = Button.new()
	_prev_btn.text = "←"
	_prev_btn.custom_minimum_size = Vector2(54, 110)
	_prev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prev_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_prev_btn.pressed.connect(func() -> void:
		_step(-1)
	)
	frame_row.add_child(_prev_btn)

	var modal := PanelContainer.new()
	modal.custom_minimum_size = Vector2(900, 540)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	frame_row.add_child(modal)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	modal.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(root_vbox)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(body)

	# Левая зона: крупный вид карты / заклинания
	_preview_panel = PanelContainer.new()
	_preview_panel.custom_minimum_size = Vector2(300, 410)
	_preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_preview_panel)

	var pv_margin := MarginContainer.new()
	pv_margin.add_theme_constant_override("margin_left", 16)
	pv_margin.add_theme_constant_override("margin_right", 16)
	pv_margin.add_theme_constant_override("margin_top", 16)
	pv_margin.add_theme_constant_override("margin_bottom", 16)
	pv_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_panel.add_child(pv_margin)

	var pv_vbox := VBoxContainer.new()
	pv_vbox.add_theme_constant_override("separation", 10)
	pv_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_margin.add_child(pv_vbox)

	_preview_mana_label = Label.new()
	_preview_mana_label.add_theme_font_size_override("font_size", 22)
	_preview_mana_label.modulate = Color(0.98, 0.85, 0.42, 1.0)
	_preview_mana_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_mana_label)

	_preview_art_rect = TextureRect.new()
	_preview_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_art_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_art_rect.visible = false
	_preview_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_art_rect)

	_preview_art_placeholder = ColorRect.new()
	_preview_art_placeholder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_art_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_art_placeholder)

	_preview_name_label = Label.new()
	_preview_name_label.add_theme_font_size_override("font_size", 23)
	_preview_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_name_label)

	_preview_school_label = Label.new()
	_preview_school_label.add_theme_font_size_override("font_size", 16)
	_preview_school_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_school_label.modulate = Color(0.88, 0.90, 0.94, 0.88)
	_preview_school_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_school_label)

	_preview_stats_label = Label.new()
	_preview_stats_label.add_theme_font_size_override("font_size", 22)
	_preview_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_stats_label)

	# Правая зона: подробная информация и действия
	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 12)
	info_col.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(info_col)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	info_col.add_child(scroll)

	_info_label = Label.new()
	_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.add_theme_font_size_override("font_size", 17)
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(_info_label)

	_deck_row = HBoxContainer.new()
	_deck_row.add_theme_constant_override("separation", 10)
	_deck_row.mouse_filter = Control.MOUSE_FILTER_PASS
	info_col.add_child(_deck_row)

	_deck_minus_btn = Button.new()
	_deck_minus_btn.text = "-"
	_deck_minus_btn.custom_minimum_size = Vector2(48, 42)
	_deck_minus_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_deck_minus_btn.pressed.connect(func() -> void:
		if _current_creature != null:
			deck_change_requested.emit(_current_creature.id, -1)
	)
	_deck_row.add_child(_deck_minus_btn)

	_deck_count_label = Label.new()
	_deck_count_label.custom_minimum_size = Vector2(84, 0)
	_deck_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_deck_count_label.add_theme_font_size_override("font_size", 18)
	_deck_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_row.add_child(_deck_count_label)

	_deck_plus_btn = Button.new()
	_deck_plus_btn.text = "+"
	_deck_plus_btn.custom_minimum_size = Vector2(48, 42)
	_deck_plus_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_deck_plus_btn.pressed.connect(func() -> void:
		if _current_creature != null:
			deck_change_requested.emit(_current_creature.id, 1)
	)
	_deck_row.add_child(_deck_plus_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_row.add_child(spacer)

	_open_spell_btn = Button.new()
	_open_spell_btn.custom_minimum_size = Vector2(200, 42)
	_open_spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_open_spell_btn.pressed.connect(_on_open_spell_pressed)
	_deck_row.add_child(_open_spell_btn)

	_spell_back_btn = Button.new()
	_spell_back_btn.custom_minimum_size = Vector2(180, 42)
	_spell_back_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_spell_back_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_spell_back_btn.visible = false
	_spell_back_btn.pressed.connect(_on_spell_back_pressed)
	info_col.add_child(_spell_back_btn)

	# Нижняя панель оверлея
	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 12)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(bottom_bar)

	_index_label = Label.new()
	_index_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_index_label.add_theme_font_size_override("font_size", 15)
	_index_label.modulate = Color(0.82, 0.85, 0.90, 0.9)
	_index_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(_index_label)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(180, 42)
	_close_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_btn.pressed.connect(close)
	bottom_bar.add_child(_close_btn)

	_next_btn = Button.new()
	_next_btn.text = "→"
	_next_btn.custom_minimum_size = Vector2(54, 110)
	_next_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_next_btn.pressed.connect(func() -> void:
		_step(1)
	)
	frame_row.add_child(_next_btn)


func show_creature(def: CardDefinition, filtered_list: Array = [], index: int = 0) -> void:
	if not _built:
		_build_ui()
	if def == null:
		return

	_mode = Mode.CREATURE
	_current_creature = def
	_current_spell = null
	_filtered_list = filtered_list if not filtered_list.is_empty() else [def]
	_current_index = clampi(index, 0, _filtered_list.size() - 1)

	_apply_preview_style(def.school, def.art_path)
	_preview_mana_label.text = tr("UI_COL_TILE_MANA") % def.mana_cost
	_preview_name_label.text = tr(def.name_key)
	_preview_school_label.text = tr(SchoolMeta.get_name_key(def.school))
	_preview_stats_label.text = tr("UI_COL_TILE_STATS") % [def.attack, def.health]

	var tags: Array[String] = TraitRegistry.collect_def_tags(def)
	var full_descs: Array[String] = TraitRegistry.format_full_descriptions(tags)
	var tags_str: String = tr("UI_CARD_NO_TRAITS") if full_descs.is_empty() else "\n• ".join(full_descs)
	if not full_descs.is_empty():
		tags_str = "\n• " + tags_str

	var school_name: String = tr(SchoolMeta.get_name_key(def.school))
	var details: String = tr("UI_INSPECT_CREATURE") % [tr(def.name_key), def.mana_cost, school_name, def.attack, def.health, tags_str]

	var sp: SpellDefinition = GameData.get_spell(def.default_spell_id)
	if sp != null:
		details += _format_spell_block(sp, tags)
	else:
		details += tr("UI_INSPECT_NO_SPELL")

	_info_label.text = details
	_deck_row.visible = true
	_open_spell_btn.text = tr("UI_COL_OPEN_SPELL")
	_open_spell_btn.disabled = (sp == null)
	_spell_back_btn.visible = false
	_close_btn.text = tr("UI_INSPECT_CLOSE")

	refresh_deck_state()
	_refresh_nav()
	visible = true


func show_spell(sp: SpellDefinition, filtered_list: Array = [], index: int = 0) -> void:
	if not _built:
		_build_ui()
	if sp == null:
		return

	_mode = Mode.SPELL
	_current_spell = sp
	_current_creature = null
	_filtered_list = filtered_list if not filtered_list.is_empty() else [sp]
	_current_index = clampi(index, 0, _filtered_list.size() - 1)

	_apply_preview_style(sp.school, "")
	_preview_mana_label.text = tr("UI_COL_TILE_MANA") % sp.mana_cost
	_preview_name_label.text = tr(sp.name_key)
	_preview_school_label.text = tr(SchoolMeta.get_name_key(sp.school))
	_preview_stats_label.text = tr("UI_COL_TILE_COOLDOWN") % sp.cooldown_turns

	var spell_text: String = _format_spell_block(sp, ["spell_rush"]).strip_edges()
	spell_text += "\n\n%s" % _get_effect_type_label(sp.effect_type)
	_info_label.text = spell_text

	_deck_row.visible = false
	_spell_back_btn.text = tr("UI_COL_BACK_INSPECT")
	_spell_back_btn.visible = (_return_creature != null)
	_close_btn.text = tr("UI_INSPECT_CLOSE")

	_refresh_nav()
	visible = true


func refresh_deck_state() -> void:
	if not _built or _mode != Mode.CREATURE or _current_creature == null:
		return
	var copies: int = SaveManager.get_deck_copies(_current_creature.id)
	var deck_full: bool = SaveManager.get_active_deck_size() >= SaveManager.MAX_DECK_SIZE
	_deck_count_label.text = "×%d / %d" % [copies, SaveManager.MAX_COPIES_PER_CREATURE]
	_deck_minus_btn.disabled = copies <= 0
	_deck_plus_btn.disabled = copies >= SaveManager.MAX_COPIES_PER_CREATURE or deck_full


func is_open() -> bool:
	return visible


func close() -> void:
	visible = false
	_mode = Mode.NONE
	_return_creature = null
	_return_list = []
	_return_index = 0
	closed.emit()


func _format_spell_block(sp: SpellDefinition, tags: Array[String]) -> String:
	var sp_school: String = tr(SchoolMeta.get_name_key(sp.school))
	var cd_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", sp.cooldown_turns) % sp.cooldown_turns
	var p0: int = sp.compute_power(0)
	var p1: int = sp.compute_power(1)
	var p2: int = sp.compute_power(2)
	var p3: int = sp.compute_power(3)
	var has_quick_spell: bool = TraitRegistry.has_family(tags, "spell_rush") or TraitRegistry.has_family(tags, "rush_spell") or TraitRegistry.has_family(tags, "quickcast")
	if has_quick_spell:
		return tr("UI_INSPECT_SPELL") % [tr(sp.name_key), sp.mana_cost, cd_str, sp_school, p0, p1, p2, p3]
	return tr("UI_INSPECT_SPELL_DELAYED") % [tr(sp.name_key), sp.mana_cost, cd_str, sp_school, p0, p1, p2]


func _get_effect_type_label(effect_type: SpellDefinition.EffectType) -> String:
	match effect_type:
		SpellDefinition.EffectType.HEAL_LIFESTEAL: return tr("UI_COL_EFFECT_HEAL_LIFESTEAL")
		SpellDefinition.EffectType.DRAW_CARDS: return tr("UI_COL_EFFECT_DRAW_CARDS")
		SpellDefinition.EffectType.STUN_CONTROL: return tr("UI_COL_EFFECT_STUN_CONTROL")
		SpellDefinition.EffectType.BUFF_STATS: return tr("UI_COL_EFFECT_BUFF_STATS")
		_: return tr("UI_COL_EFFECT_DAMAGE")


func _apply_preview_style(school: CardDefinition.School, art_path: String) -> void:
	var school_col: Color = SchoolMeta.get_color(school)
	var style := StyleBoxFlat.new()
	style.bg_color = school_col.darkened(0.65)
	style.border_color = school_col.lightened(0.25)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	_preview_panel.add_theme_stylebox_override("panel", style)

	if art_path != "" and ResourceLoader.exists(art_path):
		var tex := load(art_path) as Texture2D
		if tex != null:
			_preview_art_rect.texture = tex
			_preview_art_rect.visible = true
			_preview_art_placeholder.visible = false
			return
	_preview_art_rect.visible = false
	_preview_art_placeholder.color = school_col.darkened(0.32)
	_preview_art_placeholder.visible = true


func _refresh_nav() -> void:
	var total: int = _filtered_list.size()
	_index_label.text = "%d / %d" % [_current_index + 1, total] if total > 0 else "0 / 0"
	_prev_btn.disabled = _current_index <= 0
	_next_btn.disabled = _current_index >= total - 1


func _step(delta: int) -> void:
	var next_idx: int = _current_index + delta
	if next_idx < 0 or next_idx >= _filtered_list.size():
		return
	var item: Variant = _filtered_list[next_idx]
	if _mode == Mode.CREATURE and item is CardDefinition:
		show_creature(item as CardDefinition, _filtered_list, next_idx)
	elif _mode == Mode.SPELL and item is SpellDefinition:
		_return_creature = null
		show_spell(item as SpellDefinition, _filtered_list, next_idx)


func _on_open_spell_pressed() -> void:
	if _current_creature == null or _current_creature.default_spell_id == "":
		return
	_return_creature = _current_creature
	_return_list = _filtered_list
	_return_index = _current_index
	open_spell_requested.emit(_current_creature.default_spell_id)


func _on_spell_back_pressed() -> void:
	if _return_creature == null:
		return
	var def: CardDefinition = _return_creature
	var ret_list: Array = _return_list
	var ret_index: int = _return_index
	_return_creature = null
	_return_list = []
	_return_index = 0
	show_creature(def, ret_list, ret_index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close()
			accept_event()
