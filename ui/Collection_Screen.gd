class_name CollectionScreen
extends Control

enum Tab {
	CARDS,
	SPELLS,
	CHARACTERS
}

const PAGE_SIZE: int = CollectionFilter.DEFAULT_PAGE_SIZE
const SEARCH_DEBOUNCE_SEC: float = 0.15

const SCHOOL_FILTER_ORDER: Array[int] = [
	CollectionFilter.ALL_FILTER,
	CardDefinition.School.NONE,
	CardDefinition.School.DESTRUCTION,
	CardDefinition.School.WRATH,
	CardDefinition.School.LUST,
	CardDefinition.School.GREED,
	CardDefinition.School.GLUTTONY
]

const MANA_FILTER_ORDER: Array[int] = [
	CollectionFilter.ALL_FILTER,
	0, 1, 2, 3, 4, 5, 6,
	CollectionFilter.MANA_MAX_BUCKET
]

const EFFECT_FILTER_ORDER: Array[int] = [
	CollectionFilter.ALL_FILTER,
	SpellDefinition.EffectType.DAMAGE,
	SpellDefinition.EffectType.HEAL_LIFESTEAL,
	SpellDefinition.EffectType.DRAW_CARDS,
	SpellDefinition.EffectType.STUN_CONTROL,
	SpellDefinition.EffectType.BUFF_STATS
]

const CHARACTER_MODES: Array[Dictionary] = [
	{"id": "all", "label_key": "UI_COL_CHAR_MODE_ALL"},
	{"id": "met", "label_key": "UI_COL_CHAR_MODE_MET"},
	{"id": "bosses", "label_key": "UI_COL_CHAR_MODE_BOSSES"}
]

var current_tab: Tab = Tab.CARDS
var selected_school: int = CollectionFilter.ALL_FILTER
var selected_effect_type: int = CollectionFilter.ALL_FILTER
var selected_mana_bucket: int = CollectionFilter.ALL_FILTER
var character_mode: String = "all"
var search_query: String = ""
var current_page: int = 1

var _filtered_creatures: Array[CardDefinition] = []
var _filtered_spells: Array[SpellDefinition] = []
var _filtered_characters: Array[CharacterDefinition] = []
var _active_start_offset: int = 0

var tab_cards_btn: Button
var tab_spells_btn: Button
var tab_chars_btn: Button
var school_bar: HBoxContainer
var grid_container: GridContainer
var empty_label: Label
var prev_page_btn: Button
var next_page_btn: Button
var page_label: Label
var right_panel_vbox: VBoxContainer
var mana_bar: HBoxContainer
var mana_title_label: Label
var search_edit: LineEdit
var back_btn: Button
var search_timer: Timer

var inspect_overlay: CollectionInspectOverlay = null
var deck_warning_panel: PanelContainer = null
var deck_warning_label: Label = null

var _school_filter_btns: Array[Button] = []
var _mana_filter_btns: Array[Button] = []

var _card_tile_pool: Array[CollectionCardTile] = []
var _spell_tile_pool: Array[CollectionSpellTile] = []
var _char_tile_pool: Array[CollectionCharacterTile] = []
var _grid_pad_pool: Array[Control] = []

var _right_cards_root: VBoxContainer
var _deck_title_lbl: Label
var _deck_progress_lbl: Label
var _deck_list_vbox: VBoxContainer
var _deck_empty_lbl: Label
var _deck_row_pool: Array[Button] = []
var _deck_row_styles: Array[StyleBoxFlat] = []
var _deck_row_cids: Array[String] = []
var _altar_title_lbl: Label
var _altar_list_vbox: VBoxContainer
var _altar_btn_pool: Array[Button] = []
var _altar_btn_eids: Array[String] = []

var _right_spells_root: VBoxContainer
var _spells_panel_title_lbl: Label
var _spells_count_lbl: Label
var _effect_filter_btns: Array[Button] = []
var _spells_school_title_lbl: Label
var _spells_school_btns: Array[Button] = []

var _right_chars_root: VBoxContainer
var _chars_panel_title_lbl: Label
var _char_mode_btns: Array[Button] = []
var _chars_lore_summary_lbl: Label


