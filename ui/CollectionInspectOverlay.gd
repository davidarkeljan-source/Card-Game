class_name CollectionInspectOverlay
extends Control

signal deck_change_requested(creature_id: String, delta: int)
signal open_spell_requested(spell_id: String)
signal character_opened(char_id: String)
signal closed()

const KIND_NONE: String = ""
const KIND_CREATURE: String = "creature"
const KIND_SPELL: String = "spell"
const KIND_CHARACTER: String = "character"

const EMOTION_ORDER: Array[String] = ["CALM", "SMUG", "AGGRESSIVE", "NERVOUS", "PANIC"]

var back_stack: Array[Dictionary] = []

var _built: bool = false
var _current_kind: String = KIND_NONE
var _current_creature: CardDefinition = null
var _current_spell: SpellDefinition = null
var _current_character: CharacterDefinition = null
var _filtered_list: Array = []
var _current_index: int = 0
var _char_mode_chronology: bool = false
var _selected_emotion_key: String = ""
var _current_emotions: Array[Dictionary] = []

var _backdrop: ColorRect
var _prev_btn: Button
var _next_btn: Button
var _back_nav_btn: Button
var _close_btn: Button
var _index_label: Label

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
var _deck_total_label: Label
var _open_spell_btn: Button

var _spell_section: VBoxContainer
var _escalation_title_label: Label
var _escalation_grid: GridContainer
var _carriers_title_label: Label
var _carriers_vbox: VBoxContainer

var _char_section: VBoxContainer
var _emotions_title_label: Label
var _emotions_row: HFlowContainer
var _recap_btn: Button
var _chronology_btn: Button
var _lore_scroll: ScrollContainer
var _lore_vbox: VBoxContainer
var _lore_hidden_label: Label


func _ready() -> void:
	if not _built:
		_build_ui()


