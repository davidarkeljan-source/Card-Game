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

const EFFECT_FILTER_ORDER: Array[int] = [
	CollectionFilter.ALL_FILTER,
	SpellDefinition.EffectType.DAMAGE,
	SpellDefinition.EffectType.HEAL_LIFESTEAL,
	SpellDefinition.EffectType.DRAW_CARDS,
	SpellDefinition.EffectType.STUN_CONTROL,
	SpellDefinition.EffectType.BUFF_STATS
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
		_rebuild_school_bar()
		_rebuild_mana_bar()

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

	_rebuild_grid(page_items, (current_page - 1) * PAGE_SIZE, active_list)
	page_label.text = tr("UI_COL_PAGE") % [current_page, total_pages]
	prev_page_btn.disabled = current_page <= 1
	next_page_btn.disabled = current_page >= total_pages

	match current_tab:
		Tab.CARDS:
			_rebuild_right_panel_cards()
		Tab.SPELLS:
			_rebuild_right_panel_spells()
		Tab.CHARACTERS:
			_rebuild_right_panel_characters(all_chars)


func _switch_tab(tab: Tab) -> void:
	if current_tab == tab:
		return
	current_tab = tab
	current_page = 1
	refresh_ui()


func _on_search_text_changed(_new_text: String) -> void:
	if search_timer != null:
		search_timer.start()


func _rebuild_school_bar() -> void:
	for child in school_bar.get_children():
		child.queue_free()

	for s_val in SCHOOL_FILTER_ORDER:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 34)
		btn.text = tr("UI_COL_FILTER_ALL") if s_val == CollectionFilter.ALL_FILTER else tr(SchoolMeta.get_name_key(s_val as CardDefinition.School))
		btn.disabled = selected_school == s_val
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_school: int = s_val
		btn.pressed.connect(func() -> void:
			selected_school = target_school
			current_page = 1
			refresh_ui()
		)
		school_bar.add_child(btn)


func _rebuild_mana_bar() -> void:
	for child in mana_bar.get_children():
		if child != mana_title_label:
			child.queue_free()

	var buckets: Array[int] = [CollectionFilter.ALL_FILTER, 0, 1, 2, 3, 4, 5, 6, CollectionFilter.MANA_MAX_BUCKET]
	for b_val in buckets:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(44 if b_val != CollectionFilter.ALL_FILTER else 60, 38)
		if b_val == CollectionFilter.ALL_FILTER:
			btn.text = tr("UI_COL_FILTER_ALL")
		elif b_val >= CollectionFilter.MANA_MAX_BUCKET:
			btn.text = tr("UI_COL_MANA_7_PLUS")
		else:
			btn.text = str(b_val)
		btn.disabled = selected_mana_bucket == b_val
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_bucket: int = b_val
		btn.pressed.connect(func() -> void:
			selected_mana_bucket = target_bucket
			current_page = 1
			refresh_ui()
		)
		mana_bar.add_child(btn)


func _rebuild_grid(page_items: Array, start_offset: int, full_list: Array) -> void:
	for child in grid_container.get_children():
		child.queue_free()

	if page_items.is_empty():
		grid_container.visible = false
		empty_label.visible = true
		return

	grid_container.visible = true
	empty_label.visible = false

	for i in range(page_items.size()):
		var abs_index: int = start_offset + i
		match current_tab:
			Tab.CARDS:
				var def: CardDefinition = page_items[i] as CardDefinition
				if def != null:
					grid_container.add_child(_create_card_tile(def, full_list, abs_index))
			Tab.SPELLS:
				var sp: SpellDefinition = page_items[i] as SpellDefinition
				if sp != null:
					grid_container.add_child(_create_spell_tile(sp, full_list, abs_index))
			Tab.CHARACTERS:
				var ch: CharacterDefinition = page_items[i] as CharacterDefinition
				if ch != null:
					grid_container.add_child(_create_character_tile(ch, full_list, abs_index))

	var missing_slots: int = PAGE_SIZE - page_items.size()
	for _s in range(maxi(0, missing_slots)):
		var pad := Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid_container.add_child(pad)