func _ready() -> void:
	GameData.ensure_loaded()
	TranslationServer.set_locale(SaveManager.locale)
	_build_ui()
	_init_inspect_overlay()
	refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_ESCAPE:
			if inspect_overlay != null and inspect_overlay.is_open():
				inspect_overlay.close()
			else:
				_on_back_pressed()
			get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.15, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(root_vbox)

	# 1. Верхняя зона: вкладки и фильтры школ
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	tab_cards_btn = Button.new()
	tab_cards_btn.custom_minimum_size = Vector2(180, 42)
	tab_cards_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	tab_cards_btn.pressed.connect(func() -> void: _switch_tab(Tab.CARDS))
	top_bar.add_child(tab_cards_btn)

	tab_spells_btn = Button.new()
	tab_spells_btn.custom_minimum_size = Vector2(200, 42)
	tab_spells_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	tab_spells_btn.pressed.connect(func() -> void: _switch_tab(Tab.SPELLS))
	top_bar.add_child(tab_spells_btn)

	tab_chars_btn = Button.new()
	tab_chars_btn.custom_minimum_size = Vector2(220, 42)
	tab_chars_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	tab_chars_btn.pressed.connect(func() -> void: _switch_tab(Tab.CHARACTERS))
	top_bar.add_child(tab_chars_btn)

	school_bar = HBoxContainer.new()
	school_bar.add_theme_constant_override("separation", 6)
	school_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(school_bar)
	_build_school_bar_pool()

	# 2. Центральная область: сетка 4x2 + пагинация слева, контекстная панель справа
	var center_hbox := HBoxContainer.new()
	center_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_hbox.add_theme_constant_override("separation", 14)
	center_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(center_hbox)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	left_col.mouse_filter = Control.MOUSE_FILTER_PASS
	center_hbox.add_child(left_col)

	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	left_col.add_child(grid_panel)

	var grid_margin := MarginContainer.new()
	grid_margin.add_theme_constant_override("margin_left", 10)
	grid_margin.add_theme_constant_override("margin_right", 10)
	grid_margin.add_theme_constant_override("margin_top", 10)
	grid_margin.add_theme_constant_override("margin_bottom", 10)
	grid_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	grid_panel.add_child(grid_margin)

	grid_container = GridContainer.new()
	grid_container.columns = 4
	grid_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_container.add_theme_constant_override("h_separation", 10)
	grid_container.add_theme_constant_override("v_separation", 10)
	grid_container.mouse_filter = Control.MOUSE_FILTER_PASS
	grid_margin.add_child(grid_container)
	_build_tile_pools()

	empty_label = _make_label("", 18, true)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	empty_label.visible = false
	grid_margin.add_child(empty_label)

	var pager_row := HBoxContainer.new()
	pager_row.add_theme_constant_override("separation", 14)
	pager_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pager_row.mouse_filter = Control.MOUSE_FILTER_PASS
	left_col.add_child(pager_row)

	prev_page_btn = Button.new()
	prev_page_btn.custom_minimum_size = Vector2(150, 40)
	prev_page_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	prev_page_btn.pressed.connect(func() -> void:
		current_page = maxi(1, current_page - 1)
		refresh_ui()
	)
	pager_row.add_child(prev_page_btn)

	page_label = _make_label("", 16, false)
	page_label.custom_minimum_size = Vector2(180, 0)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pager_row.add_child(page_label)

	next_page_btn = Button.new()
	next_page_btn.custom_minimum_size = Vector2(150, 40)
	next_page_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	next_page_btn.pressed.connect(func() -> void:
		current_page += 1
		refresh_ui()
	)
	pager_row.add_child(next_page_btn)

	# 3. Правая контекстная панель
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(340, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	center_hbox.add_child(right_panel)

	var right_margin := MarginContainer.new()
	right_margin.add_theme_constant_override("margin_left", 12)
	right_margin.add_theme_constant_override("margin_right", 12)
	right_margin.add_theme_constant_override("margin_top", 12)
	right_margin.add_theme_constant_override("margin_bottom", 12)
	right_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	right_panel.add_child(right_margin)

	right_panel_vbox = VBoxContainer.new()
	right_panel_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel_vbox.add_theme_constant_override("separation", 8)
	right_panel_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	right_margin.add_child(right_panel_vbox)
	_build_right_panel_pools()

	# 4. Нижняя зона: корзины маны, поиск (debounce 0.15с), «Назад»
	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 12)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(bottom_bar)

	mana_bar = HBoxContainer.new()
	mana_bar.add_theme_constant_override("separation", 6)
	mana_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	bottom_bar.add_child(mana_bar)

	mana_title_label = _make_label("", 15, false)
	mana_bar.add_child(mana_title_label)
	_build_mana_bar_pool()

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(spacer)

	search_edit = LineEdit.new()
	search_edit.custom_minimum_size = Vector2(320, 40)
	search_edit.clear_button_enabled = true
	search_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	search_edit.text_changed.connect(_on_search_text_changed)
	bottom_bar.add_child(search_edit)

	back_btn = Button.new()
	back_btn.custom_minimum_size = Vector2(150, 42)
	back_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	back_btn.pressed.connect(_on_back_pressed)
	bottom_bar.add_child(back_btn)

	search_timer = Timer.new()
	search_timer.one_shot = true
	search_timer.wait_time = SEARCH_DEBOUNCE_SEC
	search_timer.timeout.connect(func() -> void:
		search_query = search_edit.text
		current_page = 1
		refresh_ui()
	)
	add_child(search_timer)