func _build_ui() -> void:
	if _built:
		return
	_built = true

	visible = false
	z_index = 100
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.03, 0.04, 0.06, 0.80)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var frame_row := HBoxContainer.new()
	frame_row.add_theme_constant_override("separation", 16)
	frame_row.alignment = BoxContainer.ALIGNMENT_CENTER
	frame_row.mouse_filter = Control.MOUSE_FILTER_PASS
	center.add_child(frame_row)

	_prev_btn = Button.new()
	_prev_btn.text = "←"
	_prev_btn.custom_minimum_size = Vector2(56, 120)
	_prev_btn.add_theme_font_size_override("font_size", 26)
	_prev_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_prev_btn.pressed.connect(_on_prev_pressed)
	frame_row.add_child(_prev_btn)

	var modal := PanelContainer.new()
	modal.custom_minimum_size = Vector2(1100, 680)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var modal_style := StyleBoxFlat.new()
	modal_style.bg_color = Color(0.11, 0.13, 0.18, 0.98)
	modal_style.border_color = Color(0.42, 0.48, 0.62, 1.0)
	modal_style.set_border_width_all(2)
	modal_style.set_corner_radius_all(10)
	modal.add_theme_stylebox_override("panel", modal_style)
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
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(body)

	# Левая колонка превью
	_preview_panel = PanelContainer.new()
	_preview_panel.custom_minimum_size = Vector2(360, 0)
	_preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_panel.mouse_filter = Control.MOUSE_FILTER_PASS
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
	_preview_art_rect.custom_minimum_size = Vector2(0, 260)
	_preview_art_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_art_rect.visible = false
	_preview_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_art_rect)

	_preview_art_placeholder = ColorRect.new()
	_preview_art_placeholder.custom_minimum_size = Vector2(0, 240)
	_preview_art_placeholder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_art_placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_art_placeholder)

	_preview_name_label = Label.new()
	_preview_name_label.add_theme_font_size_override("font_size", 23)
	_preview_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_name_label)

	_preview_school_label = Label.new()
	_preview_school_label.add_theme_font_size_override("font_size", 16)
	_preview_school_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_school_label.modulate = Color(0.86, 0.88, 0.94, 0.90)
	_preview_school_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_school_label)

	_preview_stats_label = Label.new()
	_preview_stats_label.add_theme_font_size_override("font_size", 22)
	_preview_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_vbox.add_child(_preview_stats_label)

	# Правая колонка информации
	var info_scroll := ScrollContainer.new()
	info_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(info_scroll)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 12)
	info_col.mouse_filter = Control.MOUSE_FILTER_PASS
	info_scroll.add_child(info_col)

	_info_label = Label.new()
	_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.add_theme_font_size_override("font_size", 16)
	_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_col.add_child(_info_label)

	# Секция существа: управление копиями и переход к заклинанию
	_deck_row = HBoxContainer.new()
	_deck_row.add_theme_constant_override("separation", 10)
	_deck_row.mouse_filter = Control.MOUSE_FILTER_PASS
	info_col.add_child(_deck_row)

	_deck_minus_btn = Button.new()
	_deck_minus_btn.text = "-"
	_deck_minus_btn.custom_minimum_size = Vector2(52, 42)
	_deck_minus_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_deck_minus_btn.pressed.connect(func() -> void:
		if _current_creature != null:
			deck_change_requested.emit(_current_creature.id, -1)
	)
	_deck_row.add_child(_deck_minus_btn)

	_deck_count_label = Label.new()
	_deck_count_label.custom_minimum_size = Vector2(54, 0)
	_deck_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_deck_count_label.add_theme_font_size_override("font_size", 18)
	_deck_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_row.add_child(_deck_count_label)

	_deck_plus_btn = Button.new()
	_deck_plus_btn.text = "+"
	_deck_plus_btn.custom_minimum_size = Vector2(52, 42)
	_deck_plus_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_deck_plus_btn.pressed.connect(func() -> void:
		if _current_creature != null:
			deck_change_requested.emit(_current_creature.id, 1)
	)
	_deck_row.add_child(_deck_plus_btn)

	_deck_total_label = Label.new()
	_deck_total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_total_label.add_theme_font_size_override("font_size", 15)
	_deck_total_label.modulate = Color(0.84, 0.88, 0.94, 0.92)
	_deck_total_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_row.add_child(_deck_total_label)

	_open_spell_btn = Button.new()
	_open_spell_btn.custom_minimum_size = Vector2(240, 44)
	_open_spell_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_open_spell_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_open_spell_btn.pressed.connect(_on_open_spell_pressed)
	info_col.add_child(_open_spell_btn)

	# Секция заклинания: таблица эскалации и кликабельные носители
	_spell_section = VBoxContainer.new()
	_spell_section.visible = false
	_spell_section.add_theme_constant_override("separation", 10)
	_spell_section.mouse_filter = Control.MOUSE_FILTER_PASS
	info_col.add_child(_spell_section)

	_escalation_title_label = Label.new()
	_escalation_title_label.add_theme_font_size_override("font_size", 16)
	_escalation_title_label.modulate = Color(0.95, 0.86, 0.56, 1.0)
	_escalation_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spell_section.add_child(_escalation_title_label)

	_escalation_grid = GridContainer.new()
	_escalation_grid.columns = 4
	_escalation_grid.add_theme_constant_override("h_separation", 8)
	_escalation_grid.add_theme_constant_override("v_separation", 6)
	_escalation_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spell_section.add_child(_escalation_grid)

	_carriers_title_label = Label.new()
	_carriers_title_label.add_theme_font_size_override("font_size", 16)
	_carriers_title_label.modulate = Color(0.68, 0.92, 0.74, 1.0)
	_carriers_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spell_section.add_child(_carriers_title_label)

	_carriers_vbox = VBoxContainer.new()
	_carriers_vbox.add_theme_constant_override("separation", 6)
	_carriers_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_spell_section.add_child(_carriers_vbox)

	# Секция персонажа: эмоции, переключатель режима и ScrollContainer пересказа
	_char_section = VBoxContainer.new()
	_char_section.visible = false
	_char_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_char_section.add_theme_constant_override("separation", 10)
	_char_section.mouse_filter = Control.MOUSE_FILTER_PASS
	info_col.add_child(_char_section)

	_emotions_title_label = Label.new()
	_emotions_title_label.add_theme_font_size_override("font_size", 15)
	_emotions_title_label.modulate = Color(0.84, 0.88, 0.96, 0.95)
	_emotions_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_char_section.add_child(_emotions_title_label)

	_emotions_row = HFlowContainer.new()
	_emotions_row.add_theme_constant_override("h_separation", 8)
	_emotions_row.add_theme_constant_override("v_separation", 6)
	_emotions_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_char_section.add_child(_emotions_row)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	mode_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_char_section.add_child(mode_row)

	_recap_btn = Button.new()
	_recap_btn.custom_minimum_size = Vector2(200, 40)
	_recap_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_recap_btn.pressed.connect(func() -> void:
		_char_mode_chronology = false
		_rebuild_character_lore_view()
	)
	mode_row.add_child(_recap_btn)

	_chronology_btn = Button.new()
	_chronology_btn.custom_minimum_size = Vector2(220, 40)
	_chronology_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_chronology_btn.pressed.connect(func() -> void:
		_char_mode_chronology = true
		_rebuild_character_lore_view()
	)
	mode_row.add_child(_chronology_btn)

	_lore_scroll = ScrollContainer.new()
	_lore_scroll.custom_minimum_size = Vector2(0, 220)
	_lore_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lore_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_char_section.add_child(_lore_scroll)

	_lore_vbox = VBoxContainer.new()
	_lore_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lore_vbox.add_theme_constant_override("separation", 8)
	_lore_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lore_scroll.add_child(_lore_vbox)

	_lore_hidden_label = Label.new()
	_lore_hidden_label.visible = false
	_lore_hidden_label.add_theme_font_size_override("font_size", 14)
	_lore_hidden_label.modulate = Color(0.76, 0.78, 0.86, 0.86)
	_lore_hidden_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_char_section.add_child(_lore_hidden_label)

	# Нижняя полоса навигации модального окна
	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 12)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(bottom_bar)

	_back_nav_btn = Button.new()
	_back_nav_btn.custom_minimum_size = Vector2(140, 42)
	_back_nav_btn.visible = false
	_back_nav_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_back_nav_btn.pressed.connect(_on_back_nav_pressed)
	bottom_bar.add_child(_back_nav_btn)

	_index_label = Label.new()
	_index_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_index_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_index_label.add_theme_font_size_override("font_size", 15)
	_index_label.modulate = Color(0.82, 0.86, 0.92, 0.90)
	_index_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(_index_label)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(140, 42)
	_close_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_btn.pressed.connect(close)
	bottom_bar.add_child(_close_btn)

	_next_btn = Button.new()
	_next_btn.text = "→"
	_next_btn.custom_minimum_size = Vector2(56, 120)
	_next_btn.add_theme_font_size_override("font_size", 26)
	_next_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_next_btn.pressed.connect(_on_next_pressed)
	frame_row.add_child(_next_btn)