func _create_card_tile(def: CardDefinition, filtered_list: Array, abs_index: int) -> CollectionCardTile:
	var tile := CollectionCardTile.new()
	var copies: int = SaveManager.get_deck_copies(def.id)
	var deck_full: bool = SaveManager.get_active_deck_size() >= SaveManager.MAX_DECK_SIZE
	tile.setup(def, copies, deck_full)
	tile.deck_change_requested.connect(_on_change_deck_copies)
	var list_snap: Array = filtered_list.duplicate()
	tile.inspect_requested.connect(func(clicked_def: CardDefinition) -> void:
		if inspect_overlay != null:
			inspect_overlay.show_creature(clicked_def, list_snap, abs_index)
	)
	return tile


func _create_spell_tile(sp: SpellDefinition, filtered_list: Array, abs_index: int) -> CollectionSpellTile:
	var tile := CollectionSpellTile.new()
	tile.setup(sp)
	var list_snap: Array = filtered_list.duplicate()
	tile.inspect_requested.connect(func(clicked_sp: SpellDefinition) -> void:
		if inspect_overlay != null:
			inspect_overlay.show_spell(clicked_sp, list_snap, abs_index)
	)
	return tile


func _create_character_tile(ch: CharacterDefinition, filtered_list: Array, abs_index: int) -> CollectionCharacterTile:
	var tile := CollectionCharacterTile.new()
	tile.setup(ch)
	var list_snap: Array = filtered_list.duplicate()
	tile.inspect_requested.connect(func(clicked_ch: CharacterDefinition) -> void:
		if inspect_overlay != null:
			inspect_overlay.show_character(clicked_ch, list_snap, abs_index)
	)
	return tile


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


func _rebuild_right_panel_cards() -> void:
	for child in right_panel_vbox.get_children():
		child.queue_free()

	right_panel_vbox.add_child(_make_label(tr("UI_COL_DECK_TITLE"), 18, true))

	var deck_size: int = SaveManager.get_active_deck_size()
	var deck_valid: bool = deck_size >= SaveManager.MIN_DECK_SIZE and deck_size <= SaveManager.MAX_DECK_SIZE
	var progress_lbl: Label = _make_label(
		tr("UI_COL_DECK_PROGRESS") % [deck_size, SaveManager.MAX_DECK_SIZE, SaveManager.MIN_DECK_SIZE],
		15,
		true
	)
	progress_lbl.modulate = Color(0.45, 0.95, 0.60, 1.0) if deck_valid else Color(1.0, 0.48, 0.36, 1.0)
	right_panel_vbox.add_child(progress_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	right_panel_vbox.add_child(scroll)

	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	list_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list_vbox)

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

	if deck_defs.is_empty():
		var empty_deck: Label = _make_label(tr("UI_COL_DECK_EMPTY"), 15, true)
		empty_deck.modulate = Color(0.75, 0.78, 0.84, 0.85)
		list_vbox.add_child(empty_deck)
	else:
		for def in deck_defs:
			var copies: int = SaveManager.get_deck_copies(def.id)
			var entry_btn := Button.new()
			entry_btn.custom_minimum_size = Vector2(0, 38)
			entry_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			entry_btn.clip_text = true
			entry_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			entry_btn.mouse_filter = Control.MOUSE_FILTER_STOP
			entry_btn.text = tr("UI_COL_DECK_ENTRY") % [tr(def.name_key), copies]

			var s_col: Color = SchoolMeta.get_color(def.school)
			var btn_style := StyleBoxFlat.new()
			btn_style.bg_color = s_col.darkened(0.68)
			btn_style.border_color = s_col.lightened(0.20)
			btn_style.border_width_left = 4
			btn_style.corner_radius_top_left = 4
			btn_style.corner_radius_bottom_left = 4
			btn_style.content_margin_left = 10.0
			entry_btn.add_theme_stylebox_override("normal", btn_style)

			var target_cid: String = def.id
			entry_btn.pressed.connect(func() -> void:
				_on_change_deck_copies(target_cid, -1)
			)
			list_vbox.add_child(entry_btn)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_panel_vbox.add_child(sep)

	right_panel_vbox.add_child(_make_label(tr("UI_COL_ALTAR_TITLE"), 16, true))

	var env_ids: Array[String] = []
	for raw_eid in GameData.environments.keys():
		env_ids.append(str(raw_eid))
	env_ids.sort()

	for eid in env_ids:
		var env_obj: ZoneEffect = GameData.get_environment(eid)
		var env_name: String = tr(env_obj.name_key) if env_obj != null else eid
		var is_unlocked: bool = SaveManager.unlocked_env_ids.has(eid)
		var is_equipped: bool = SaveManager.equipped_env_id == eid

		var env_btn := Button.new()
		env_btn.custom_minimum_size = Vector2(0, 40)
		env_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		if is_equipped:
			env_btn.text = tr("UI_COLLECTION_ENV_EQUIPPED") % env_name
			env_btn.disabled = true
		elif is_unlocked:
			env_btn.text = env_name
			var target_eid: String = eid
			env_btn.pressed.connect(func() -> void:
				SaveManager.equipped_env_id = target_eid
				SaveManager.save_game()
				_rebuild_right_panel_cards()
			)
		else:
			env_btn.text = env_name
			env_btn.disabled = true
			env_btn.modulate.a = 0.45
		right_panel_vbox.add_child(env_btn)