func _build_school_bar_pool() -> void:
	_school_filter_btns.clear()
	for s_val in SCHOOL_FILTER_ORDER:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 34)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_school: int = s_val
		btn.pressed.connect(func() -> void:
			selected_school = target_school
			current_page = 1
			refresh_ui()
		)
		school_bar.add_child(btn)
		_school_filter_btns.append(btn)


func _build_mana_bar_pool() -> void:
	_mana_filter_btns.clear()
	for b_val in MANA_FILTER_ORDER:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(44 if b_val != CollectionFilter.ALL_FILTER else 60, 38)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_bucket: int = b_val
		btn.pressed.connect(func() -> void:
			selected_mana_bucket = target_bucket
			current_page = 1
			refresh_ui()
		)
		mana_bar.add_child(btn)
		_mana_filter_btns.append(btn)


func _build_tile_pools() -> void:
	_card_tile_pool.clear()
	_spell_tile_pool.clear()
	_char_tile_pool.clear()
	_grid_pad_pool.clear()

	for i in range(PAGE_SIZE):
		var slot_idx: int = i
		var card_tile := CollectionCardTile.new()
		card_tile.visible = false
		card_tile.deck_change_requested.connect(_on_change_deck_copies)
		card_tile.inspect_requested.connect(func(clicked_def: CardDefinition) -> void:
			_on_card_tile_inspect(slot_idx, clicked_def)
		)
		grid_container.add_child(card_tile)
		_card_tile_pool.append(card_tile)

	for i in range(PAGE_SIZE):
		var slot_idx: int = i
		var spell_tile := CollectionSpellTile.new()
		spell_tile.visible = false
		spell_tile.inspect_requested.connect(func(clicked_sp: SpellDefinition) -> void:
			_on_spell_tile_inspect(slot_idx, clicked_sp)
		)
		grid_container.add_child(spell_tile)
		_spell_tile_pool.append(spell_tile)

	for i in range(PAGE_SIZE):
		var slot_idx: int = i
		var char_tile := CollectionCharacterTile.new()
		char_tile.visible = false
		char_tile.inspect_requested.connect(func(clicked_ch: CharacterDefinition) -> void:
			_on_character_tile_inspect(slot_idx, clicked_ch)
		)
		grid_container.add_child(char_tile)
		_char_tile_pool.append(char_tile)

	for _i in range(PAGE_SIZE):
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.visible = false
		grid_container.add_child(pad)
		_grid_pad_pool.append(pad)