func is_open() -> bool:
	return visible


func close() -> void:
	back_stack.clear()
	_current_kind = KIND_NONE
	_current_creature = null
	_current_spell = null
	_current_character = null
	visible = false
	closed.emit()


func refresh_deck_state() -> void:
	if not _built or _current_kind != KIND_CREATURE or _current_creature == null:
		return
	var copies: int = SaveManager.get_deck_copies(_current_creature.id)
	var deck_size: int = SaveManager.get_active_deck_size()
	var deck_full: bool = deck_size >= SaveManager.MAX_DECK_SIZE
	_deck_count_label.text = "×%d" % copies
	_deck_count_label.modulate = Color(0.55, 0.95, 0.65, 1.0) if copies > 0 else Color(0.75, 0.78, 0.84, 0.80)
	_deck_minus_btn.disabled = copies <= 0
	_deck_plus_btn.disabled = copies >= SaveManager.MAX_COPIES_PER_CREATURE or deck_full
	_deck_total_label.text = tr("UI_COL_DECK_PROGRESS") % [deck_size, SaveManager.MAX_DECK_SIZE, SaveManager.MIN_DECK_SIZE]


func show_creature(def: CardDefinition, filtered_list: Array, index: int, preserve_stack: bool = false) -> void:
	if not _built:
		_build_ui()
	if def == null:
		return
	if not preserve_stack:
		back_stack.clear()

	_current_kind = KIND_CREATURE
	_current_creature = def
	_current_spell = null
	_current_character = null
	_filtered_list = filtered_list.duplicate()
	if _filtered_list.is_empty():
		_filtered_list.append(def)
	_current_index = clampi(index, 0, _filtered_list.size() - 1)

	_apply_preview_style(SchoolMeta.get_color(def.school))
	_preview_mana_label.visible = true
	_preview_mana_label.text = tr("UI_COL_TILE_MANA") % def.mana_cost
	_preview_name_label.text = tr(def.name_key)
	_preview_school_label.text = tr(SchoolMeta.get_name_key(def.school))
	_preview_stats_label.text = tr("UI_COL_TILE_STATS") % [def.attack, def.health]
	_set_preview_texture(CardWidget._resolve_card_texture(def), SchoolMeta.get_color(def.school).darkened(0.32), Color.WHITE)

	var tags: Array[String] = TraitRegistry.collect_def_tags(def)
	var full_descs: Array[String] = TraitRegistry.format_full_descriptions(tags)
	var tags_str: String = tr("UI_CARD_NO_TRAITS") if full_descs.is_empty() else "\n• ".join(full_descs)

	var creature_text: String = tr("UI_INSPECT_CREATURE") % [
		tr(def.name_key),
		def.mana_cost,
		tr(SchoolMeta.get_name_key(def.school)),
		def.attack,
		def.health,
		tags_str
	]
	var sp: SpellDefinition = GameData.get_spell(def.default_spell_id)
	var spell_block: String = _format_spell_block(sp, tags) if sp != null else tr("UI_INSPECT_NO_SPELL")
	_info_label.text = creature_text + spell_block

	_deck_row.visible = true
	_open_spell_btn.visible = sp != null
	_open_spell_btn.text = tr("UI_COL_OPEN_SPELL")
	_spell_section.visible = false
	_char_section.visible = false

	refresh_deck_state()
	_update_navigation_chrome()
	visible = true


func show_spell(sp: SpellDefinition, filtered_list: Array, index: int, preserve_stack: bool = false) -> void:
	if not _built:
		_build_ui()
	if sp == null:
		return
	if not preserve_stack:
		back_stack.clear()

	_current_kind = KIND_SPELL
	_current_creature = null
	_current_spell = sp
	_current_character = null
	_filtered_list = filtered_list.duplicate()
	if _filtered_list.is_empty():
		_filtered_list.append(sp)
	_current_index = clampi(index, 0, _filtered_list.size() - 1)

	var school_col: Color = SchoolMeta.get_color(sp.school)
	_apply_preview_style(school_col)
	_preview_mana_label.visible = true
	_preview_mana_label.text = tr("UI_COL_TILE_MANA") % sp.mana_cost
	_preview_name_label.text = tr(sp.name_key)
	_preview_school_label.text = tr(SchoolMeta.get_name_key(sp.school))
	_preview_stats_label.text = tr("UI_COL_TILE_COOLDOWN") % sp.cooldown_turns
	_set_preview_texture(null, school_col.darkened(0.28), Color.WHITE)

	var cd_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", sp.cooldown_turns) % sp.cooldown_turns
	var header_text: String = tr("UI_COL_SPELL_INFO_HEADER") % [
		tr(sp.name_key),
		tr(SchoolMeta.get_name_key(sp.school)),
		tr(CollectionSpellTile.get_effect_type_key(sp.effect_type)),
		sp.mana_cost,
		cd_str
	]
	if sp.desc_key != "":
		var desc_text: String = tr(sp.desc_key)
		if desc_text != sp.desc_key:
			header_text += "\n\n" + desc_text
	_info_label.text = header_text

	_deck_row.visible = false
	_open_spell_btn.visible = false
	_spell_section.visible = true
	_char_section.visible = false

	_rebuild_spell_escalation_table(sp)
	_rebuild_spell_carriers(sp)
	_update_navigation_chrome()
	visible = true


func show_character(char_def: CharacterDefinition, filtered_list: Array, index: int, preserve_stack: bool = false) -> void:
	if not _built:
		_build_ui()
	if char_def == null:
		return
	if not preserve_stack:
		back_stack.clear()

	var switched_char: bool = _current_character == null or _current_character.id != char_def.id
	_current_kind = KIND_CHARACTER
	_current_creature = null
	_current_spell = null
	_current_character = char_def
	_filtered_list = filtered_list.duplicate()
	if _filtered_list.is_empty():
		_filtered_list.append(char_def)
	_current_index = clampi(index, 0, _filtered_list.size() - 1)

	if switched_char:
		_selected_emotion_key = ""

	var stats: Dictionary = CollectionCharacterTile.get_character_lore_stats(char_def)
	var is_open: bool = bool(stats.get("is_open", false))
	var status_text: String = tr("UI_COL_CHAR_STATUS_OPEN") if is_open else tr("UI_COL_CHAR_STATUS_LOCKED")
	var role_text: String = CollectionCharacterTile.get_role_label(char_def.role)
	var title_text: String = tr(char_def.title_key) if char_def.title_key != "" else ""

	_apply_preview_style(Color(0.32, 0.38, 0.50, 1.0) if is_open else Color(0.24, 0.26, 0.32, 1.0))
	_preview_mana_label.visible = false
	_preview_name_label.text = tr(char_def.name_key)
	_preview_school_label.text = title_text
	_preview_stats_label.text = status_text

	_info_label.text = tr("UI_COL_CHAR_INFO_HEADER") % [
		tr(char_def.name_key),
		title_text,
		role_text,
		status_text
	]

	_deck_row.visible = false
	_open_spell_btn.visible = false
	_spell_section.visible = false
	_char_section.visible = true

	_current_emotions = _collect_unlocked_emotions(char_def, stats)
	_rebuild_emotions_selector(is_open)
	_rebuild_character_lore_view()
	_update_navigation_chrome()
	visible = true

	character_opened.emit(char_def.id)


func _format_spell_block(sp: SpellDefinition, tags: Array[String]) -> String:
	var sp_school: String = tr(SchoolMeta.get_name_key(sp.school))
	var cd_str: String = tr_n("PLURAL_TURNS", "PLURAL_TURNS", sp.cooldown_turns) % sp.cooldown_turns
	var p0: int = sp.compute_power(0)
	var p1: int = sp.compute_power(1)
	var p2: int = sp.compute_power(2)
	var p3: int = sp.compute_power(3)
	var has_quick: bool = TraitRegistry.has_family(tags, "spell_rush") or TraitRegistry.has_family(tags, "rush_spell") or TraitRegistry.has_family(tags, "quickcast")
	if has_quick:
		return (tr("UI_INSPECT_SPELL") % [tr(sp.name_key), sp.mana_cost, cd_str, sp_school, p0, p1, p2, p3]).strip_edges()
	return (tr("UI_INSPECT_SPELL_DELAYED") % [tr(sp.name_key), sp.mana_cost, cd_str, sp_school, p0, p1, p2]).strip_edges()

func _rebuild_spell_escalation_table(sp: SpellDefinition) -> void:
	_escalation_title_label.text = tr("UI_COL_ESCALATION_TITLE")
	for child in _escalation_grid.get_children():
		child.queue_free()

	var turn_labels: Array[String] = ["0", "1", "2", "3+"]
	for lbl_txt in turn_labels:
		var h_cell := _make_table_cell(tr("UI_COL_ESCALATION_TURN") % lbl_txt, true)
		_escalation_grid.add_child(h_cell)

	for turn_val in range(4):
		var pwr: int = sp.compute_power(turn_val)
		var v_cell := _make_table_cell(str(pwr), false)
		_escalation_grid.add_child(v_cell)


func _make_table_cell(text_val: String, is_header: bool) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.20, 0.24, 0.32, 1.0) if is_header else Color(0.14, 0.17, 0.23, 1.0)
	st.border_color = Color(0.38, 0.44, 0.56, 1.0)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	cell.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = text_val
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14 if is_header else 18)
	lbl.modulate = Color(0.84, 0.88, 0.96, 0.92) if is_header else Color(0.98, 0.88, 0.48, 1.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(lbl)
	return cell


func _rebuild_spell_carriers(sp: SpellDefinition) -> void:
	_carriers_title_label.text = tr("UI_COL_CARRIERS_TITLE")
	for child in _carriers_vbox.get_children():
		child.queue_free()

	var carriers: Array[CardDefinition] = GameData.get_creatures_by_spell(sp.id)
	if carriers.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = tr("UI_COL_NO_CARRIERS")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.modulate = Color(0.76, 0.78, 0.84, 0.85)
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_carriers_vbox.add_child(empty_lbl)
		return

	for i in range(carriers.size()):
		var c_def: CardDefinition = carriers[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.text = tr("UI_COL_CARRIER_ENTRY") % [
			tr(c_def.name_key),
			c_def.mana_cost,
			tr(SchoolMeta.get_name_key(c_def.school)),
			c_def.attack,
			c_def.health
		]

		var s_col: Color = SchoolMeta.get_color(c_def.school)
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = s_col.darkened(0.68)
		btn_style.border_color = s_col.lightened(0.22)
		btn_style.border_width_left = 4
		btn_style.corner_radius_top_left = 4
		btn_style.corner_radius_bottom_left = 4
		btn_style.content_margin_left = 10.0
		btn.add_theme_stylebox_override("normal", btn_style)

		var target_def: CardDefinition = c_def
		var target_idx: int = i
		var carrier_list: Array = carriers.duplicate()
		btn.pressed.connect(func() -> void:
			_push_current_to_back_stack()
			show_creature(target_def, carrier_list, target_idx, true)
		)
		_carriers_vbox.add_child(btn)


func _collect_unlocked_emotions(char_def: CharacterDefinition, stats: Dictionary) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var is_open: bool = bool(stats.get("is_open", false))
	var is_defeated: bool = bool(stats.get("is_defeated", false))

	if char_def.boss_id != "" and GameData.bosses.has(char_def.boss_id):
		var boss_def: BossDefinition = GameData.bosses[char_def.boss_id] as BossDefinition
		if boss_def != null and boss_def.scene_config_path != "" and ResourceLoader.exists(boss_def.scene_config_path):
			var scene_cfg: BossSceneConfig = load(boss_def.scene_config_path) as BossSceneConfig
			if scene_cfg != null and not scene_cfg.emotion_textures.is_empty():
				var ordered_keys: Array[String] = []
				for k in EMOTION_ORDER:
					if scene_cfg.emotion_textures.has(k):
						ordered_keys.append(k)
				for raw_k in scene_cfg.emotion_textures.keys():
					var k_str: String = str(raw_k)
					if not ordered_keys.has(k_str):
						ordered_keys.append(k_str)

				for em_key in ordered_keys:
					var unlocked: bool = false
					if em_key == "CALM":
						unlocked = true
					elif em_key == "SMUG" or em_key == "AGGRESSIVE":
						unlocked = is_open
					else:
						unlocked = is_defeated
					if not unlocked:
						continue
					var tex: Texture2D = scene_cfg.emotion_textures[em_key] as Texture2D
					if tex != null:
						entries.append({
							"key": em_key,
							"label": _get_emotion_label(em_key),
							"texture": tex
						})

	if entries.is_empty() and char_def.portrait_path != "" and ResourceLoader.exists(char_def.portrait_path):
		var base_tex: Texture2D = load(char_def.portrait_path) as Texture2D
		if base_tex != null:
			entries.append({
				"key": "DEFAULT",
				"label": tr("UI_COL_EMOTION_DEFAULT"),
				"texture": base_tex
			})
	return entries


func _get_emotion_label(em_key: String) -> String:
	match em_key:
		"CALM": return tr("UI_COL_EMOTION_CALM")
		"SMUG": return tr("UI_COL_EMOTION_SMUG")
		"AGGRESSIVE": return tr("UI_COL_EMOTION_AGGRESSIVE")
		"NERVOUS": return tr("UI_COL_EMOTION_NERVOUS")
		"PANIC": return tr("UI_COL_EMOTION_PANIC")
		_: return em_key.capitalize()


func _rebuild_emotions_selector(is_open: bool) -> void:
	_emotions_title_label.text = tr("UI_COL_EMOTIONS_TITLE")
	for child in _emotions_row.get_children():
		child.queue_free()

	if _current_emotions.is_empty():
		_emotions_title_label.visible = false
		_emotions_row.visible = false
		_set_preview_texture(null, Color(0.22, 0.24, 0.30, 1.0), Color.WHITE)
		return

	_emotions_title_label.visible = true
	_emotions_row.visible = true

	var selected_found: bool = false
	for item in _current_emotions:
		if str(item["key"]) == _selected_emotion_key:
			selected_found = true
			break
	if not selected_found:
		_selected_emotion_key = str(_current_emotions[0]["key"])

	var tint: Color = Color(1.0, 1.0, 1.0, 1.0) if is_open else Color(0.62, 0.66, 0.74, 0.88)
	for item in _current_emotions:
		var em_key: String = str(item["key"])
		var em_label: String = str(item["label"])
		var em_tex: Texture2D = item["texture"] as Texture2D

		var btn := Button.new()
		btn.text = em_label
		btn.custom_minimum_size = Vector2(0, 34)
		btn.disabled = em_key == _selected_emotion_key
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_key: String = em_key
		btn.pressed.connect(func() -> void:
			_selected_emotion_key = target_key
			_rebuild_emotions_selector(is_open)
		)
		_emotions_row.add_child(btn)

		if em_key == _selected_emotion_key:
			_set_preview_texture(em_tex, Color(0.22, 0.24, 0.30, 1.0), tint)


func _rebuild_character_lore_view() -> void:
	_recap_btn.text = tr("UI_COL_RECAP_CURRENT")
	_chronology_btn.text = tr("UI_COL_RECAP_CHRONOLOGY")
	_recap_btn.disabled = not _char_mode_chronology
	_chronology_btn.disabled = _char_mode_chronology

	for child in _lore_vbox.get_children():
		child.queue_free()

	if _current_character == null:
		_lore_hidden_label.visible = false
		return

	var entries_to_show: Array[LoreEntry] = []
	var hidden_count: int = 0

	if _char_mode_chronology:
		var chrono: Dictionary = LoreEvaluator.build_chronology(
			_current_character,
			SaveManager.story_flags,
			SaveManager.story_choices,
			SaveManager.defeated_bosses,
			SaveManager.unlocked_lore_ids
		)
		for raw_entry in chrono.get("entries", []) as Array:
			var le: LoreEntry = raw_entry as LoreEntry
			if le != null:
				entries_to_show.append(le)
		hidden_count = int(chrono.get("hidden_count", 0))
		_lore_hidden_label.text = tr("UI_COL_CHARS_HIDDEN") % hidden_count
		_lore_hidden_label.visible = true
	else:
		entries_to_show = LoreEvaluator.build_character_recap(
			_current_character,
			SaveManager.story_flags,
			SaveManager.story_choices,
			SaveManager.defeated_bosses,
			SaveManager.unlocked_lore_ids
		)
		_lore_hidden_label.visible = false

	if entries_to_show.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = tr("UI_COL_LORE_EMPTY")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 15)
		empty_lbl.modulate = Color(0.76, 0.78, 0.86, 0.85)
		empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lore_vbox.add_child(empty_lbl)
		return

	for entry in entries_to_show:
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.15, 0.18, 0.24, 1.0)
		st.border_color = Color(0.34, 0.40, 0.52, 1.0)
		st.border_width_left = 3
		st.corner_radius_top_right = 4
		st.corner_radius_bottom_right = 4
		st.content_margin_left = 12
		st.content_margin_right = 12
		st.content_margin_top = 8
		st.content_margin_bottom = 8
		panel.add_theme_stylebox_override("panel", st)

		var lbl := Label.new()
		lbl.text = tr(entry.text_key)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)
		_lore_vbox.add_child(panel)


func _on_open_spell_pressed() -> void:
	if _current_creature == null:
		return
	var spell_id: String = _current_creature.default_spell_id
	var sp: SpellDefinition = GameData.get_spell(spell_id)
	if sp == null:
		return

	_push_current_to_back_stack()
	if not open_spell_requested.get_connections().is_empty():
		open_spell_requested.emit(spell_id)
		return

	var all_spells: Array[SpellDefinition] = []
	for raw_sid in GameData.spells.keys():
		var item_sp: SpellDefinition = GameData.get_spell(str(raw_sid))
		if item_sp != null:
			all_spells.append(item_sp)
	all_spells.sort_custom(func(a: SpellDefinition, b: SpellDefinition) -> bool:
		if a.mana_cost != b.mana_cost:
			return a.mana_cost < b.mana_cost
		return a.id < b.id
	)
	var idx: int = 0
	for i in range(all_spells.size()):
		if all_spells[i].id == spell_id:
			idx = i
			break
	show_spell(sp, all_spells, idx, true)


func _push_current_to_back_stack() -> void:
	if _current_kind == KIND_NONE:
		return
	var item_obj: Variant = null
	match _current_kind:
		KIND_CREATURE: item_obj = _current_creature
		KIND_SPELL: item_obj = _current_spell
		KIND_CHARACTER: item_obj = _current_character
	if item_obj == null:
		return
	back_stack.append({
		"kind": _current_kind,
		"item": item_obj,
		"list": _filtered_list.duplicate(),
		"index": _current_index,
		"char_mode_chronology": _char_mode_chronology
	})


func _on_back_nav_pressed() -> void:
	if back_stack.is_empty():
		return
	var snap: Dictionary = back_stack.pop_back() as Dictionary
	var kind: String = str(snap.get("kind", KIND_NONE))
	var list_arr: Array = snap.get("list", []) as Array
	var idx: int = int(snap.get("index", 0))
	match kind:
		KIND_CREATURE:
			var def: CardDefinition = snap.get("item", null) as CardDefinition
			if def != null:
				show_creature(def, list_arr, idx, true)
		KIND_SPELL:
			var sp: SpellDefinition = snap.get("item", null) as SpellDefinition
			if sp != null:
				show_spell(sp, list_arr, idx, true)
		KIND_CHARACTER:
			var ch: CharacterDefinition = snap.get("item", null) as CharacterDefinition
			if ch != null:
				_char_mode_chronology = bool(snap.get("char_mode_chronology", false))
				show_character(ch, list_arr, idx, true)


func _on_prev_pressed() -> void:
	_step_list(-1)


func _on_next_pressed() -> void:
	_step_list(1)


func _step_list(delta: int) -> void:
	if _filtered_list.size() <= 1:
		return
	var next_idx: int = (_current_index + delta + _filtered_list.size()) % _filtered_list.size()
	var item: Variant = _filtered_list[next_idx]
	match _current_kind:
		KIND_CREATURE:
			var def: CardDefinition = item as CardDefinition
			if def != null:
				show_creature(def, _filtered_list, next_idx, true)
		KIND_SPELL:
			var sp: SpellDefinition = item as SpellDefinition
			if sp != null:
				show_spell(sp, _filtered_list, next_idx, true)
		KIND_CHARACTER:
			var ch: CharacterDefinition = item as CharacterDefinition
			if ch != null:
				show_character(ch, _filtered_list, next_idx, true)


func _apply_preview_style(accent_col: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = accent_col.darkened(0.68)
	style.border_color = accent_col.lightened(0.24)
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	_preview_panel.add_theme_stylebox_override("panel", style)


func _set_preview_texture(tex: Texture2D, fallback_col: Color, tex_tint: Color) -> void:
	if tex != null:
		_preview_art_rect.texture = tex
		_preview_art_rect.modulate = tex_tint
		_preview_art_rect.visible = true
		_preview_art_placeholder.visible = false
	else:
		_preview_art_rect.visible = false
		_preview_art_placeholder.color = fallback_col
		_preview_art_placeholder.visible = true


func _update_navigation_chrome() -> void:
	var can_step: bool = _filtered_list.size() > 1
	_prev_btn.disabled = not can_step
	_next_btn.disabled = not can_step
	_index_label.text = "%d / %d" % [_current_index + 1, maxi(1, _filtered_list.size())]
	_back_nav_btn.visible = not back_stack.is_empty()
	_back_nav_btn.text = tr("UI_COL_BACK_INSPECT")
	_close_btn.text = tr("UI_INSPECT_CLOSE")


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close()