func _rebuild_right_panel_spells() -> void:
	for child in right_panel_vbox.get_children():
		child.queue_free()

	right_panel_vbox.add_child(_make_label(tr("UI_COL_SPELLS_PANEL_TITLE"), 18, true))
	right_panel_vbox.add_child(_make_label(tr("UI_COL_SPELLS_COUNT") % _filtered_spells.size(), 15, true))

	var effect_scroll := ScrollContainer.new()
	effect_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	effect_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	right_panel_vbox.add_child(effect_scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	effect_scroll.add_child(vbox)

	for eff_val in EFFECT_FILTER_ORDER:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 38)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		if eff_val == CollectionFilter.ALL_FILTER:
			btn.text = tr("UI_COL_EFFECT_ALL")
		else:
			btn.text = tr(CollectionSpellTile.get_effect_type_key(eff_val as SpellDefinition.EffectType))
		btn.disabled = selected_effect_type == eff_val
		var target_eff: int = eff_val
		btn.pressed.connect(func() -> void:
			selected_effect_type = target_eff
			current_page = 1
			refresh_ui()
		)
		vbox.add_child(btn)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sep)

	vbox.add_child(_make_label(tr("UI_COL_SCHOOLS_FILTER_TITLE"), 16, true))

	for s_val in SCHOOL_FILTER_ORDER:
		var s_btn := Button.new()
		s_btn.custom_minimum_size = Vector2(0, 34)
		s_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		s_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		s_btn.text = tr("UI_COL_FILTER_ALL") if s_val == CollectionFilter.ALL_FILTER else tr(SchoolMeta.get_name_key(s_val as CardDefinition.School))
		s_btn.disabled = selected_school == s_val
		var target_school: int = s_val
		s_btn.pressed.connect(func() -> void:
			selected_school = target_school
			current_page = 1
			refresh_ui()
		)
		vbox.add_child(s_btn)


func _rebuild_right_panel_characters(all_chars: Array[CharacterDefinition]) -> void:
	for child in right_panel_vbox.get_children():
		child.queue_free()

	right_panel_vbox.add_child(_make_label(tr("UI_COL_CHARS_PANEL_TITLE"), 18, true))

	var modes: Array[Dictionary] = [
		{"id": "all", "label": tr("UI_COL_CHAR_MODE_ALL")},
		{"id": "met", "label": tr("UI_COL_CHAR_MODE_MET")},
		{"id": "bosses", "label": tr("UI_COL_CHAR_MODE_BOSSES")}
	]
	for mode_item in modes:
		var mode_id: String = str(mode_item["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = str(mode_item["label"])
		btn.disabled = character_mode == mode_id
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var target_mode: String = mode_id
		btn.pressed.connect(func() -> void:
			character_mode = target_mode
			current_page = 1
			refresh_ui()
		)
		right_panel_vbox.add_child(btn)

	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_panel_vbox.add_child(sep)

	var unlocked_total: int = 0
	var all_total: int = 0
	for ch in all_chars:
		var stats: Dictionary = CollectionCharacterTile.get_character_lore_stats(ch)
		unlocked_total += int(stats.get("unlocked_count", 0))
		all_total += int(stats.get("total_count", 0))

	right_panel_vbox.add_child(_make_label(tr("UI_COL_CHARS_LORE_SUMMARY") % [unlocked_total, all_total], 15, true))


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