func _build_right_panel_pools() -> void:
	# Карты: активная колода и выбор Алтаря
	_right_cards_root = VBoxContainer.new()
	_right_cards_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_cards_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_cards_root.add_theme_constant_override("separation", 8)
	_right_cards_root.mouse_filter = Control.MOUSE_FILTER_PASS
	right_panel_vbox.add_child(_right_cards_root)

	_deck_title_lbl = _make_label("", 18, true)
	_right_cards_root.add_child(_deck_title_lbl)

	_deck_progress_lbl = _make_label("", 15, true)
	_right_cards_root.add_child(_deck_progress_lbl)

	var deck_scroll := ScrollContainer.new()
	deck_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_right_cards_root.add_child(deck_scroll)

	_deck_list_vbox = VBoxContainer.new()
	_deck_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_list_vbox.add_theme_constant_override("separation", 6)
	_deck_list_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	deck_scroll.add_child(_deck_list_vbox)

	_deck_empty_lbl = _make_label("", 15, true)
	_deck_empty_lbl.modulate = Color(0.75, 0.78, 0.84, 0.85)
	_deck_empty_lbl.visible = false
	_deck_list_vbox.add_child(_deck_empty_lbl)

	var cards_sep := HSeparator.new()
	cards_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_cards_root.add_child(cards_sep)

	_altar_title_lbl = _make_label("", 16, true)
	_right_cards_root.add_child(_altar_title_lbl)

	_altar_list_vbox = VBoxContainer.new()
	_altar_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_altar_list_vbox.add_theme_constant_override("separation", 6)
	_altar_list_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_right_cards_root.add_child(_altar_list_vbox)

	# Заклинания: фильтр типов и школ
	_right_spells_root = VBoxContainer.new()
	_right_spells_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_spells_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_spells_root.add_theme_constant_override("separation", 8)
	_right_spells_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_right_spells_root.visible = false
	right_panel_vbox.add_child(_right_spells_root)

	_spells_panel_title_lbl = _make_label("", 18, true)
	_right_spells_root.add_child(_spells_panel_title_lbl)

	_spells_count_lbl = _make_label("", 15, true)
	_right_spells_root.add_child(_spells_count_lbl)

	var effect_scroll := ScrollContainer.new()
	effect_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effect_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_right_spells_root.add_child(effect_scroll)

	var spells_vbox := VBoxContainer.new()
	spells_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spells_vbox.add_theme_constant_override("separation", 6)
	spells_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	effect_scroll.add_child(spells_vbox)

	_effect_filter_btns.clear()
	for eff_val in EFFECT_FILTER_ORDER:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 38)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_eff: int = eff_val
		btn.pressed.connect(func() -> void:
			selected_effect_type = target_eff
			current_page = 1
			refresh_ui()
		)
		spells_vbox.add_child(btn)
		_effect_filter_btns.append(btn)

	var spells_sep := HSeparator.new()
	spells_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spells_vbox.add_child(spells_sep)

	_spells_school_title_lbl = _make_label("", 16, true)
	spells_vbox.add_child(_spells_school_title_lbl)

	_spells_school_btns.clear()
	for s_val in SCHOOL_FILTER_ORDER:
		var s_btn := Button.new()
		s_btn.custom_minimum_size = Vector2(0, 34)
		s_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		s_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_school: int = s_val
		s_btn.pressed.connect(func() -> void:
			selected_school = target_school
			current_page = 1
			refresh_ui()
		)
		spells_vbox.add_child(s_btn)
		_spells_school_btns.append(s_btn)

	# Персонажи: режимы фильтрации и сводка лора
	_right_chars_root = VBoxContainer.new()
	_right_chars_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_chars_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_chars_root.add_theme_constant_override("separation", 8)
	_right_chars_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_right_chars_root.visible = false
	right_panel_vbox.add_child(_right_chars_root)

	_chars_panel_title_lbl = _make_label("", 18, true)
	_right_chars_root.add_child(_chars_panel_title_lbl)

	_char_mode_btns.clear()
	for mode_item in CHARACTER_MODES:
		var mode_id: String = str(mode_item["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.pressed.connect(func() -> void:
			character_mode = mode_id
			current_page = 1
			refresh_ui()
		)
		_right_chars_root.add_child(btn)
		_char_mode_btns.append(btn)

	var chars_sep := HSeparator.new()
	chars_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_chars_root.add_child(chars_sep)

	_chars_lore_summary_lbl = _make_label("", 15, true)
	_right_chars_root.add_child(_chars_lore_summary_lbl)


func _init_inspect_overlay() -> void:
	if inspect_overlay != null:
		return

	deck_warning_panel = PanelContainer.new()
	deck_warning_panel.visible = false
	deck_warning_panel.z_index = 90
	deck_warning_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck_warning_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	deck_warning_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	deck_warning_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	deck_warning_panel.offset_bottom = -84.0

	var warn_style := StyleBoxFlat.new()
	warn_style.bg_color = Color(0.45, 0.12, 0.12, 0.96)
	warn_style.border_color = Color(1.0, 0.45, 0.35, 1.0)
	warn_style.set_border_width_all(2)
	warn_style.set_corner_radius_all(6)
	deck_warning_panel.add_theme_stylebox_override("panel", warn_style)

	var warn_margin := MarginContainer.new()
	warn_margin.add_theme_constant_override("margin_left", 18)
	warn_margin.add_theme_constant_override("margin_right", 18)
	warn_margin.add_theme_constant_override("margin_top", 10)
	warn_margin.add_theme_constant_override("margin_bottom", 10)
	warn_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck_warning_panel.add_child(warn_margin)

	deck_warning_label = _make_label("", 16, false)
	deck_warning_label.modulate = Color(1.0, 0.92, 0.90, 1.0)
	warn_margin.add_child(deck_warning_label)
	add_child(deck_warning_panel)

	inspect_overlay = CollectionInspectOverlay.new()
	inspect_overlay.deck_change_requested.connect(_on_change_deck_copies)
	inspect_overlay.character_opened.connect(_on_character_opened)
	add_child(inspect_overlay)


func refresh_ui() -> void:
	GameData.ensure_loaded()

	var all_creatures: Array[CardDefinition] = _collect_all_creatures()
	var all_spells: Array[SpellDefinition] = _collect_all_spells()
	var all_chars: Array[CharacterDefinition] = _collect_visible_characters()

	tab_cards_btn.text = tr("UI_COL_TAB_CARDS") % all_creatures.size()
	tab_spells_btn.text = tr("UI_COL_TAB_SPELLS") % all_spells.size()
	var chars_tab_text: String = tr("UI_COL_TAB_CHARACTERS") % all_chars.size()
	if not SaveManager.unread_lore_char_ids.is_empty():
		chars_tab_text += " [%s]" % tr("UI_COL_TILE_UNREAD")
	tab_chars_btn.text = chars_tab_text

	tab_cards_btn.disabled = current_tab == Tab.CARDS
	tab_spells_btn.disabled = current_tab == Tab.SPELLS
	tab_chars_btn.disabled = current_tab == Tab.CHARACTERS

	search_edit.placeholder_text = tr("UI_COL_SEARCH_PLACEHOLDER")
	back_btn.text = tr("UI_COLLECTION_BACK")
	prev_page_btn.text = tr("UI_COL_PREV")
	next_page_btn.text = tr("UI_COL_NEXT")
	empty_label.text = tr("UI_COL_EMPTY")
	mana_title_label.text = tr("UI_COL_MANA_LABEL")

	var show_card_spell_filters: bool = current_tab != Tab.CHARACTERS
	school_bar.visible = show_card_spell_filters
	mana_bar.visible = show_card_spell_filters
	if show_card_spell_filters:
		_update_school_bar()
		_update_mana_bar()

	_filtered_creatures = CollectionFilter.filter_creatures(
		all_creatures,
		selected_school,
		selected_mana_bucket,
		search_query
	)
	_filtered_spells = CollectionFilter.filter_spells(
		all_spells,
		selected_school,
		selected_effect_type,
		selected_mana_bucket,
		search_query
	)
	_filtered_characters = CollectionFilter.filter_characters(
		all_chars,
		character_mode,
		search_query,
		SaveManager.story_flags,
		SaveManager.story_choices,
		SaveManager.defeated_bosses,
		SaveManager.unlocked_lore_ids
	)

	var active_list: Array = []
	match current_tab:
		Tab.CARDS: active_list = _filtered_creatures
		Tab.SPELLS: active_list = _filtered_spells
		Tab.CHARACTERS: active_list = _filtered_characters

	var page_data: Dictionary = CollectionFilter.paginate(active_list, current_page, PAGE_SIZE)
	current_page = int(page_data["page"])
	var total_pages: int = int(page_data["total_pages"])
	var page_items: Array = page_data["items"] as Array

	_update_grid(page_items, (current_page - 1) * PAGE_SIZE)
	page_label.text = tr("UI_COL_PAGE") % [current_page, total_pages]
	prev_page_btn.disabled = current_page <= 1
	next_page_btn.disabled = current_page >= total_pages

	_right_cards_root.visible = current_tab == Tab.CARDS
	_right_spells_root.visible = current_tab == Tab.SPELLS
	_right_chars_root.visible = current_tab == Tab.CHARACTERS
	match current_tab:
		Tab.CARDS:
			_update_right_panel_cards()
		Tab.SPELLS:
			_update_right_panel_spells()
		Tab.CHARACTERS:
			_update_right_panel_characters(all_chars)


func _switch_tab(tab: Tab) -> void:
	if current_tab == tab:
		return
	current_tab = tab
	current_page = 1
	refresh_ui()


func _on_search_text_changed(_new_text: String) -> void:
	if search_timer != null:
		search_timer.start()


func _update_school_bar() -> void:
	for i in range(SCHOOL_FILTER_ORDER.size()):
		var s_val: int = SCHOOL_FILTER_ORDER[i]
		var btn: Button = _school_filter_btns[i]
		btn.text = tr("UI_COL_FILTER_ALL") if s_val == CollectionFilter.ALL_FILTER else tr(SchoolMeta.get_name_key(s_val as CardDefinition.School))
		btn.disabled = selected_school == s_val


func _update_mana_bar() -> void:
	for i in range(MANA_FILTER_ORDER.size()):
		var b_val: int = MANA_FILTER_ORDER[i]
		var btn: Button = _mana_filter_btns[i]
		if b_val == CollectionFilter.ALL_FILTER:
			btn.text = tr("UI_COL_FILTER_ALL")
		elif b_val >= CollectionFilter.MANA_MAX_BUCKET:
			btn.text = tr("UI_COL_MANA_7_PLUS")
		else:
			btn.text = str(b_val)
		btn.disabled = selected_mana_bucket == b_val


func _update_grid(page_items: Array, start_offset: int) -> void:
	_active_start_offset = start_offset

	if page_items.is_empty():
		grid_container.visible = false
		empty_label.visible = true
		for i in range(PAGE_SIZE):
			_card_tile_pool[i].setup(null, 0, false)
			_spell_tile_pool[i].setup(null)
			_char_tile_pool[i].setup(null)
			_grid_pad_pool[i].visible = false
		return

	grid_container.visible = true
	empty_label.visible = false

	var deck_full: bool = SaveManager.get_active_deck_size() >= SaveManager.MAX_DECK_SIZE
	var missing_slots: int = maxi(0, PAGE_SIZE - page_items.size())

	for i in range(PAGE_SIZE):
		if current_tab == Tab.CARDS and i < page_items.size():
			var def: CardDefinition = page_items[i] as CardDefinition
			var copies: int = SaveManager.get_deck_copies(def.id) if def != null else 0
			_card_tile_pool[i].setup(def, copies, deck_full)
		else:
			_card_tile_pool[i].setup(null, 0, false)

		if current_tab == Tab.SPELLS and i < page_items.size():
			_spell_tile_pool[i].setup(page_items[i] as SpellDefinition)
		else:
			_spell_tile_pool[i].setup(null)

		if current_tab == Tab.CHARACTERS and i < page_items.size():
			_char_tile_pool[i].setup(page_items[i] as CharacterDefinition)
		else:
			_char_tile_pool[i].setup(null)

		_grid_pad_pool[i].visible = i < missing_slots


func _on_card_tile_inspect(slot_idx: int, clicked_def: CardDefinition) -> void:
	if inspect_overlay == null or clicked_def == null or current_tab != Tab.CARDS:
		return
	var abs_index: int = _active_start_offset + slot_idx
	inspect_overlay.show_creature(clicked_def, _filtered_creatures.duplicate(), abs_index)


func _on_spell_tile_inspect(slot_idx: int, clicked_sp: SpellDefinition) -> void:
	if inspect_overlay == null or clicked_sp == null or current_tab != Tab.SPELLS:
		return
	var abs_index: int = _active_start_offset + slot_idx
	inspect_overlay.show_spell(clicked_sp, _filtered_spells.duplicate(), abs_index)


func _on_character_tile_inspect(slot_idx: int, clicked_ch: CharacterDefinition) -> void:
	if inspect_overlay == null or clicked_ch == null or current_tab != Tab.CHARACTERS:
		return
	var abs_index: int = _active_start_offset + slot_idx
	inspect_overlay.show_character(clicked_ch, _filtered_characters.duplicate(), abs_index)


func _on_character_opened(char_id: String) -> void:
	if not SaveManager.unread_lore_char_ids.has(char_id):
		return
	SaveManager.mark_lore_read(char_id)
	EventBus.character_lore_updated.emit(char_id)
	refresh_ui()


func _on_change_deck_copies(cid: String, delta: int) -> void:
	if delta == 0:
		return
	GameData.ensure_loaded()
	if not GameData.creatures.has(cid):
		return

	var current_copies: int = SaveManager.get_deck_copies(cid)
	var target_copies: int = clampi(current_copies + delta, 0, SaveManager.MAX_COPIES_PER_CREATURE)
	if target_copies == current_copies:
		return

	var deck_size: int = SaveManager.get_active_deck_size()
	var actual_delta: int = target_copies - current_copies
	if actual_delta > 0 and deck_size + actual_delta > SaveManager.MAX_DECK_SIZE:
		return

	SaveManager.set_deck_copies(cid, target_copies)
	if deck_warning_panel != null and SaveManager.get_active_deck_size() >= SaveManager.MIN_DECK_SIZE:
		deck_warning_panel.visible = false

	refresh_ui()
	if inspect_overlay != null and inspect_overlay.is_open():
		inspect_overlay.refresh_deck_state()


func _ensure_deck_row_pool_size(needed: int) -> void:
	while _deck_row_pool.size() < needed:
		var row_idx: int = _deck_row_pool.size()
		var entry_btn := Button.new()
		entry_btn.custom_minimum_size = Vector2(0, 38)
		entry_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry_btn.clip_text = true
		entry_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		entry_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		entry_btn.visible = false

		var btn_style := StyleBoxFlat.new()
		btn_style.border_width_left = 4
		btn_style.corner_radius_top_left = 4
		btn_style.corner_radius_bottom_left = 4
		btn_style.content_margin_left = 10.0
		entry_btn.add_theme_stylebox_override("normal", btn_style)

		entry_btn.pressed.connect(func() -> void:
			_on_deck_row_pressed(row_idx)
		)
		_deck_list_vbox.add_child(entry_btn)
		_deck_row_pool.append(entry_btn)
		_deck_row_styles.append(btn_style)
		_deck_row_cids.append("")


func _on_deck_row_pressed(row_idx: int) -> void:
	if row_idx < 0 or row_idx >= _deck_row_cids.size():
		return
	var cid: String = _deck_row_cids[row_idx]
	if cid == "":
		return
	_on_change_deck_copies(cid, -1)


func _ensure_altar_btn_pool_size(needed: int) -> void:
	while _altar_btn_pool.size() < needed:
		var btn_idx: int = _altar_btn_pool.size()
		var env_btn := Button.new()
		env_btn.custom_minimum_size = Vector2(0, 40)
		env_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		env_btn.visible = false
		env_btn.pressed.connect(func() -> void:
			_on_altar_btn_pressed(btn_idx)
		)
		_altar_list_vbox.add_child(env_btn)
		_altar_btn_pool.append(env_btn)
		_altar_btn_eids.append("")


func _on_altar_btn_pressed(btn_idx: int) -> void:
	if btn_idx < 0 or btn_idx >= _altar_btn_eids.size():
		return
	var eid: String = _altar_btn_eids[btn_idx]
	if eid == "" or not SaveManager.unlocked_env_ids.has(eid):
		return
	SaveManager.equipped_env_id = eid
	SaveManager.save_game()
	_update_right_panel_cards()


func _update_right_panel_cards() -> void:
	_deck_title_lbl.text = tr("UI_COL_DECK_TITLE")

	var deck_size: int = SaveManager.get_active_deck_size()
	var deck_valid: bool = deck_size >= SaveManager.MIN_DECK_SIZE and deck_size <= SaveManager.MAX_DECK_SIZE
	_deck_progress_lbl.text = tr("UI_COL_DECK_PROGRESS") % [deck_size, SaveManager.MAX_DECK_SIZE, SaveManager.MIN_DECK_SIZE]
	_deck_progress_lbl.modulate = Color(0.45, 0.95, 0.60, 1.0) if deck_valid else Color(1.0, 0.48, 0.36, 1.0)

	var deck_defs: Array[CardDefinition] = []
	for raw_cid in GameData.creatures.keys():
		var cid: String = str(raw_cid)
		if SaveManager.get_deck_copies(cid) > 0:
			var def: CardDefinition = GameData.get_creature(cid)
			if def != null:
				deck_defs.append(def)

	deck_defs.sort_custom(func(a: CardDefinition, b: CardDefinition) -> bool:
		if a.mana_cost != b.mana_cost:
			return a.mana_cost < b.mana_cost
		return a.id < b.id
	)

	_deck_empty_lbl.text = tr("UI_COL_DECK_EMPTY")
	_deck_empty_lbl.visible = deck_defs.is_empty()

	_ensure_deck_row_pool_size(deck_defs.size())
	for i in range(_deck_row_pool.size()):
		var entry_btn: Button = _deck_row_pool[i]
		if i < deck_defs.size():
			var def: CardDefinition = deck_defs[i]
			var copies: int = SaveManager.get_deck_copies(def.id)
			var s_col: Color = SchoolMeta.get_color(def.school)
			var btn_style: StyleBoxFlat = _deck_row_styles[i]
			btn_style.bg_color = s_col.darkened(0.68)
			btn_style.border_color = s_col.lightened(0.20)
			entry_btn.text = tr("UI_COL_DECK_ENTRY") % [tr(def.name_key), copies]
			_deck_row_cids[i] = def.id
			entry_btn.visible = true
		else:
			_deck_row_cids[i] = ""
			entry_btn.visible = false

	_altar_title_lbl.text = tr("UI_COL_ALTAR_TITLE")

	var env_ids: Array[String] = []
	for raw_eid in GameData.environments.keys():
		env_ids.append(str(raw_eid))
	env_ids.sort()

	_ensure_altar_btn_pool_size(env_ids.size())
	for i in range(_altar_btn_pool.size()):
		var env_btn: Button = _altar_btn_pool[i]
		if i < env_ids.size():
			var eid: String = env_ids[i]
			var env_obj: ZoneEffect = GameData.get_environment(eid)
			var env_name: String = tr(env_obj.name_key) if env_obj != null else eid
			var is_unlocked: bool = SaveManager.unlocked_env_ids.has(eid)
			var is_equipped: bool = SaveManager.equipped_env_id == eid
			_altar_btn_eids[i] = eid
			if is_equipped:
				env_btn.text = tr("UI_COLLECTION_ENV_EQUIPPED") % env_name
				env_btn.disabled = true
				env_btn.modulate.a = 1.0
			elif is_unlocked:
				env_btn.text = env_name
				env_btn.disabled = false
				env_btn.modulate.a = 1.0
			else:
				env_btn.text = env_name
				env_btn.disabled = true
				env_btn.modulate.a = 0.45
			env_btn.visible = true
		else:
			_altar_btn_eids[i] = ""
			env_btn.visible = false


func _update_right_panel_spells() -> void:
	_spells_panel_title_lbl.text = tr("UI_COL_SPELLS_PANEL_TITLE")
	_spells_count_lbl.text = tr("UI_COL_SPELLS_COUNT") % _filtered_spells.size()

	for i in range(EFFECT_FILTER_ORDER.size()):
		var eff_val: int = EFFECT_FILTER_ORDER[i]
		var btn: Button = _effect_filter_btns[i]
		if eff_val == CollectionFilter.ALL_FILTER:
			btn.text = tr("UI_COL_EFFECT_ALL")
		else:
			btn.text = tr(CollectionSpellTile.get_effect_type_key(eff_val as SpellDefinition.EffectType))
		btn.disabled = selected_effect_type == eff_val

	_spells_school_title_lbl.text = tr("UI_COL_SCHOOLS_FILTER_TITLE")

	for i in range(SCHOOL_FILTER_ORDER.size()):
		var s_val: int = SCHOOL_FILTER_ORDER[i]
		var s_btn: Button = _spells_school_btns[i]
		s_btn.text = tr("UI_COL_FILTER_ALL") if s_val == CollectionFilter.ALL_FILTER else tr(SchoolMeta.get_name_key(s_val as CardDefinition.School))
		s_btn.disabled = selected_school == s_val


func _update_right_panel_characters(all_chars: Array[CharacterDefinition]) -> void:
	_chars_panel_title_lbl.text = tr("UI_COL_CHARS_PANEL_TITLE")

	for i in range(CHARACTER_MODES.size()):
		var mode_item: Dictionary = CHARACTER_MODES[i]
		var mode_id: String = str(mode_item["id"])
		var btn: Button = _char_mode_btns[i]
		btn.text = tr(str(mode_item["label_key"]))
		btn.disabled = character_mode == mode_id

	var unlocked_total: int = 0
	var all_total: int = 0
	for ch in all_chars:
		var stats: Dictionary = CollectionCharacterTile.get_character_lore_stats(ch)
		unlocked_total += int(stats.get("unlocked_count", 0))
		all_total += int(stats.get("total_count", 0))

	_chars_lore_summary_lbl.text = tr("UI_COL_CHARS_LORE_SUMMARY") % [unlocked_total, all_total]


func _on_back_pressed() -> void:
	var deck_size: int = SaveManager.get_active_deck_size()
	if deck_size < SaveManager.MIN_DECK_SIZE:
		if deck_warning_panel != null and deck_warning_label != null:
			deck_warning_label.text = tr("UI_COL_WARN_MIN_DECK") % [SaveManager.MIN_DECK_SIZE, deck_size]
			deck_warning_panel.visible = true
		return
	if deck_warning_panel != null:
		deck_warning_panel.visible = false
	GameDirector.go_to_hub()


func _collect_all_creatures() -> Array[CardDefinition]:
	var result: Array[CardDefinition] = []
	for raw_cid in GameData.creatures.keys():
		var def: CardDefinition = GameData.get_creature(str(raw_cid))
		if def != null:
			result.append(def)
	return result


func _collect_all_spells() -> Array[SpellDefinition]:
	var result: Array[SpellDefinition] = []
	for raw_sid in GameData.spells.keys():
		var sp: SpellDefinition = GameData.get_spell(str(raw_sid))
		if sp != null:
			result.append(sp)
	return result


func _collect_visible_characters() -> Array[CharacterDefinition]:
	var result: Array[CharacterDefinition] = []
	for raw_chid in GameData.characters.keys():
		var ch: CharacterDefinition = GameData.get_character(str(raw_chid))
		if ch != null and ch.collection_visible:
			result.append(ch)
	return result


func _make_label(text_val: String, font_size: int, wrap: bool) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", font_size)
	if wrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl
